class_name Menu
extends CanvasLayer
## Every screen that is not the game itself. The main screen, team select and the
## two lists of settings are scenes of their own and fill the screen. The rest are
## columns of buttons over the game. Mouse, or arrow keys (or WASD) and Enter.

signal play_chosen
signal practice_chosen
signal tutorial_chosen
signal resumed
signal quit_to_menu
signal clicked
signal settings_changed
signal host_opened
signal host_started
signal invite_copied
signal ready_pressed
signal friend_code_wanted
signal friend_code_pasted(words: String)
signal lobby_opened
signal invite_pasted(words: String)
signal online_closed

const LEFT: float = 120.0
const WIDE: float = 560.0
const CONTROL_ROW: float = 34.0
const CONTROLS: Array[Array] = [
	["", "WITH THE PUCK", "WITHOUT THE PUCK"],
	["W A S D", "Skate", "Skate"],
	["Shift", "Sprint", "Sprint"],
	["Ctrl", "Hold to skate backwards", "Hold to skate backwards"],
	["Mouse", "Aim shots and passes", "Aim checks"],
	["Left click", "Wrist shot. Hold for a slap shot", "Body check"],
	["Right click", "Pass. Hold for harder", "Switch player"],
	["Space", "Deke to the side you steer", "Poke check"],
	["Q", "Toe drag", ""],
	["C", "Spin move", ""],
	["E", "Saucer pass", "Stick lift"],
	["F", "Protect the puck", "Accept a fight"],
	["One-timer", "Hold left click while a pass is on its way to you", ""],
	["One-touch pass", "Right click while a pass is on its way to you", ""],
	["Goalie has it", "Right click to pass it on, or he covers it", ""],
	["1 2 3 4", "After you score: pick your celly", ""],
	["Faceoff", "Click right after the puck drops", ""],
	["R", "Practice only: get a puck", ""],
	["Esc", "Pause, or skip a camera shot", ""],
	["F11 / F1", "Fullscreen on or off / tuning sliders", ""],
]

enum Page { MAIN, TEAMS, SETTINGS, CONTROLS, PAUSE, RESULT, ONLINE, HOST, JOIN, RULES, MATCH }
## Playing alone, or which end of an online game this is.
enum Role { ALONE, HOST, FRIEND }

var settings: GameSettings

var _pages: Array[Control] = []
var _first: Array[Button] = []
var _page: Page = Page.MAIN
## Where Back goes from settings, and from controls.
var _home: Page = Page.MAIN
var _before_controls: Page = Page.SETTINGS
var _shade: TextureRect
var _level: Array[Button] = []
var _minutes: Array[Button] = []
var _boxes: MenuBoxes
var _teams: TeamSelect
var _match_list: MenuList
var _settings_list: MenuList
var _result: Control
## Versus or co-op, for the next online game you host.
var mode: Link.Mode = Link.Mode.VERSUS
var _mode: Button
var _side: Button
var _other_side: Button
var _jerseys: Array[Button] = []
var _copy: Button
var _start: Button
var _lobbies: Array[LobbyView] = []
var _paste: Button
var _call: Button
var _friend_code: Button
var _ready: Button
var _leave: Button
var _join_help: Label
var _statuses: Array[Label] = []
var _new_game: Button
var _online_level: Button
var _players: Array[Button] = []
var _refs: Button
var _offside: Button
var _icing: Button


func build(p_settings: GameSettings) -> void:
	settings = p_settings
	layer = 5
	_shade = TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(0.01, 0.018, 0.04, 0.93))
	fade.gradient.set_color(1, Color(0.01, 0.018, 0.04, 0.12))
	fade.fill_to = Vector2(0.75, 0)
	_shade.texture = fade
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	for i: int in Page.size():
		var page := Control.new()
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.visible = false
		add_child(page)
		_pages.append(page)
		_first.append(null)
	_build_main()
	_build_teams()
	_build_lists()
	_build_controls()
	_build_pause()
	_build_online()
	_build_rules()
	_result = _pages[Page.RESULT]
	visibility_changed.connect(_on_shown)
	_refresh()


func open_main() -> void:
	_home = Page.MAIN
	_show(Page.MAIN)


