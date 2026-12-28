class_name Menu
extends CanvasLayer
## Every screen that is not the game itself, each a scene of its own, and the way
## from one to the next. Mouse, or arrow keys (or WASD) and Enter.

signal play_chosen
signal practice_chosen
## Play the next game of the season, and look at the season again after one.
signal season_game_chosen
signal season_opened
## The same for the career.
signal pro_game_chosen
signal pro_opened
signal tutorial_chosen
signal resumed
signal quit_to_menu
signal clicked
## One of SoundBoard's sounds.
signal heard(sound: String, loudness: float)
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

## SHARED is the match settings of a game with a friend, and RULES is where the
## friend watches the host set them. TEAMS is for both.
enum Page { MAIN, TEAMS, MATCH, SETTINGS, CONTROLS, PAUSE, RESULT, ONLINE, HOST, JOIN, SHARED, RULES, SLIDERS, PLAYERS, CREATOR, SEASON, NEW_SEASON, SEASON_RULES, PRO, NEW_PRO, PRO_RULES, CREDITS, CELLIES }
## Playing alone, or which end of an online game this is.
enum Role { ALONE, HOST, FRIEND }

## Room for the longest team name in a list.
const NAME_WIDE: float = 380.0
const BACK_LOUD: float = 0.8

## One controller's stick or arrows, held.
class Held:
	extends RefCounted
	var stick := Vector2.ZERO
	var way := Vector2i.ZERO
	## Seconds until it moves on by itself.
	var wait: float = 0.0


var settings: GameSettings
## Versus or co-op, for the next online game you host.
var mode: Link.Mode = Link.Mode.VERSUS
## Who plays whom in what online. Your own side is always 0.
var lineup := GameSettings.new()
## Null until you start one or open the page.
var season: Season
## The game being played counts for it.
var season_game: bool = false
## Null until you start one or open the page.
var career: ProCareer
var pro_game: bool = false
## The host is done with the rules, so his friend may pick a team.
var teams_open: bool = false

const PAD_WAYS: Dictionary[int, Vector2i] = {JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN,
	JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT}
var _pages: Array[Control] = []
var _screens: Array[Control] = []
var _page: Page = Page.MAIN
var _pad_tuning: PadTuning = load(LocalInput.PAD_FILE) as PadTuning
## What each controller is holding: two people can be at it at once.
var _held: Dictionary[int, Held] = {}
## Where Back goes from settings, and from controls.
var _home: Page = Page.MAIN
var _before_controls: Page = Page.SETTINGS
var _before_sliders: Page = Page.MATCH
var _boxes: MenuBoxes
var _teams: TeamSelect
var _match_list: MenuList
var _shared_list: MenuList
var _rules_list: MenuList
var _settings_list: MenuList
var _slider_list: SliderPage
## The line of the friend's list that sums up the sliders.
var _style_row: MenuList.Row
var _controls: ControlsPage
var _pause: PauseList
var _result: ResultPage
var _online_boxes: OnlineBoxes
var _host: InvitePage
var _join: InvitePage
var _men: MenuMen
var _cellies: CellyPage
var _roster: RosterPage
var _creator: CreatorPage
var _season: SeasonPage
var _pro: ProPage
var _pro_creator: ProCreator
var _pro_rules: MenuList
var _new_season: MenuList
var _season_rules: MenuList
var _season_team: MenuList.Row
## What the new season will be.
var _new_club: int = 0
var _new_length: int = 0
## The game with a friend, if there is one, and whether TEAMS is about it.
var _online: Online
var _shared: bool = false


func build(p_settings: GameSettings) -> void:
	settings = p_settings
	layer = 5
	for i: int in Page.size():
		var page := Control.new()
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.visible = false
		add_child(page)
		_pages.append(page)
		_screens.append(null)
	_men = MenuMen.new()
	add_child(_men)
	_men.build()
	_build_main()
	_build_teams()
	_build_players()
	_build_lists()
	_build_season()
	_build_pro()
	_build_controls()
	_build_pause()
	_build_result()
	_build_online()
	visibility_changed.connect(_on_shown)
	_refresh()


func open_main() -> void:
	_home = Page.MAIN
	_show(Page.MAIN)


func open_pause(role: Role = Role.ALONE, sim: MatchSim = null) -> void:
	_home = Page.PAUSE
	_pause.set_game(sim, role == Role.ALONE and not season_game and not pro_game)
	if _online != null:
		show_online(_online)
	_show(Page.PAUSE)


