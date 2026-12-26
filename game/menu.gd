class_name Menu
extends CanvasLayer
## Every screen that is not the game itself: main menu, team select, settings,
## controls, pause and the final score. Mouse, or arrow keys and Enter.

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

enum Page { MAIN, TEAMS, SETTINGS, CONTROLS, PAUSE, RESULT, ONLINE, HOST, JOIN, RULES }
## Playing alone, or which end of an online game this is.
enum Role { ALONE, HOST, FRIEND }

var settings: GameSettings

var _pages: Array[Control] = []
var _first: Array[Button] = []
var _page: Page = Page.MAIN
## Where Back goes from settings and controls.
var _home: Page = Page.MAIN
var _shade: TextureRect
var _level: Array[Button] = []
var _minutes: Array[Button] = []
var _volume: Button
var _crowd: Button
var _graphics: Button
var _screen: Button
var _cards: Array[Button] = []
var _yours: Array[Label] = []
var _result: Control
## Versus or co-op, for the next online game you host.
var mode: Link.Mode = Link.Mode.VERSUS
var _mode: Button
var _side: Button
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
## Where Back goes from the rules.
var _before_rules: Page = Page.TEAMS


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
	_build_settings()
	_build_controls()
	_build_pause()
	_build_online()
	_build_rules()
	_result = _pages[Page.RESULT]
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
		_show(_before_rules)
		return true
	if _page == Page.SETTINGS or _page == Page.CONTROLS:
		_show(_home)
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
	visible = true
	_page = page
	for i: int in _pages.size():
		_pages[i].visible = i == page
	# The mouse may be resting on a button of the page that just closed.
	if _first[page] != null and not _first[page].disabled:
		_first[page].grab_focus()


# ---- pages ----

func _build_main() -> void:
	var page: Control = _pages[Page.MAIN]
	UiKit.picture(page, load("res://assets/textures/league.png") as Texture2D, Rect2(LEFT - 10, 110, 560, 270)).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	var column: VBoxContainer = _column(page, 450)
	_first[Page.MAIN] = _button(column, "PLAY", func() -> void: _show(Page.TEAMS), 54)
	_button(column, "PLAY ONLINE", func() -> void: _show(Page.ONLINE))
	_button(column, "TUTORIAL", func() -> void: tutorial_chosen.emit())
	_button(column, "PRACTICE", func() -> void: practice_chosen.emit())
	_button(column, "SETTINGS", func() -> void: _show(Page.SETTINGS))
	_button(column, "CONTROLS", func() -> void: _show(Page.CONTROLS))
	_button(column, "QUIT", func() -> void: get_tree().quit())


func _build_teams() -> void:
	var page: Control = _pages[Page.TEAMS]
	_heading(page, "PICK YOUR TEAM")
	for i: int in 2:
		var kit: TeamData = load(SkaterView.TEAMS[i]) as TeamData
		var card := Button.new()
		card.position = Vector2(LEFT + i * 640, 220)
		card.size = Vector2(600, 440)
		var rest: StyleBoxFlat = UiKit.panel(Color(kit.brand_colour.darkened(0.35), 0.82))
		var lit: StyleBoxFlat = UiKit.panel(kit.brand_colour)
		lit.set_border_width_all(5)
		lit.border_color = UiKit.GOLD
		for state: String in ["normal", "hover", "pressed"]:
			card.add_theme_stylebox_override(state, rest)
		card.add_theme_stylebox_override("focus", lit)
		card.mouse_entered.connect(card.grab_focus)
		card.pressed.connect(func() -> void:
			clicked.emit()
			settings.team = i
			_changed())
		page.add_child(card)
		_cards.append(card)
		UiKit.picture(card, kit.crest, Rect2(170, 26, 260, 260))
		UiKit.placed(card, kit.city.to_upper(), 36, Rect2(0, 290, 600, 40), UiKit.SOFT)
		UiKit.placed(card, kit.nickname.to_upper(), 76, Rect2(0, 322, 600, 80), Color.WHITE, UiKit.HEAVY)
		_yours.append(UiKit.placed(card, "YOU", 32, Rect2(20, 14, 110, 46), UiKit.GOLD, UiKit.HEAVY))
	var row := HBoxContainer.new()
	row.position = Vector2(LEFT, 680)
	row.add_theme_constant_override("separation", 40)
	page.add_child(row)
	_players.append(_button(row, "", _next_players, 36, 600))
	_button(row, "RULES", _open_rules, 36, 600)
	row = HBoxContainer.new()
	row.position = Vector2(LEFT, 748)
	row.add_theme_constant_override("separation", 40)
	page.add_child(row)
	_level.append(_button(row, "", _next_level, 36, 600))
	_minutes.append(_button(row, "", _next_minutes, 36, 600))
	var column: VBoxContainer = _column(page, 836)
	_first[Page.TEAMS] = _button(column, "START GAME", func() -> void: play_chosen.emit(), 54)
	_button(column, "BACK", func() -> void: _show(Page.MAIN), 34)