func open_pause(role: Role = Role.ALONE) -> void:
	_home = Page.PAUSE
	_new_game.visible = role == Role.ALONE
	_lobbies[2].visible = role != Role.ALONE
	_show(Page.PAUSE)


## True if Escape did something here, such as leaving the controls page.
func go_back() -> bool:
	if _page == Page.RULES:
		_show(Page.HOST)
		return true
	if _page == Page.CONTROLS:
		if _before_controls == Page.SETTINGS:
			_open_settings(_settings_list.line)
		else:
			_show(_before_controls)
		return true
	if _page == Page.SETTINGS:
		_show(_home)
		return true
	if _page == Page.MATCH:
		_teams.open(1)
		_show(Page.TEAMS)
		return true
	if _page == Page.TEAMS and _teams.go_back():
		return true
	if _page == Page.TEAMS or _page == Page.ONLINE:
		_show(Page.MAIN)
		return true
	if _page == Page.HOST or _page == Page.JOIN:
		online_closed.emit()
		_show(Page.ONLINE)
		return true
	return false


## The game stops behind these screens. Behind the others something is showing.
func can_pause_play(demo: bool) -> bool:
	return not demo and _page != Page.RESULT


func can_resume() -> bool:
	return _page == Page.PAUSE


func _show(page: Page) -> void:
	if page != _page:
		_drop_pictures()
	_page = page
	_shade.visible = not _fills_screen()
	visible = true
	_rest_the_game()
	for i: int in _pages.size():
		_pages[i].visible = i == page
	# The mouse may be resting on a button of the page that just closed.
	if _first[page] != null and not _first[page].disabled:
		_first[page].grab_focus()


## These screens hide the game behind them.
func _fills_screen() -> bool:
	return _page in [Page.MAIN, Page.TEAMS, Page.MATCH, Page.SETTINGS]


## Nothing is drawn in the arena while nobody can see it.
func _rest_the_game() -> void:
	get_viewport().disable_3d = visible and _fills_screen()


## The pictures are big, so they only stay in memory while they are looked at.
func _on_shown() -> void:
	_rest_the_game()
	if not visible:
		_drop_pictures()
	elif _page == Page.TEAMS:
		_teams.open(_teams.who)
	elif _page == Page.MATCH:
		_match_list.open(_match_list.line)
	elif _page == Page.SETTINGS:
		_settings_list.open(_settings_list.line)


func _drop_pictures() -> void:
	if _page == Page.TEAMS:
		_teams.close()
	elif _page == Page.MATCH:
		_match_list.close()
	elif _page == Page.SETTINGS:
		_settings_list.close()


