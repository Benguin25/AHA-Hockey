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
enum Page { MAIN, TEAMS, MATCH, SETTINGS, CONTROLS, PAUSE, RESULT, ONLINE, HOST, JOIN, SHARED, RULES, PLAYERS, CREATOR, SEASON, NEW_SEASON, SEASON_RULES, PRO, NEW_PRO, PRO_RULES, CREDITS, CELLIES }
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
var _sim_tuning: SimTuning = load("res://tuning/sim.tres") as SimTuning
var _pages: Array[Control] = []
var _screens: Array[Control] = []
var _page: Page = Page.MAIN
var _pad_tuning: PadTuning = load(LocalInput.PAD_FILE) as PadTuning
## What each controller is holding: two people can be at it at once.
var _held: Dictionary[int, Held] = {}
## Where Back goes from settings, and from controls.
var _home: Page = Page.MAIN
var _before_controls: Page = Page.SETTINGS
var _boxes: MenuBoxes
var _teams: TeamSelect
var _match_list: SettingsPage
var _shared_list: SettingsPage
var _rules_list: SettingsPage
var _settings_list: SettingsPage
## What the host has picked, for the screen where his friends watch him.
var _his := GameSettings.new()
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
var _pro_rules: SettingsPage
var _new_season: SettingsPage
var _season_rules: SettingsPage
var _season_team: SettingsPage.Row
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
	if _screens[_page] is SettingsPage and (_screens[_page] as SettingsPage).cancel():
		return true
	match _page:
		Page.CONTROLS:
			if _controls.cancel():
				pass
			elif _before_controls == Page.SETTINGS:
				_reopen_settings()
			else:
				_show(_before_controls)
		Page.SETTINGS:
			_show(_home)
		Page.CREDITS:
			_reopen_settings()
		Page.CELLIES:
			if not _cellies.cancel():
				_reopen_settings()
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
	return not (_page in [Page.MAIN, Page.PAUSE, Page.CONTROLS, Page.CREDITS] or _screens[_page] is SettingsPage)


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
	elif _screens[_page] is SettingsPage:
		(_screens[_page] as SettingsPage).reopen()