func _build_settings() -> void:
	var page: Control = _pages[Page.SETTINGS]
	_heading(page, "SETTINGS")
	var column: VBoxContainer = _column(page, 230)
	_graphics = _button(column, "", _next_graphics, 38, 700)
	_first[Page.SETTINGS] = _graphics
	_screen = _button(column, "", func() -> void:
		settings.fullscreen = not settings.fullscreen
		_changed(), 38, 700)
	_volume = _button(column, "", func() -> void:
		settings.volume = (settings.volume + 1) % 11
		_changed(), 38, 700)
	_crowd = _button(column, "", func() -> void:
		settings.crowd = (settings.crowd + 1) % 11
		_changed(), 38, 700)
	_level.append(_button(column, "", _next_level, 38, 700))
	_minutes.append(_button(column, "", _next_minutes, 38, 700))
	_button(column, "RULES", _open_rules, 38, 700)
	_button(column, "BACK", go_back, 38, 700)
	UiKit.placed(page, "Difficulty, periods and rules start with the next game. If it runs slowly, lower the graphics.", 30,
		Rect2(LEFT, 850, 1200, 40), UiKit.SOFT, UiKit.LIGHT, HORIZONTAL_ALIGNMENT_LEFT)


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
	_button(column, "SETTINGS", func() -> void: _show(Page.SETTINGS))
	_button(column, "CONTROLS", func() -> void: _show(Page.CONTROLS))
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
	_side = _button(column, "", func() -> void:
		settings.team = 1 - settings.team
		_changed(), 38, 760)
	_minutes.append(_button(column, "", _next_minutes, 38, 760))
	_online_level = _button(column, "", _next_level, 38, 760)
	_level.append(_online_level)
	var rules := HBoxContainer.new()
	rules.add_theme_constant_override("separation", 20)
	column.add_child(rules)
	_players.append(_button(rules, "", _next_players, 38, 460))
	_button(rules, "RULES", _open_rules, 38, 280)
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
	_refs = _button(column, "", func() -> void:
		settings.refs = (settings.refs + 1) % GameSettings.REFS.size()
		_changed(), 42, 700)
	_offside = _button(column, "", func() -> void:
		settings.offside[settings.players] = not settings.offside[settings.players]
		_changed(), 42, 700)
	_icing = _button(column, "", func() -> void:
		settings.icing[settings.players] = not settings.icing[settings.players]
		_changed(), 42, 700)
	_button(column, "BACK", go_back, 42, 700)
	_note(page, "Penalties come from mistimed plays: a poke through\nhis legs, a bad stick lift, a hit in the back or on\na man without the puck.\n\nOffside and icing are kept separately for 3 on 3 and\n5 on 5. Rules start with the next game.", 640)


func _open_rules() -> void:
	_before_rules = _page
	_show(Page.RULES)


func _next_players() -> void:
	settings.players = (settings.players + 1) % GameSettings.PLAYERS.size()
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
		var kit: TeamData = SkaterView.team_data(i)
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


func _next_level() -> void:
	settings.level = (settings.level + 1) % GameSettings.LEVELS.size()
	_changed()


func _next_minutes() -> void:
	var at: int = GameSettings.MINUTES.find(settings.minutes)
	settings.minutes = GameSettings.MINUTES[(at + 1) % GameSettings.MINUTES.size()]
	_changed()


func _next_graphics() -> void:
	settings.graphics = (settings.graphics + 1) % GameSettings.GRAPHICS.size()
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
		button.text = "GAME   %d ON %d%s" % [size, size, ", BIG RINK" if size > 3 and button != _players[1] else ""]
	_refs.text = "PENALTIES   " + GameSettings.REFS[settings.refs].to_upper()
	_offside.text = "OFFSIDE   " + ("ON" if settings.offside[settings.players] else "OFF")
	_icing.text = "ICING   " + ("ON" if settings.icing[settings.players] else "OFF")
	_volume.text = "SOUND   " + ("OFF" if settings.volume == 0 else "%d" % settings.volume)
	_crowd.text = "CROWD   " + ("OFF" if settings.crowd == 0 else "%d" % settings.crowd)
	_mode.text = "MODE   " + ("VERSUS, AGAINST EACH OTHER" if mode == Link.Mode.VERSUS else "CO-OP, SAME TEAM")
	_side.text = "YOUR TEAM   " + (load(SkaterView.TEAMS[settings.team]) as TeamData).nickname.to_upper()
	_online_level.visible = mode == Link.Mode.COOP
	_graphics.text = "GRAPHICS   " + GameSettings.GRAPHICS[settings.graphics].to_upper()
	_screen.text = "SCREEN   " + ("FULLSCREEN" if settings.fullscreen else "WINDOW")
	for i: int in 2:
		_yours[i].visible = settings.team == i