## The full screens have no buttons to focus: keys steer them directly.
func _input(event: InputEvent) -> void:
	if not visible or not _fills_screen():
		return
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and _page == Page.TEAMS and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_teams.roll(-1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if _page == Page.TEAMS and key.physical_keycode in [KEY_Q, KEY_E]:
		_teams.change(1 if key.physical_keycode == KEY_E else -1)
		get_viewport().set_input_as_handled()
		return
	var way := Vector2i.ZERO
	match key.physical_keycode:
		KEY_UP, KEY_W:
			way = Vector2i.UP
		KEY_DOWN, KEY_S:
			way = Vector2i.DOWN
		KEY_LEFT, KEY_A:
			way = Vector2i.LEFT
		KEY_RIGHT, KEY_D:
			way = Vector2i.RIGHT
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			pass
		_:
			return
	get_viewport().set_input_as_handled()
	var accepted: bool = way == Vector2i.ZERO
	if accepted and (key.echo or key.alt_pressed):
		return
	var screen: Control = {Page.MAIN: _boxes, Page.TEAMS: _teams, Page.MATCH: _match_list, Page.SETTINGS: _settings_list}[_page]
	if accepted:
		screen.call(&"accept")
	else:
		screen.call(&"steer", way)


# ---- pages ----

## Fills its page.
func _fill(page: Page, screen: Control) -> void:
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pages[page].add_child(screen)


func _build_main() -> void:
	_boxes = MenuBoxes.new()
	_fill(Page.MAIN, _boxes)
	_boxes.build()
	_boxes.chosen.connect(_open_box)


func _open_box(which: MenuBoxes.Box) -> void:
	clicked.emit()
	match which:
		MenuBoxes.Box.PLAY:
			_teams.open()
			_show(Page.TEAMS)
		MenuBoxes.Box.ONLINE:
			_show(Page.ONLINE)
		MenuBoxes.Box.PRACTICE:
			practice_chosen.emit()
		MenuBoxes.Box.TUTORIAL:
			tutorial_chosen.emit()
		MenuBoxes.Box.SETTINGS:
			_open_settings()
		MenuBoxes.Box.QUIT:
			get_tree().quit()


func _build_teams() -> void:
	_teams = TeamSelect.new()
	_fill(Page.TEAMS, _teams)
	_teams.build(settings)
	_teams.changed.connect(_changed)
	_teams.clicked.connect(func() -> void: clicked.emit())
	_teams.finished.connect(func() -> void:
		clicked.emit()
		_show(Page.MATCH)
		_match_list.open(1))


func _build_lists() -> void:
	var on_off := func(on: bool) -> String: return "On" if on else "Off"
	var loud := func(level: int) -> String: return "Off" if level == 0 else str(level)
	var rows: Array[MenuList.Row] = [
		MenuList.Row.new("Players", "players", "Three skaters a side, or the full five.",
			func() -> String: return "%d on %d" % [GameSettings.PLAYERS[settings.players], GameSettings.PLAYERS[settings.players]], _next_players),
		MenuList.Row.new("Level", "level", "How good the computer's players are.",
			func() -> String: return GameSettings.LEVEL_NAMES[settings.level], _next_level),
		MenuList.Row.new("Periods", "periods", "How long each of the three periods lasts.",
			func() -> String: return "%d min" % settings.minutes, _next_minutes),
		MenuList.Row.new("Penalties", "penalties", "How much the referee calls.",
			func() -> String: return GameSettings.REFS[settings.refs], _next_refs),
		MenuList.Row.new("Offside", "offside", "Whistle if you cross the blue line before the puck.",
			func() -> String: return on_off.call(settings.offside[settings.players]), _next_offside),
		MenuList.Row.new("Icing", "icing", "Whistle if you fire the puck the length of the ice.",
			func() -> String: return on_off.call(settings.icing[settings.players]), _next_icing)]
	_match_list = _list(Page.MATCH, "Match settings", rows, "Start")
	_match_list.finished.connect(func() -> void: play_chosen.emit())
	rows = [
		MenuList.Row.new("Sound", "sound", "How loud the whole game is.",
			func() -> String: return loud.call(settings.volume), func(way: int) -> void:
				settings.volume = posmod(settings.volume + way, 11)
				_changed()),
		MenuList.Row.new("Crowd", "crowd", "How loud the fans are.",
			func() -> String: return loud.call(settings.crowd), func(way: int) -> void:
				settings.crowd = posmod(settings.crowd + way, 11)
				_changed()),
		MenuList.Row.new("Graphics", "graphics", "Turn it down if the game runs slowly.",
			func() -> String: return GameSettings.GRAPHICS[settings.graphics], func(way: int) -> void:
				settings.graphics = posmod(settings.graphics + way, GameSettings.GRAPHICS.size())
				_changed()),
		MenuList.Row.new("Screen", "screen", "Fill the screen, or play in a window.",
			func() -> String: return "Fullscreen" if settings.fullscreen else "Window", func(_way: int) -> void:
				settings.fullscreen = not settings.fullscreen
				_changed()),
		MenuList.Row.new("Controls", "controls", "Every key and what it does.",
			func() -> String: return "", func(_way: int) -> void: _open_controls())]
	_settings_list = _list(Page.SETTINGS, "Settings", rows, "Back")
	_settings_list.finished.connect(func() -> void: go_back())


func _list(page: Page, title: String, rows: Array[MenuList.Row], last_words: String) -> MenuList:
	var list := MenuList.new()
	_fill(page, list)
	list.build(title, rows, last_words)
	list.clicked.connect(func() -> void: clicked.emit())
	return list


func _open_settings(line: int = 0) -> void:
	_show(Page.SETTINGS)
	_settings_list.open(line)


func _open_controls() -> void:
	_before_controls = _page
	_show(Page.CONTROLS)


func _build_controls() -> void:
	var page: Control = _pages[Page.CONTROLS]
	_heading(page, "CONTROLS")
	UiKit.plate(page, Rect2(LEFT, 205, 1500, CONTROLS.size() * CONTROL_ROW + 16), UiKit.DARK, 0.0)
	for i: int in CONTROLS.size():
		var row: Array = CONTROLS[i]
		var y: float = 213 + i * CONTROL_ROW
		if i % 2 == 1:
			UiKit.plate(page, Rect2(LEFT, y, 1500, CONTROL_ROW), Color(1, 1, 1, 0.035), 0.0)
		for k: int in 3:
			UiKit.placed(page, row[k], 28, Rect2(LEFT + [30, 330, 1050][k], y, 720, CONTROL_ROW),
				UiKit.ICE if i == 0 else UiKit.GOLD if k == 0 else Color.WHITE,
				UiKit.HEAVY if i == 0 or k == 0 else UiKit.LIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	_first[Page.CONTROLS] = _button(_column(page, 910), "BACK", go_back, 38)


func _build_pause() -> void:
	var page: Control = _pages[Page.PAUSE]
	_heading(page, "PAUSED")
	var column: VBoxContainer = _column(page, 260)
	_first[Page.PAUSE] = _button(column, "RESUME", func() -> void: resumed.emit(), 54)
	_new_game = _button(column, "NEW GAME", func() -> void: play_chosen.emit())
	_button(column, "SETTINGS", _open_settings)
	_button(column, "CONTROLS", _open_controls)
	_button(column, "MAIN MENU", func() -> void: quit_to_menu.emit())


## Every skater's slot, on the right of the page.
func _lobby(page: Control) -> void:
	var view := LobbyView.new()
	view.position = Vector2(960, 215)
	page.add_child(view)
	_lobbies.append(view)


## Playing with a friend: who hosts, what the host picks, and the invite.
func _build_online() -> void:
	var page: Control = _pages[Page.ONLINE]
	_heading(page, "PLAY ONLINE")
	var column: VBoxContainer = _column(page, 260)
	_first[Page.ONLINE] = _button(column, "HOST A GAME", func() -> void:
		_show(Page.HOST)
		host_opened.emit(), 54, 700)
	_button(column, "JOIN A FRIEND", func() -> void:
		_show(Page.JOIN), 54, 700)
	_button(column, "BACK", go_back, 34, 700)
	_note(page, "One of you hosts and sends an invite. The other joins with it.", 740)
	UiKit.placed(page, "YOUR NAME", 34, Rect2(LEFT, 600, 200, 66), UiKit.SOFT, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	var name_box := LineEdit.new()
	name_box.position = Vector2(LEFT + 200, 600)
	name_box.size = Vector2(500, 66)
	name_box.max_length = GameSettings.NAME_LENGTH
	name_box.text = settings.player_name
	name_box.add_theme_font_override("font", load(UiKit.HEAVY) as Font)
	name_box.add_theme_font_size_override("font_size", 40)
	name_box.add_theme_stylebox_override("normal", UiKit.panel(UiKit.RAISED, 0.0, 12.0))
	var typing: StyleBoxFlat = UiKit.panel(Color(0, 0, 0, 0), 0.0, 12.0)
	typing.set_border_width_all(3)
	typing.border_color = UiKit.GOLD
	name_box.add_theme_stylebox_override("focus", typing)
	var keep := func() -> void:
		settings.player_name = GameSettings.clean_name(name_box.text)
		name_box.text = settings.player_name
		_changed()
	name_box.text_submitted.connect(func(_words: String) -> void: name_box.release_focus())
	name_box.focus_exited.connect(keep)
	page.add_child(name_box)

	page = _pages[Page.HOST]
	_heading(page, "HOST A GAME")
	column = _column(page, 215)
	_mode = _button(column, "", func() -> void:
		mode = Link.Mode.COOP if mode == Link.Mode.VERSUS else Link.Mode.VERSUS
		_changed(), 38, 760)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 20)
	column.add_child(sides)
	_side = _button(sides, "", _host_team.bind(0), 38, 370)
	_other_side = _button(sides, "", _host_team.bind(1), 38, 370)
	var jerseys := HBoxContainer.new()
	jerseys.add_theme_constant_override("separation", 20)
	column.add_child(jerseys)
	for side: int in 2:
		_jerseys.append(_button(jerseys, "", _host_jersey.bind(side), 38, 370))
	_minutes.append(_button(column, "", _next_minutes, 38, 760))
	_online_level = _button(column, "", _next_level, 38, 760)
	_level.append(_online_level)
	var rules := HBoxContainer.new()
	rules.add_theme_constant_override("separation", 20)
	column.add_child(rules)
	_players.append(_button(rules, "", _next_players, 38, 460))
	_button(rules, "RULES", func() -> void: _show(Page.RULES), 38, 280)
	var ways := HBoxContainer.new()
	ways.add_theme_constant_override("separation", 20)
	column.add_child(ways)
	_copy = _button(ways, "COPY INVITE", func() -> void:
		DisplayServer.clipboard_set(_copy.get_meta("invite", ""))
		invite_copied.emit(), 38, 460)
	_call = _button(ways, "PASTE CODE", func() -> void:
		friend_code_pasted.emit(DisplayServer.clipboard_get()), 38, 280)
	_first[Page.HOST] = _copy
	_start = _button(column, "START GAME", func() -> void: host_started.emit(), 54, 760)
	_button(column, "BACK", go_back, 34, 760)
	_statuses.append(_note(page, "", 890))
	_lobby(page)

	page = _pages[Page.JOIN]
	_heading(page, "JOIN A FRIEND")
	column = _column(page, 260)
	_paste = _button(column, "PASTE INVITE", func() -> void:
		invite_pasted.emit(DisplayServer.clipboard_get()), 54, 700)
	_first[Page.JOIN] = _paste
	_friend_code = _button(column, "", func() -> void:
		if _friend_code.get_meta("invite", "") == "":
			friend_code_wanted.emit()
		else:
			DisplayServer.clipboard_set(_friend_code.get_meta("invite", ""))
			invite_copied.emit(), 42, 700)
	_ready = _button(column, "", func() -> void: ready_pressed.emit(), 54, 700)
	_leave = _button(column, "BACK", go_back, 34, 700)
	_join_help = _note(page, "Copy the invite your friend sent you, then press PASTE INVITE.\nHost's router will not open? Make a friend code and send it to the host.", 590)
	_statuses.append(_note(page, "", 720))
	_lobby(page)
	_lobby(_pages[Page.PAUSE])


func _build_rules() -> void:
	var page: Control = _pages[Page.RULES]
	_heading(page, "RULES")
	var column: VBoxContainer = _column(page, 230)
	_players.append(_button(column, "", _next_players, 42, 700))
	_first[Page.RULES] = _players[-1]
	_refs = _button(column, "", _next_refs, 42, 700)
	_offside = _button(column, "", _next_offside, 42, 700)
	_icing = _button(column, "", _next_icing, 42, 700)
	_button(column, "BACK", go_back, 42, 700)
	_note(page, "Penalties come from mistimed plays: a poke through\nhis legs, a bad stick lift, a hit in the back or on\na man without the puck.\n\nOffside and icing are kept separately for 3 on 3 and\n5 on 5. Rules start with the next game.", 640)


func _host_team(side: int) -> void:
	settings.cycle_team(side, 1)
	_changed()


func _host_jersey(side: int) -> void:
	settings.put_on(side, settings.wear[side] + 1)
	_changed()


func _next_players(way: int = 1) -> void:
	settings.players = posmod(settings.players + way, GameSettings.PLAYERS.size())
	_changed()


func _next_refs(way: int = 1) -> void:
	settings.refs = posmod(settings.refs + way, GameSettings.REFS.size())
	_changed()


func _next_offside(_way: int = 1) -> void:
	settings.offside[settings.players] = not settings.offside[settings.players]
	_changed()


func _next_icing(_way: int = 1) -> void:
	settings.icing[settings.players] = not settings.icing[settings.players]
	_changed()


func _note(page: Control, words: String, y: float) -> Label:
	var label: Label = UiKit.placed(page, words, 34, Rect2(LEFT, y, 1500, 100), UiKit.SOFT, UiKit.LIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return label


## Where hosting or joining has got to.
func show_online(online: Online) -> void:
	for label: Label in _statuses:
		label.text = online.status
	_copy.set_meta("invite", online.invite)
	_copy.text = "INVITE COPIED. COPY AGAIN" if online.invited and online.invite != "" else "COPY INVITE" if online.invite != "" else "GETTING YOUR INVITE..." if online.host != null else "NO INVITE"
	for button: Button in [_copy, _start]:
		button.disabled = online.invite == "" if button == _copy else not online.can_start()
		button.modulate.a = 0.4 if button.disabled else 1.0
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	_start.text = "START GAME" if online.can_start() or not online.connected() else "WAITING FOR " + online.friend_name()
	var could_start: bool = _start.get_meta("could", false)
	_start.set_meta("could", online.can_start())
	if _page == Page.HOST and online.can_start() and not could_start:
		_start.grab_focus()
	var joined: bool = online.join != null and online.join.connected
	var was_joined: bool = _ready.visible
	_paste.visible = not joined
	_ready.visible = joined
	var door: bool = online.join != null and online.join.waiting
	_friend_code.visible = not joined
	_friend_code.set_meta("invite", online.invite if door else "")
	_friend_code.text = "MAKE A FRIEND CODE" if not door else "GETTING YOUR CODE..." if online.invite == "" else "CODE COPIED. COPY AGAIN" if online.invited else "COPY FRIEND CODE"
	_friend_code.disabled = door and online.invite == ""
	_call.disabled = online.host == null or online.connected()
	_call.modulate.a = 0.4 if _call.disabled else 1.0
	_call.focus_mode = Control.FOCUS_NONE if _call.disabled else Control.FOCUS_ALL
	_join_help.visible = not joined
	_leave.text = "LEAVE" if joined else "BACK"
	if joined:
		_ready.text = "READY. PRESS TO CANCEL" if online.join.stage_here == Link.Stage.READY else "READY"
	_first[Page.JOIN] = _ready if joined else _paste
	if _page == Page.JOIN and joined != was_joined:
		_first[Page.JOIN].grab_focus()
	for view: LobbyView in _lobbies:
		view.online = online if online.host != null or online.connected() else null
		view.modulate.a = 1.0 if view.online != null else 0.0


func open_host() -> void:
	_show(Page.HOST)


func open_join() -> void:
	_show(Page.JOIN)


## The final score, with everything that was counted.
func open_result(sim: MatchSim, stats: MatchStats, role: Role = Role.ALONE, line: String = "") -> void:
	for child: Node in _result.get_children():
		child.queue_free()
	var ours: int = sim.score[0]
	var theirs: int = sim.score[1]
	_heading(_result, "YOU WIN" if ours > theirs else "YOU LOSE" if ours < theirs else "TIE GAME")
	stats_table(_result, Vector2(LEFT, 215), sim, stats, "FINAL / SO" if sim.shootout != null else "FINAL / OT" if sim.is_overtime() else "FINAL")
	if line != "":
		UiKit.placed(_result, line, 28, Rect2(LEFT, 822, 1400, 36), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	var column: VBoxContainer = _column(_result, 868)
	if role == Role.ALONE:
		_first[Page.RESULT] = _button(column, "PLAY AGAIN", func() -> void: play_chosen.emit(), 46)
	else:
		_first[Page.RESULT] = _button(column, "BACK TO LOBBY", func() -> void: lobby_opened.emit(), 46)
	_button(column, "MAIN MENU", func() -> void: quit_to_menu.emit(), 34)
	_show(Page.RESULT)


## The two teams side by side. The period break uses it too.
static func stats_table(parent: Control, at: Vector2, sim: MatchSim, stats: MatchStats, title: String) -> void:
	const TABLE: float = 860.0
	UiKit.plate(parent, Rect2(at, Vector2(TABLE, 600)), UiKit.DARK, 0.0)
	for i: int in 2:
		var kit: TeamData = League.team(i)
		var x: float = at.x + (0.0 if i == 0 else TABLE - 310.0)
		UiKit.plate(parent, Rect2(x, at.y, 310, 150), kit.brand_colour, 0.0)
		UiKit.picture(parent, kit.crest, Rect2(x + (12 if i == 0 else 182), at.y + 17, 116, 116))
		UiKit.placed(parent, str(sim.score[i]), 120, Rect2(x + (140 if i == 0 else 12), at.y, 158, 150), Color.WHITE, UiKit.NUMBERS)
	UiKit.placed(parent, title, 44, Rect2(at.x + 310, at.y + 45, TABLE - 620, 60), UiKit.GOLD, UiKit.HEAVY)
	var rows: Array[Array] = [
		["SHOTS ON GOAL", stats.on_goal[0], stats.on_goal[1]],
		["SAVES", stats.saves[0], stats.saves[1]],
		["HITS", stats.hits[0], stats.hits[1]],
		["PASSES", "%d/%d" % [stats.passes_done[0], stats.passes[0]], "%d/%d" % [stats.passes_done[1], stats.passes[1]]],
		["FACEOFFS WON", stats.faceoffs[0], stats.faceoffs[1]],
		["STEALS", stats.steals[0], stats.steals[1]],
		["PENALTIES", stats.penalties[0], stats.penalties[1]],
		["POWER PLAYS", "%d/%d" % [stats.power_play_goals[0], stats.power_plays[0]], "%d/%d" % [stats.power_play_goals[1], stats.power_plays[1]]],
	]
	const ROW: float = 54.0
	for i: int in rows.size():
		var y: float = at.y + 160 + i * ROW
		if i % 2 == 0:
			UiKit.plate(parent, Rect2(at.x, y, TABLE, ROW), Color(1, 1, 1, 0.04), 0.0)
		UiKit.placed(parent, str(rows[i][0]), 30, Rect2(at.x, y, TABLE, ROW), UiKit.SOFT)
		UiKit.placed(parent, str(rows[i][1]), 42, Rect2(at.x + 60, y, 200, ROW), Color.WHITE, UiKit.HEAVY)
		UiKit.placed(parent, str(rows[i][2]), 42, Rect2(at.x + TABLE - 260, y, 200, ROW), Color.WHITE, UiKit.HEAVY)


# ---- pieces ----

func _heading(page: Control, words: String) -> void:
	UiKit.placed(page, words, 100, Rect2(LEFT, 80, 1400, 110), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.plate(page, Rect2(LEFT + 6, 188, 190, 8), UiKit.ICE)


func _column(page: Control, top: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.position = Vector2(LEFT, top)
	column.add_theme_constant_override("separation", 12)
	page.add_child(column)
	return column


func _button(parent: Control, words: String, action: Callable, size: int = 42, wide: float = WIDE) -> Button:
	return UiKit.button(parent, words, wide, func() -> void:
		clicked.emit()
		action.call(), size)


func _next_level(way: int = 1) -> void:
	settings.level = posmod(settings.level + way, GameSettings.LEVELS.size())
	_changed()


func _next_minutes(way: int = 1) -> void:
	var at: int = GameSettings.MINUTES.find(settings.minutes)
	settings.minutes = GameSettings.MINUTES[posmod(at + way, GameSettings.MINUTES.size())]
	_changed()


func _changed() -> void:
	settings.write()
	_refresh()
	settings_changed.emit()


func refresh() -> void:
	_refresh()


func _refresh() -> void:
	for button: Button in _level:
		button.text = "DIFFICULTY   " + GameSettings.LEVEL_NAMES[settings.level].to_upper()
	for button: Button in _minutes:
		button.text = "PERIODS   3 x %d MIN" % settings.minutes
	var size: int = GameSettings.PLAYERS[settings.players]
	for button: Button in _players:
		button.text = "GAME   %d ON %d%s" % [size, size, ", BIG RINK" if size > 3 and button != _players[0] else ""]
	_refs.text = "PENALTIES   " + GameSettings.REFS[settings.refs].to_upper()
	_offside.text = "OFFSIDE   " + ("ON" if settings.offside[settings.players] else "OFF")
	_icing.text = "ICING   " + ("ON" if settings.icing[settings.players] else "OFF")
	_mode.text = "MODE   " + ("VERSUS, AGAINST EACH OTHER" if mode == Link.Mode.VERSUS else "CO-OP, SAME TEAM")
	_side.text = "YOU   " + League.club(settings.team).nickname.to_upper()
	_other_side.text = "THEM   " + League.club(settings.foe).nickname.to_upper()
	for side: int in 2:
		_jerseys[side].text = "JERSEY   " + (League.Wear.keys()[settings.wear[side]] as String)
	_online_level.visible = mode == Link.Mode.COOP
	_match_list.refresh()
	_settings_list.refresh()