## The final score, with everything that was counted.
func open_result(sim: MatchSim, stats: MatchStats, role: Role = Role.ALONE, line: String = "") -> void:
	_show(Page.RESULT)
	if pro_game:
		line = "Your grade: %s%s" % [ProNight.letter(career.last["grade"], career.tuning), ", %d skill points" % career.last["points"] if int(career.last["points"]) > 0 else ""]
		if int(career.last["tasks"]) > 0:
			line += "\n%d of the coach's %d goals" % [career.last["done"], career.last["tasks"]]
	_result.open(sim, stats, "Career" if pro_game else "Season" if season_game else "Play again" if role == Role.ALONE else "Back to lobby", line)


## True if Escape did something here, such as leaving the controls page.
func go_back() -> bool:
	match _page:
		Page.CONTROLS:
			if _controls.cancel():
				pass
			elif _before_controls == Page.SETTINGS:
				_open_settings(_settings_list.line)
			else:
				_show(_before_controls)
		Page.SETTINGS:
			_show(_home)
		Page.CREDITS:
			_open_settings(_settings_list.line)
		Page.CELLIES:
			if not _cellies.cancel():
				_open_settings(_settings_list.line)
		Page.SLIDERS:
			_show(_before_sliders)
			var list: MenuList = _screens[_before_sliders]
			list.open(list.line)
		Page.MATCH:
			_open_teams(1)
		Page.TEAMS:
			if _shared:
				_leave_lobby()
			elif not _teams.go_back():
				_show(Page.MAIN)
		Page.SEASON:
			if not _season.end_show():
				_show(Page.MAIN)
		Page.PRO:
			if not _pro.end_show():
				_show(Page.MAIN)
		Page.ONLINE, Page.PLAYERS:
			_show(Page.MAIN)
		Page.CREATOR:
			_open_players()
		Page.SEASON_RULES:
			open_season()
		Page.PRO_RULES:
			open_pro()
		Page.NEW_PRO:
			if career != null:
				open_pro()
			else:
				_show(Page.MAIN)
		Page.NEW_SEASON:
			if season != null:
				open_season()
			else:
				_show(Page.MAIN)
		Page.SHARED:
			_show(Page.HOST)
		Page.HOST, Page.JOIN, Page.RULES:
			online_closed.emit()
			_show(Page.ONLINE)
		_:
			return false
	return true


## Whether the name of the song may stay on this screen, and whether it has no room at all.
func keeps_song() -> bool:
	return _page == Page.MAIN


func hides_song() -> bool:
	return not (_page in [Page.MAIN, Page.PAUSE, Page.CONTROLS, Page.CREDITS] or _screens[_page] is MenuList)


## The game stops behind these screens. Behind the others something is showing.
func can_pause_play(demo: bool) -> bool:
	return not demo and _page != Page.RESULT


func can_resume() -> bool:
	return _page == Page.PAUSE


func _show(page: Page) -> void:
	if page != _page:
		_drop_pictures()
	_page = page
	visible = true
	_rest_the_game()
	for i: int in _pages.size():
		_pages[i].visible = i == page
	if page == Page.PAUSE:
		_pause.open()
	if page == Page.HOST or page == Page.JOIN:
		(_screens[page] as InvitePage).open()


## Nothing is drawn in the arena while a menu covers it.
func _rest_the_game() -> void:
	get_viewport().disable_3d = visible


## The pictures are big, so they only stay in memory while they are looked at.
func _on_shown() -> void:
	_rest_the_game()
	if not visible:
		_drop_pictures()
	elif _page == Page.TEAMS:
		_teams.open(_teams.who)
	elif _page == Page.PLAYERS:
		_roster.open(_roster.which)
	elif _page == Page.CELLIES:
		_cellies.open()
	elif _page == Page.CREATOR:
		_creator.open()
	elif _page == Page.SEASON:
		_season.open(season)
	elif _page == Page.PRO:
		_pro.open(career)
	elif _page == Page.NEW_PRO:
		_open_new_pro()
	elif _screens[_page] is MenuList:
		var list: MenuList = _screens[_page]
		list.open(list.line)


func _drop_pictures() -> void:
	if _page in [Page.TEAMS, Page.PAUSE, Page.RESULT, Page.PLAYERS, Page.CREATOR, Page.SEASON, Page.PRO, Page.NEW_PRO, Page.CELLIES] or _screens[_page] is MenuList:
		_screens[_page].call(&"close")


## The left stick and the arrows of a controller move on while they are held.
func _process(delta: float) -> void:
	if not visible:
		return
	for device: int in _held:
		var held: Held = _held[device]
		if held.way == Vector2i.ZERO:
			continue
		held.wait -= delta
		if held.wait <= 0.0:
			held.wait = _pad_tuning.repeat_every
			_teams.hand = device
			_screens[_page].call(&"steer", held.way)