func _drop_pictures() -> void:
	if _page in [Page.TEAMS, Page.PAUSE, Page.RESULT, Page.PLAYERS, Page.CREATOR, Page.SEASON, Page.PRO, Page.NEW_PRO, Page.CELLIES] or _screens[_page] is SettingsPage:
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
			if _page == Page.TEAMS or _screens[_page] is SettingsPage:
				_screens[_page].call(&"change", 1 if button.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
			return true
		JOY_BUTTON_X:
			if _page == Page.TEAMS:
				_teams.press_square()
			elif _screens[_page] is SettingsPage:
				(_screens[_page] as SettingsPage).reset()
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
		if screen is SettingsPage:
			(screen as SettingsPage).name_keys()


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
	if _screens[_page] is SettingsPage and key.physical_keycode == KEY_R:
		if not key.echo:
			(_screens[_page] as SettingsPage).reset()
		get_viewport().set_input_as_handled()
		return
	if (_page == Page.TEAMS or _screens[_page] is SettingsPage) and key.physical_keycode in [KEY_Q, KEY_E]:
		_screens[_page].call(&"change", 1 if key.physical_keycode == KEY_E else -1)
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
			_match_list.open()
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


## Everything there is to set about a game, by section. from is whose settings, and extra goes
## on top of the first section. In a season or a career there is no choosing how many play.
func _game_sections(from: GameSettings, extra: Array[SettingsPage.Row], with_players: bool = true, level_counts: Callable = Callable()) -> Array[SettingsPage.Section]:
	var usual := GameSettings.new()
	var on_off: Array = ["Off", "On"]
	var kept := func(change: Callable) -> Callable:
		return func(to: int) -> void:
			change.call(to)
			_changed()
	var parts: Dictionary[StringName, Array] = {&"game": extra.duplicate(), &"rules": [], &"hits": [], &"skating": [], &"puck": [], &"shooting": [], &"goalies": []}
	var level := SettingsPage.Row.choice("Level", "level", "How good the computer's players are.",
		func() -> int: return from.level, kept.call(func(to: int) -> void: from.level = to), usual.level, GameSettings.LEVEL_NAMES)
	level.usable = level_counts
	parts[&"game"].append(level)
	var side := func() -> int: return _size() if from == settings else from.players
	if with_players:
		var players := SettingsPage.Row.choice("Players", "players", "Three skaters a side, or the full five.",
			side, kept.call(func(to: int) -> void: from.players = to), usual.players,
			GameSettings.PLAYERS.map(func(many: int) -> String: return "%d on %d" % [many, many]))
		players.usable = func() -> bool: return _page != Page.MATCH or not settings.is_crowded()
		parts[&"game"].append(players)
	parts[&"game"].append(SettingsPage.Row.choice("Periods", "periods", "How long each of the three periods lasts.",
		func() -> int: return GameSettings.MINUTES.find(from.minutes), kept.call(func(to: int) -> void: from.minutes = GameSettings.MINUTES[to]),
		GameSettings.MINUTES.find(usual.minutes), GameSettings.MINUTES.map(func(long: int) -> String: return "%d min" % long)))
	parts[&"rules"].append(SettingsPage.Row.slider("Penalties called", "penalties", "How much the referee calls. At 100 he sees everything.",
		func() -> int: return from.refs, kept.call(from.set_refs), usual.refs, 0, RuleSlider.MOST, GameSettings.STEP, GameSettings.refs_shown))
	var sits := SettingsPage.Row.slider("Penalty length", "penalties", "", func() -> int: return from.sitting_time,
		kept.call(func(to: int) -> void: from.sitting_time = to), usual.sitting_time, GameSettings.SHORTEST, GameSettings.LONGEST, GameSettings.STEP,
		func(at: int) -> String: return "%d:%02d" % [at / 60, at % 60])
	sits.tells = func() -> String:
		var major: int = roundi(from.sitting_time * _sim_tuning.major_factor)
		return "How long a man sits, on the game clock. A major is %d:%02d." % [major / 60, major % 60]
	parts[&"rules"].append(sits)
	parts[&"rules"].append(SettingsPage.Row.choice("Offside", "offside", "Whistle if you cross the blue line before the puck.",
		func() -> int: return int(from.offside[side.call()]), kept.call(func(to: int) -> void: from.offside[side.call()] = to == 1), 1, on_off))
	parts[&"rules"][-1].usual_now = func() -> int: return int(usual.offside[side.call()])
	parts[&"rules"].append(SettingsPage.Row.choice("Icing", "icing", "Whistle if you fire the puck the length of the ice.",
		func() -> int: return int(from.icing[side.call()]), kept.call(func(to: int) -> void: from.icing[side.call()] = to == 1), 1, on_off))
	parts[&"rules"][-1].usual_now = func() -> int: return int(usual.icing[side.call()])
	parts[&"rules"].append(SettingsPage.Row.choice("Puck over the glass", "glass", "A penalty for shooting it straight out of play from your own zone.",
		func() -> int: return int(from.glass_penalty), kept.call(func(to: int) -> void: from.set_glass_penalty(to == 1)), int(usual.glass_penalty), on_off))
	parts[&"rules"].append(SettingsPage.Row.choice("Late hits", "hits", "You can still hit people for a few seconds after the whistle. This is what the referee thinks of it.",
		func() -> int: return from.late_hits, kept.call(from.set_late_hits), usual.late_hits, GameSettings.LATE_NAMES))
	var all: Array[RuleSlider] = GameSettings.sliders().all
	for i: int in all.size():
		parts[all[i].section].append(SettingsPage.Row.slider(all[i].words, all[i].picture, all[i].help, func() -> int: return from.picks[i],
			kept.call(func(to: int) -> void: from.set_slider(i, to)), usual.picks[i], 0, RuleSlider.MOST, GameSettings.STEP, all[i].shown))
	var made: Array[SettingsPage.Section] = []
	var names: Dictionary[StringName, String] = {&"game": "Game", &"rules": "Rules & penalties", &"hits": "Hits & injuries", &"skating": "Skating",
		&"puck": "Puck & passing", &"shooting": "Shooting", &"goalies": "Goalies"}
	for part: StringName in names:
		var rows: Array[SettingsPage.Row] = []
		rows.assign(parts[part])
		made.append(SettingsPage.Section.new(names[part], rows))
	return made


func _build_lists() -> void:
	var nothing: Array[SettingsPage.Row] = []
	_match_list = _list(Page.MATCH, "Game settings", _game_sections(settings, nothing), "Start", settings)
	_match_list.finished.connect(func() -> void: play_chosen.emit())
	# The same for a game with friends, who see it change.
	var modes: Array = ["Versus", "Co-op"]
	var mode_row := SettingsPage.Row.choice("Mode", "versus", "Against each other, or all on one team. Everybody can switch sides later.",
		func() -> int: return mode, func(to: int) -> void:
			mode = to as Link.Mode
			_changed(), Link.Mode.VERSUS, modes)
	_shared_list = _list(Page.SHARED, "Game settings", _game_sections(settings, [mode_row], true, func() -> bool: return mode == Link.Mode.COOP), "Next", settings)
	_shared_list.finished.connect(open_lobby)
	var his_mode := SettingsPage.Row.choice("Mode", "versus", "Against each other, or all on one team.",
		func() -> int: return mode, func(_to: int) -> void: pass, Link.Mode.VERSUS, modes)
	_rules_list = _list(Page.RULES, "The host is setting the rules", _game_sections(_his, [his_mode], true, func() -> bool: return mode == Link.Mode.COOP))
	_rules_list.watching = true
	_rules_list.name_keys()
	_season_rules = _list(Page.SEASON_RULES, "Game settings", _game_sections(settings, nothing), "", settings)
	# A career keeps the number of players it started with.
	_pro_rules = _list(Page.PRO_RULES, "Game settings", _game_sections(settings, nothing, false), "", settings)
	_build_settings()


func _build_settings() -> void:
	var usual := GameSettings.new()
	var loud := func(level: int) -> String: return "Off" if level == 0 else str(level)
	var volume := func(words: String, picture: String, help: String, key: StringName) -> SettingsPage.Row:
		return SettingsPage.Row.slider(words, picture, help, func() -> int: return settings.get(key), func(to: int) -> void:
			settings.set(key, to)
			_changed(), usual.get(key), 0, 10, 1, loud)
	var sound: Array[SettingsPage.Row] = [
		volume.call("Sound", "sound", "How loud the whole game is.", &"volume"),
		volume.call("Music", "style", "Behind the menus, and in the arena when play stops.", &"music"),
		volume.call("Crowd", "crowd", "How loud the fans are.", &"crowd")]
	var picture: Array[SettingsPage.Row] = [
		SettingsPage.Row.choice("Graphics", "graphics", "Turn it down if the game runs slowly.", func() -> int: return settings.graphics, func(to: int) -> void:
			settings.graphics = to
			_changed(), usual.graphics, GameSettings.GRAPHICS),
		SettingsPage.Row.choice("Screen", "screen", "Fill the screen, or play in a window.", func() -> int: return int(settings.fullscreen), func(to: int) -> void:
			settings.fullscreen = to == 1
			_changed(), 1, ["Window", "Fullscreen"])]
	var controls: Array[SettingsPage.Row] = [
		SettingsPage.Row.opens("Controls", "controls", "Every key and what it does. All of them can be changed.", _open_controls),
		SettingsPage.Row.opens("Cellies", "crowd", "The four you can pick from after you score.", func() -> void:
			_show(Page.CELLIES)
			_cellies.open())]
	var about: Array[SettingsPage.Row] = [
		SettingsPage.Row.opens("Credits", "versus", "Who made the songs and the sounds.", func() -> void: _show(Page.CREDITS))]
	_cellies = CellyPage.new()
	_fill(Page.CELLIES, _cellies)
	_cellies.build(settings, _men, _changed)
	_cellies.clicked.connect(func() -> void: clicked.emit())
	_cellies.finished.connect(func() -> void: go_back())
	_settings_list = _list(Page.SETTINGS, "Settings", [SettingsPage.Section.new("Sound", sound), SettingsPage.Section.new("Picture", picture),
		SettingsPage.Section.new("Controls", controls), SettingsPage.Section.new("About", about)])


## A screen of settings. With presets it needs to know whose.
func _list(page: Page, title: String, sections: Array[SettingsPage.Section], next_words: String = "", presets: GameSettings = null) -> SettingsPage:
	var list := SettingsPage.new()
	_fill(page, list)
	list.build(title, sections, next_words)
	if presets != null:
		list.add_presets(presets, _changed)
		list.name_keys()
	list.back_pressed.connect(_click_back)
	list.clicked.connect(func() -> void: clicked.emit())
	return list


func _open_settings() -> void:
	_show(Page.SETTINGS)
	_settings_list.open()


func _reopen_settings() -> void:
	_show(Page.SETTINGS)
	_settings_list.reopen()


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
		_season_rules.open())
	var lengths: PackedInt32Array = (load("res://tuning/season.tres") as SeasonTuning).lengths
	_new_club = settings.team
	_new_length = lengths[0]
	_season_team = SettingsPage.Row.choice("Team", _rink_of(_new_club), "", func() -> int: return _new_club, func(to: int) -> void:
		_new_club = to
		_tell_about(_season_team), settings.team, range(League.size()).map(func(which: int) -> String: return League.club(which).nickname))
	var games := SettingsPage.Row.choice("Games", "crowd", "The top 16 teams then play for the cup, best of 3.",
		func() -> int: return lengths.find(_new_length), func(to: int) -> void: _new_length = lengths[to], 0, Array(lengths))
	_new_season = _list(Page.NEW_SEASON, "New season", [SettingsPage.Section.new("Season", [_season_team, games])], "Start")
	_new_season.finished.connect(func() -> void:
		season = Season.begin(_new_club, _new_length, int(Time.get_unix_time_from_system()))
		season.write()
		open_season())


static func _rink_of(club: int) -> String:
	return TeamSelect.rink_picture(club).get_file().get_basename()


func _tell_about(row: SettingsPage.Row) -> void:
	var kit: TeamData = League.club(_new_club)
	row.picture = _rink_of(_new_club)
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
	_new_season.open()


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
		_pro_rules.open())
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
	_shared_list.open()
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
		_hear_rules(online.setup())
	var in_lobby: bool = _page in [Page.SHARED, Page.RULES] or _page == Page.TEAMS and _shared
	if in_lobby and not together:
		_show(Page.HOST if hosting else Page.JOIN)
		_let_friend_pick(false)
	elif online.join != null and known and online.setup() != null and online.setup().teams_open and _page in [Page.JOIN, Page.RULES]:
		open_lobby()
	elif online.join != null and known and online.setup() != null and not online.setup().teams_open and (_page == Page.JOIN or in_lobby and _page != Page.RULES):
		_show(Page.RULES)
		_rules_list.open()
	elif _page == Page.RULES:
		_rules_list.refresh()
	elif _page == Page.TEAMS and _shared:
		_set_table()
		_teams.refresh()


## So the friends' screen shows what the host has.
func _hear_rules(setup: LobbySetup) -> void:
	mode = setup.mode
	_his.level = setup.level
	_his.minutes = setup.minutes
	_his.take_rules(setup.rules)


# ---- pieces ----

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
	for list: SettingsPage in [_match_list, _season_rules, _pro_rules, _shared_list, _rules_list, _settings_list]:
		list.refresh()
	_cellies.refresh()