## True if it was for the menu.
func _take_pad(event: InputEvent) -> bool:
	_teams.hand = event.device
	if not _held.has(event.device):
		_held[event.device] = Held.new()
	var stick := event as InputEventJoypadMotion
	if stick != null:
		if stick.axis > JOY_AXIS_LEFT_Y:
			return false
		var held: Held = _held[event.device]
		held.stick[stick.axis] = stick.axis_value
		if held.stick.length() < _pad_tuning.rest:
			_pad_steer(held, Vector2i.ZERO)
		elif held.stick.length() > _pad_tuning.push and held.way == Vector2i.ZERO:
			var across: bool = absf(held.stick.x) > absf(held.stick.y)
			_pad_steer(held, Vector2i(int(signf(held.stick.x)), 0) if across else Vector2i(0, int(signf(held.stick.y))))
		return true
	var button: InputEventJoypadButton = event as InputEventJoypadButton
	if PAD_WAYS.has(button.button_index):
		_pad_steer(_held[event.device], PAD_WAYS[button.button_index] if button.pressed else Vector2i.ZERO)
		return true
	if not button.pressed:
		return false
	match button.button_index:
		Pad.ACCEPT:
			_screens[_page].call(&"accept")
			return true
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if _page == Page.TEAMS:
				_teams.change(1 if button.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
			return true
		JOY_BUTTON_X:
			if _page == Page.TEAMS:
				_teams.press_square()
			return true
	return false


func _pad_steer(held: Held, way: Vector2i) -> void:
	if way == held.way:
		return
	held.way = way
	held.wait = _pad_tuning.repeat_after
	if way != Vector2i.ZERO:
		_screens[_page].call(&"steer", way)


## The controller was picked up, or put down.
func name_keys() -> void:
	_teams.name_keys()
	_controls.refresh()
	_cellies.name_keys()
	_season.name_keys()
	_pro.name_keys()
	_join.name_keys()
	for screen: Control in _screens:
		if screen is MenuList:
			(screen as MenuList).name_keys()


## Nothing here has focus: keys steer the screen directly, unless he is typing.
func _input(event: InputEvent) -> void:
	if not visible:
		_held.clear()
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		var typing: Control = get_viewport().gui_get_focus_owner()
		if typing is LineEdit and event is InputEventJoypadButton:
			typing.release_focus()
		if _take_pad(event):
			get_viewport().set_input_as_handled()
		return
	_teams.hand = LocalInput.KEYS
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and _page == Page.TEAMS and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_teams.roll(-1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if _page == Page.TEAMS and key.physical_keycode == KEY_TAB:
		if not key.echo:
			_teams.press_square()
		get_viewport().set_input_as_handled()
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
	var screen: Control = _screens[_page]
	if accepted:
		screen.call(&"accept")
	else:
		screen.call(&"steer", way)


# ---- pages ----

## Fills its page.
func _fill(page: Page, screen: Control) -> void:
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pages[page].add_child(screen)
	_screens[page] = screen


func _build_main() -> void:
	_boxes = MenuBoxes.new()
	_fill(Page.MAIN, _boxes)
	_boxes.build()
	_boxes.chosen.connect(_open_box)


func _open_box(which: MenuBoxes.Box) -> void:
	clicked.emit()
	match which:
		MenuBoxes.Box.PLAY:
			_open_teams()
			_teams.gather()
		MenuBoxes.Box.PRO:
			open_pro()
		MenuBoxes.Box.SEASON:
			open_season()
		MenuBoxes.Box.ONLINE:
			_show(Page.ONLINE)
		MenuBoxes.Box.PLAYERS:
			_open_players()
		MenuBoxes.Box.PRACTICE:
			practice_chosen.emit()
		MenuBoxes.Box.TUTORIAL:
			tutorial_chosen.emit()
		MenuBoxes.Box.SETTINGS:
			_open_settings()
		MenuBoxes.Box.QUIT:
			get_tree().quit()


## Every team's men, and the ones you make yourself.
func _build_players() -> void:
	_roster = RosterPage.new()
	_fill(Page.PLAYERS, _roster)
	_roster.build()
	_roster.which = settings.team
	_roster.clicked.connect(func() -> void: clicked.emit())
	_roster.back_pressed.connect(_click_back)
	_roster.create_pressed.connect(func() -> void:
		clicked.emit()
		_show(Page.CREATOR)
		_creator.open())
	_creator = CreatorPage.new()
	_fill(Page.CREATOR, _creator)
	_creator.build(settings, _men)
	_creator.clicked.connect(func() -> void: clicked.emit())
	_creator.changed.connect(_changed)
	_creator.back_pressed.connect(_click_back)


func _open_players() -> void:
	_show(Page.PLAYERS)
	_roster.open(_roster.which)


func _build_teams() -> void:
	_teams = TeamSelect.new()
	_fill(Page.TEAMS, _teams)
	_teams.build(settings, _men)
	_teams.changed.connect(func() -> void:
		if _shared:
			_picked()
		else:
			_changed())
	_teams.clicked.connect(func() -> void: clicked.emit())
	_teams.left_pressed.connect(func() -> void:
		if _shared:
			clicked.emit()
			_leave_lobby()
		else:
			_click_back())
	_teams.side_pressed.connect(_switch_side)
	_teams.finished.connect(func() -> void:
		clicked.emit()
		if not _shared:
			_show(Page.MATCH)
			_match_list.open(0)
		elif _online.host != null:
			host_started.emit()
		else:
			ready_pressed.emit())


## A game on your own.
func _open_teams(who: int = 0) -> void:
	_shared = false
	_teams.use(settings, null, settings.star())
	_show(Page.TEAMS)
	_teams.open(who)


## Which of GameSettings.PLAYERS the rules on the screen are for. Four people on one team need five a side.
func _size() -> int:
	return GameSettings.PLAYERS.size() - 1 if _page == Page.MATCH and settings.is_crowded() else settings.players


func _build_lists() -> void:
	var on_off := func(on: bool) -> String: return "On" if on else "Off"
	var loud := func(level: int) -> String: return "Off" if level == 0 else str(level)
	var level := MenuList.Row.new("Level", "level", "How good the computer's players are.",
		func() -> String: return GameSettings.LEVEL_NAMES[settings.level], _next_level)
	var rows: Array[MenuList.Row] = [
		MenuList.Row.new("Players", "players", "Three skaters a side, or the full five.",
			func() -> String: return "%d on %d" % [GameSettings.PLAYERS[_size()], GameSettings.PLAYERS[_size()]], _next_players),
		MenuList.Row.new("Periods", "periods", "How long each of the three periods lasts.",
			func() -> String: return "%d min" % settings.minutes, _next_minutes),
		_style(),
		MenuList.Row.new("Sliders", "hits", "Hits, glass, speed, shots, goalies and more, each from 0 to 100.",
			func() -> String: return "", func(_way: int) -> void: _open_sliders()),
		MenuList.Row.new("Offside", "offside", "Whistle if you cross the blue line before the puck.",
			func() -> String: return on_off.call(settings.offside[_size()]), _next_offside),
		MenuList.Row.new("Icing", "icing", "Whistle if you fire the puck the length of the ice.",
			func() -> String: return on_off.call(settings.icing[_size()]), _next_icing)]
	# The same rules for a game with a friend, who sees them change.
	var shared: Array[MenuList.Row] = [MenuList.Row.new("Mode", "versus", "Against each other, or all on one team. Everybody can switch sides later.",
		func() -> String: return "Versus" if mode == Link.Mode.VERSUS else "Co-op", func(_way: int) -> void:
			mode = Link.Mode.COOP if mode == Link.Mode.VERSUS else Link.Mode.VERSUS
			_changed())]
	shared.append_array(rows)
	var co_op_level := MenuList.Row.new("Level", "level", "How good the other team is, in co-op.",
		func() -> String: return GameSettings.LEVEL_NAMES[settings.level], _next_level)
	co_op_level.usable = func() -> bool: return mode == Link.Mode.COOP
	shared.append(co_op_level)
	_shared_list = _list(Page.SHARED, "Match settings", shared, "Next")
	_shared_list.finished.connect(open_lobby)
	_build_rules()
	_build_sliders()
	rows.insert(1, level)
	var here: Array[MenuList.Row] = rows.duplicate()
	here[0] = MenuList.Row.new("Players", "players", "Three skaters a side, or the full five.", rows[0].value, _next_players)
	here[0].usable = func() -> bool: return not settings.is_crowded()
	_match_list = _list(Page.MATCH, "Match settings", here, "Start")
	_match_list.finished.connect(func() -> void: play_chosen.emit())
	_season_rules = _list(Page.SEASON_RULES, "Match settings", rows, "Back")
	_season_rules.finished.connect(func() -> void: go_back())
	# A career keeps the number of players it started with.
	_pro_rules = _list(Page.PRO_RULES, "Match settings", rows.slice(1), "Back")
	_pro_rules.finished.connect(func() -> void: go_back())
	rows = [
		MenuList.Row.new("Sound", "sound", "How loud the whole game is.",
			func() -> String: return loud.call(settings.volume), func(way: int) -> void:
				settings.volume = posmod(settings.volume + way, 11)
				_changed()),
		MenuList.Row.new("Music", "style", "Behind the menus, and in the arena when play stops.",
			func() -> String: return loud.call(settings.music), func(way: int) -> void:
				settings.music = posmod(settings.music + way, 11)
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
			func() -> String: return "", func(_way: int) -> void: _open_controls()),
		MenuList.Row.new("Cellies", "crowd", "The four you can pick from after you score.",
			func() -> String: return "", func(_way: int) -> void:
				_show(Page.CELLIES)
				_cellies.open()),
		MenuList.Row.new("Credits", "versus", "Who made the songs and the sounds.",
			func() -> String: return "", func(_way: int) -> void: _show(Page.CREDITS))]
	_cellies = CellyPage.new()
	_fill(Page.CELLIES, _cellies)
	_cellies.build(settings, _men, _changed)
	_cellies.clicked.connect(func() -> void: clicked.emit())
	_cellies.finished.connect(func() -> void: go_back())
	_settings_list = _list(Page.SETTINGS, "Settings", rows, "Back")
	_settings_list.finished.connect(func() -> void: go_back())


## Saved slider positions.
func _style() -> MenuList.Row:
	return MenuList.Row.new("Style", "style", "Sim is closest to real hockey. Arcade is faster and wilder.",
		func() -> String: return GameSettings.style_name(settings.rules()), func(way: int) -> void:
			settings.next_style(way)
			_changed())


func _build_sliders() -> void:
	_slider_list = SliderPage.new()
	_fill(Page.SLIDERS, _slider_list)
	_slider_list.build_for(settings)
	_slider_list.clicked.connect(func() -> void: clicked.emit())
	_slider_list.changed.connect(_changed)
	_slider_list.finished.connect(func() -> void: go_back())


func _open_sliders() -> void:
	_before_sliders = _page
	_show(Page.SLIDERS)
	_slider_list.open(0)


## What the host is setting, on his friend's screen.
func _build_rules() -> void:
	var shows := func(words: String, picture: String, value: Callable) -> MenuList.Row:
		return MenuList.Row.new(words, picture, "The host is setting the rules. The teams are next.", func() -> String:
			var setup: LobbySetup = _online.setup() if _online != null else null
			return value.call(setup) if setup != null else "", func(_way: int) -> void: pass)
	var rows: Array[MenuList.Row] = [
		shows.call("Mode", "versus", func(s: LobbySetup) -> String: return "Versus" if s.mode == Link.Mode.VERSUS else "Co-op"),
		shows.call("Players", "players", func(s: LobbySetup) -> String: return "%d on %d" % [s.size(), s.size()]),
		shows.call("Periods", "periods", func(s: LobbySetup) -> String: return "%d min" % s.minutes),
		shows.call("Style", "style", func(s: LobbySetup) -> String: return GameSettings.style_name(s.rules)),
		shows.call("Penalties", "penalties", func(s: LobbySetup) -> String: return GameSettings.refs_shown(s.rules[1])),
		shows.call("Offside", "offside", func(s: LobbySetup) -> String: return "On" if s.rules[2] else "Off"),
		shows.call("Icing", "icing", func(s: LobbySetup) -> String: return "On" if s.rules[3] else "Off"),
		shows.call("Level", "level", func(s: LobbySetup) -> String: return GameSettings.LEVEL_NAMES[s.level])]
	rows[-1].usable = func() -> bool: return _online == null or _online.setup() == null or _online.setup().mode == Link.Mode.COOP
	_style_row = rows[3]
	_rules_list = _list(Page.RULES, "Match settings", rows, "Leave")
	_rules_list.watching = true
	_rules_list.finished.connect(func() -> void: go_back())


func _list(page: Page, title: String, rows: Array[MenuList.Row], last_words: String, value_wide: float = MenuList.VALUE) -> MenuList:
	var list := MenuList.new()
	_fill(page, list)
	list.build(title, rows, last_words, value_wide)
	list.back_pressed.connect(_click_back)
	list.clicked.connect(func() -> void: clicked.emit())
	return list


func _open_settings(line: int = 0) -> void:
	_show(Page.SETTINGS)
	_settings_list.open(line)


# ---- the season ----

func _build_season() -> void:
	_season = SeasonPage.new()
	_fill(Page.SEASON, _season)
	_season.build()
	_season.clicked.connect(func() -> void: clicked.emit())
	_season.heard.connect(func(sound: String, loudness: float) -> void: heard.emit(sound, loudness))
	_season.play_pressed.connect(func() -> void: season_game_chosen.emit())
	_season.moved_on.connect(func() -> void: season.write())
	_season.back_pressed.connect(go_back)
	_season.new_pressed.connect(_open_new_season)
	_season.rules_pressed.connect(func() -> void:
		_show(Page.SEASON_RULES)
		_season_rules.open(0))
	var lengths: PackedInt32Array = (load("res://tuning/season.tres") as SeasonTuning).lengths
	_new_club = settings.team
	_new_length = lengths[0]
	_season_team = MenuList.Row.new("Team", _rink_of(_new_club), "", func() -> String: return League.club(_new_club).nickname, Callable())
	_season_team.turn = func(way: int) -> void:
		_new_club = League.next(_new_club, way)
		_season_team.picture = _rink_of(_new_club)
		_tell_about(_season_team)
		_new_season.open(0)
	var games := MenuList.Row.new("Games", "crowd", "The top 16 teams then play for the cup, best of 3.",
		func() -> String: return str(_new_length), func(way: int) -> void:
			_new_length = lengths[posmod(lengths.find(_new_length) + way, lengths.size())]
			_new_season.refresh())
	_new_season = _list(Page.NEW_SEASON, "New season", [_season_team, games] as Array[MenuList.Row], "Start", NAME_WIDE)
	_new_season.finished.connect(func() -> void:
		season = Season.begin(_new_club, _new_length, int(Time.get_unix_time_from_system()))
		season.write()
		open_season())


static func _rink_of(club: int) -> String:
	return TeamSelect.rink_picture(club).get_file().get_basename()


func _tell_about(row: MenuList.Row) -> void:
	var kit: TeamData = League.club(_new_club)
	row.help = "Overall %d. Offense %d, defense %d, goalie %d." % kit.shown_ratings()
	if season != null and not season.is_over():
		row.help += " Starting ends the season you are in."


## The season you are in, or the start of a new one.
func open_season() -> void:
	if season == null:
		season = Season.read()
	if season == null:
		_open_new_season()
		return
	_show(Page.SEASON)
	_season.open(season)


func _open_new_season() -> void:
	_show(Page.NEW_SEASON)
	_tell_about(_season_team)
	_new_season.open(0)


# ---- the career ----

func _build_pro() -> void:
	_pro = ProPage.new()
	_fill(Page.PRO, _pro)
	_pro.build()
	_pro.clicked.connect(func() -> void: clicked.emit())
	_pro.heard.connect(func(sound: String, loudness: float) -> void: heard.emit(sound, loudness))
	_pro.play_pressed.connect(func() -> void: pro_game_chosen.emit())
	_pro.moved_on.connect(func() -> void: career.write())
	_pro.back_pressed.connect(go_back)
	_pro.new_pressed.connect(_open_new_pro)
	_pro.rules_pressed.connect(func() -> void:
		_show(Page.PRO_RULES)
		_pro_rules.open(0))
	_pro_creator = ProCreator.new()
	_fill(Page.NEW_PRO, _pro_creator)
	_pro_creator.build(_men)
	_pro_creator.clicked.connect(func() -> void: clicked.emit())
	_pro_creator.back_pressed.connect(_click_back)
	_pro_creator.made.connect(func(player: CreatedPlayer, position: int, size: int, length: int) -> void:
		career = ProCareer.begin(player, position, size, length, int(Time.get_unix_time_from_system()))
		career.write()
		open_pro())


## The career you are in, or the start of a new one.
func open_pro() -> void:
	if career == null:
		career = ProCareer.read()
	if career == null:
		_open_new_pro()
		return
	_show(Page.PRO)
	_pro.open(career)


func _open_new_pro() -> void:
	_show(Page.NEW_PRO)
	_pro_creator.open(settings.team, settings.star(), career != null)


func _build_controls() -> void:
	_controls = ControlsPage.new()
	_fill(Page.CONTROLS, _controls)
	_controls.build()
	_controls.back_pressed.connect(_click_back)
	_controls.clicked.connect(func() -> void: clicked.emit())
	_controls.changed.connect(_changed)
	var credits := CreditsPage.new()
	_fill(Page.CREDITS, credits)
	credits.build()
	credits.back_pressed.connect(_click_back)


func _open_controls() -> void:
	_before_controls = _page
	_controls.refresh()
	_show(Page.CONTROLS)


func _click_back() -> void:
	heard.emit("back", BACK_LOUD)
	go_back()


func _build_pause() -> void:
	_pause = PauseList.new()
	_fill(Page.PAUSE, _pause)
	_pause.build(_men)
	_pause.chosen.connect(_choose_in_pause)


func _choose_in_pause(which: PauseList.Item) -> void:
	clicked.emit()
	match which:
		PauseList.Item.RESUME:
			resumed.emit()
		PauseList.Item.NEW_GAME:
			play_chosen.emit()
		PauseList.Item.SETTINGS:
			_open_settings()
		PauseList.Item.CONTROLS:
			_open_controls()
		PauseList.Item.MAIN_MENU:
			quit_to_menu.emit()


func _build_result() -> void:
	_result = ResultPage.new()
	_fill(Page.RESULT, _result)
	_result.build(_men)
	_result.menu_pressed.connect(func() -> void:
		clicked.emit()
		quit_to_menu.emit())
	_result.again_pressed.connect(func() -> void:
		clicked.emit()
		if _online != null and _online.connected():
			lobby_opened.emit()
		elif season_game:
			season_opened.emit()
		elif pro_game:
			pro_opened.emit()
		else:
			play_chosen.emit())


# ---- playing with friends ----

## Host: the invite, then the match settings, then the teams. Friends: the invite,
## then the teams.
func _build_online() -> void:
	_online_boxes = OnlineBoxes.new()
	_fill(Page.ONLINE, _online_boxes)
	_online_boxes.build(settings.player_name)
	_online_boxes.name_changed.connect(func(name: String) -> void:
		settings.player_name = name
		_changed())
	_online_boxes.back_chosen.connect(_click_back)
	_online_boxes.host_chosen.connect(func() -> void:
		clicked.emit()
		open_host()
		host_opened.emit())
	_online_boxes.join_chosen.connect(func() -> void:
		clicked.emit()
		open_join())
	_host = _invite_page(Page.HOST, "host")
	_host.main_pressed.connect(_copy_invite)
	_host.other_pressed.connect(func() -> void:
		clicked.emit()
		friend_code_pasted.emit(DisplayServer.clipboard_get()))
	_host.next_pressed.connect(func() -> void:
		clicked.emit()
		open_shared())
	_join = _invite_page(Page.JOIN, "join")
	_join.main_pressed.connect(func() -> void:
		if _has_door():
			_copy_invite())
	_join.entered.connect(func(words: String) -> void:
		clicked.emit()
		invite_pasted.emit(words))
	_join.other_pressed.connect(func() -> void:
		clicked.emit()
		if _has_door():
			online_closed.emit()
		else:
			friend_code_wanted.emit())


func _invite_page(page: Page, picture: String) -> InvitePage:
	var made := InvitePage.new()
	_fill(page, made)
	made.build(picture)
	made.back_pressed.connect(_click_back)
	return made


## Your own router is open and the host is to call you.
func _has_door() -> bool:
	return _online != null and _online.join != null and _online.join.waiting


func _copy_invite() -> void:
	clicked.emit()
	DisplayServer.clipboard_set(_online.invite)
	invite_copied.emit()


func open_host() -> void:
	lineup = GameSettings.new()
	lineup.team = settings.team
	lineup.foe = settings.foe
	lineup.wear = Vector2i(settings.wear[0], League.Wear.AWAY)
	lineup.put_on(0, lineup.wear[0])
	teams_open = false
	_show(Page.HOST)


func open_join() -> void:
	lineup = GameSettings.new()
	_show(Page.JOIN)


## The host's second step: the rules.
func open_shared() -> void:
	_show(Page.SHARED)
	_shared_list.open(0)
	_let_friend_pick(false)


## Tells the friends whether to look at the rules or at the teams.
func _let_friend_pick(on: bool) -> void:
	teams_open = on
	if _online != null and _online.host != null:
		settings_changed.emit()


## The last step, for everybody: sides, teams and jerseys.
func open_lobby() -> void:
	_shared = true
	_set_table()
	_show(Page.TEAMS)
	_teams.open()
	_let_friend_pick(true)


## One step back for the host, all the way out for the friend.
func _leave_lobby() -> void:
	if _online.host != null:
		open_shared()
	else:
		online_closed.emit()
		_show(Page.ONLINE)


func _switch_side() -> void:
	if _online.host != null:
		_online.host.choose_side(_online.host.myself, 1)
	elif _online.join != null and _online.join.connected:
		_online.join.ask_side(1 - _online.join.myself.team)


## You changed a team or jersey for the game with your friend.
func _picked() -> void:
	settings.team = lineup.team
	settings.write()
	if _online.join != null and _online.join.connected:
		_online.join.set_stage(Link.Stage.LOBBY)
		_online.join.pick(lineup.team, lineup.wear[0])
		_set_table()
	else:
		settings_changed.emit()


## The friend wants this team in this jersey.
func friend_picked(team: int, jersey: int) -> void:
	lineup.take(1, team, jersey)
	settings_changed.emit()
	if visible and _page == Page.TEAMS:
		_teams.refresh()


## What the host says goes, turned round if you play against him.
func _hear_lineup() -> void:
	var join: JoinLink = _online.join
	var turned: bool = join.myself.team == 1
	# The first one there brings his own team.
	var alone: bool = join.others().all(func(who: Person) -> bool: return who.team == 0 or who.place > join.myself.place)
	if turned and alone and not join.has_picked():
		join.pick(settings.team, League.Wear.AWAY)
	if not join.is_settled():
		return
	var teams := Vector2i(join.setup.team, join.setup.foe)
	var wear: Vector2i = join.setup.wear
	lineup.away = turned
	lineup.team = teams.y if turned else teams.x
	lineup.foe = teams.x if turned else teams.y
	lineup.wear = Vector2i(wear.y, wear.x) if turned else wear


func _set_table() -> void:
	var setup: LobbySetup = _online.setup()
	if setup == null:
		return
	var link: Link = _online.link()
	var hosting: bool = _online.host != null
	var ours: int = link.myself.team
	var table := TeamSelect.Table.new()
	table.myself = link.myself
	for who: Person in link.people:
		table.sides[0 if who.team == ours else 1].append(who)
	var versus: bool = not table.sides[1].is_empty()
	table.names[1] = "Other side" if versus else "Computer"
	# The host picks for his side, and those who play against him for theirs.
	table.hands[0] = hosting or ours == 1
	table.hands[1] = hosting and not versus
	var ready: bool = _online.status_here() == "READY"
	table.rules = setup.words()
	table.hint = _online.status
	table.left_words = "Match settings" if hosting else "Leave"
	table.next_words = "Start" if hosting else "Cancel" if ready else "Ready"
	table.can_go = not hosting or _online.can_start()
	_teams.use(lineup, table, settings.star())


static func _plain(words: String) -> String:
	return words.left(1) + words.substr(1).to_lower()


## Where hosting or joining has got to.
func show_online(online: Online) -> void:
	_online = online
	var hosting: bool = online.host != null
	var together: bool = online.connected()
	var known: bool = together and online.link().others().any(func(who: Person) -> bool: return who.name != "")
	var in_now: int = online.link().people.size() if together else 1
	if hosting and in_now > 1 and online.setup() != null:
		mode = online.setup().mode
	_host.say(online.friend_name() + (" is in" if in_now == 2 else " are in") if known else "Host a game",
		"Your invite is ready" if online.invite != "" else "Getting your invite..." if hosting else "No invite",
		"Copied" if online.invited else "Copy", online.invite != "", "Not working? Paste a friend code" if in_now < Link.MOST_PEOPLE else "",
		("%d of %d people are in. The same invite is for everybody." % [in_now, Link.MOST_PEOPLE] if hosting and not online.host.calling else online.status) if known else online.status, known)
	if _has_door():
		_join.say("Join a friend", "Your friend code is ready" if online.invite != "" else "Getting your code...",
			"Copied" if online.invited else "Copy", online.invite != "", "I have an invite after all", online.status)
	else:
		_join.ask("Join a friend", "Paste the invite here", "Not working? Make a friend code",
			online.status if online.status != "" else "Copy the message your friend sent you first.")
	var words := PackedStringArray()
	if together:
		for who: Person in online.link().others():
			words.append("%s: %s%s" % [who.title(), who.status().to_lower(), ", %d ms" % (roundi(who.ping / 5.0) * 5) if who.place > 0 else ""])
		if online.join != null:
			words.append("you: %d ms" % (roundi(online.link().ping() / 5.0) * 5))
	_pause.show_friend("    ".join(words))
	if online.join != null and together and online.setup() != null:
		_hear_lineup()
	if not visible:
		return
	if online.join != null and online.setup() != null:
		_style_row.help = GameSettings.slider_words(online.setup().rules)
	var in_lobby: bool = _page in [Page.SHARED, Page.RULES] or _page == Page.SLIDERS and _before_sliders == Page.SHARED or _page == Page.TEAMS and _shared
	if in_lobby and not together:
		_show(Page.HOST if hosting else Page.JOIN)
		_let_friend_pick(false)
	elif online.join != null and known and online.setup() != null and online.setup().teams_open and _page in [Page.JOIN, Page.RULES]:
		open_lobby()
	elif online.join != null and known and online.setup() != null and not online.setup().teams_open and (_page == Page.JOIN or in_lobby and _page != Page.RULES):
		_show(Page.RULES)
		_rules_list.open(0)
	elif _page == Page.RULES:
		_rules_list.refresh()
	elif _page == Page.TEAMS and _shared:
		_set_table()
		_teams.refresh()


# ---- pieces ----

func _next_players(way: int = 1) -> void:
	settings.players = posmod(settings.players + way, GameSettings.PLAYERS.size())
	_changed()


func _next_offside(_way: int = 1) -> void:
	settings.offside[_size()] = not settings.offside[_size()]
	_changed()


func _next_icing(_way: int = 1) -> void:
	settings.icing[_size()] = not settings.icing[_size()]
	_changed()


func _next_level(way: int = 1) -> void:
	settings.level = posmod(settings.level + way, GameSettings.LEVELS.size())
	_changed()


func _next_minutes(way: int = 1) -> void:
	var at: int = GameSettings.MINUTES.find(settings.minutes)
	settings.minutes = GameSettings.MINUTES[posmod(at + way, GameSettings.MINUTES.size())]
	_changed()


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


func _changed() -> void:
	settings.write()
	_refresh()
	settings_changed.emit()


func refresh() -> void:
	_refresh()


func _refresh() -> void:
	for list: MenuList in [_match_list, _season_rules, _pro_rules, _shared_list, _rules_list, _settings_list, _slider_list]:
		list.refresh()
	_cellies.refresh()
