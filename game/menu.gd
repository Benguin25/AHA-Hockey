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
## A game to referee, and back to the page about it.
signal ref_game_chosen
signal ref_opened
signal pro_opened
## A simmed final went your way: in a career, or in a season.
signal cup_won(career: bool)
signal tutorial_chosen
signal resumed
signal next_period
signal replay_opened
## Everybody in an online game who wants to play the same again.
signal rematch_wanted
signal quit_to_menu
signal clicked
## One of SoundBoard's sounds.
signal heard(sound: String, loudness: float)
signal settings_changed
signal host_opened
signal host_started
signal ready_pressed
signal lobby_opened
## A friend's code, to join him with or, in your lobby, to invite him with.
signal code_pasted(words: String)
signal online_closed
## He points at something else on the main screen, and friends who wait see that.
signal host_moved
## A game of the tournament or season with friends, by its number.
signal night_game_chosen(game: int)

## LOBBY is where everybody in an online game meets. SHARED is the match settings of a game with a friend, and RULES is where the
## friend watches the host set them. TEAMS is for both.
enum Page { MAIN, TEAMS, MATCH, SETTINGS, CONTROLS, PAUSE, RESULT, LOBBY, JOIN, SHARED, RULES, PERIOD, PLAYERS, CREATOR, SEASON, NEW_SEASON, SEASON_RULES, PRO, NEW_PRO, PRO_RULES, CREDITS, CELLIES, NEW_CUP, NIGHT, PICK, REF, NEW_REF }
## The shoulder buttons, or Q and E, turn something here. On every SettingsPage too.
const TURNED: Array[Page] = [Page.TEAMS, Page.NEW_PRO, Page.PRO, Page.SEASON, Page.PLAYERS, Page.NIGHT, Page.PICK]
## The triggers, or L, go to the other league here.
const LEAGUES: Array[Page] = [Page.TEAMS, Page.PLAYERS, Page.PICK]
## Playing alone, or which end of an online game this is.
enum Role { ALONE, HOST, FRIEND }

## What the host plays with his friends.
enum Shares { GAME, CUP, SEASON }

## Which kind of game a picture on the main screen is.
const KINDS: Dictionary[MenuBoxes.Box, GameSettings.Kind] = {MenuBoxes.Box.PLAY: GameSettings.Kind.MATCH, MenuBoxes.Box.DUEL: GameSettings.Kind.DUEL,
	MenuBoxes.Box.SHOOTOUT: GameSettings.Kind.SHOOTOUT, MenuBoxes.Box.POND: GameSettings.Kind.POND}
## How many teams a bracket can have.
const FIELDS: Array[int] = [4, 8, 16]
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
	## A trigger is in, so it has to come back before it counts again.
	var pulled: bool = false


var settings: GameSettings
## Versus or co-op, for the next online game you host.
var mode: Link.Mode = Link.Mode.VERSUS
## Who plays whom in what online. Your own side is always 0.
var lineup := GameSettings.new()
## Null until you start one or open the page.
var season: Season
## The same for a tournament, and whether that is what is open.
var cup: Season
var at_cup: bool = false
## The game being played counts for one of them.
var season_game: bool = false
## Null until you start one or open the page.
var career: ProCareer
var pro_game: bool = false
## Which game of the tournament or season with friends this is, or -1.
var night_game: int = -1
## You as a referee, the game you are asked to do, and whether that is what is being played.
var ref_career: RefCareer
var ref_job := RefCareer.Job.new()
var ref_game: bool = false
var _ref_page: RefPage
var _new_ref: SettingsPage
var _news: RefCareer.News = RefCareer.News.NOTHING
## What the host plays with his friends next.
var shares: Shares = Shares.GAME
## How far the host has taken everybody.
var step: LobbySetup.Step = LobbySetup.Step.LOBBY

const PAD_WAYS: Dictionary[int, Vector2i] = {JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN,
	JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT}
var _sim_tuning: SimTuning = load("res://tuning/sim.tres") as SimTuning
var _pages: Array[Control] = []
var _screens: Array[Control] = []
var _page: Page = Page.MAIN
## Who pressed something last: the number of a controller, or LocalInput.KEYS.
var hand: int = LocalInput.KEYS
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
var _period: PeriodPage
var _result: ResultPage
## A friend's own, while the host picks. The host himself is on the main screen.
var _wait: WaitPage
## The friends, over the main screen.
var _side: FriendsSide
## Somebody has the code, so the lobby stays open for him.
var _sent_code: bool = false
## Asks for your name, on top of any screen.
var _asker: NameBox
## Which chirp is being typed into it, or -1 for your name.
var _asks_chirp: int = -1
var _join: ConnectPage
## A friend who wants something, on top of everything.
var _ring: RingCard
## Your code was copied since this page came up.
var _copied: bool = false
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
var _new_cup: SettingsPage
var _night: NightPage
var _pick: PickPage
## The new tournament or season is with the friends in the lobby.
var _with_friends: bool = false
var _all_own: bool = true
## What the new season will be.
var _new_club: int = 0
var _new_length: int = 0
var _new_plan := Season.Plan.new()
var _cup_plan := Season.Plan.new()
var _cup_field: Night.Field = Night.Field.COUNTRIES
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
	_build_period()
	_build_result()
	_build_online()
	_asker = NameBox.new()
	add_child(_asker)
	_asker.build(GameSettings.NAME_LENGTH)
	# Over the big pictures, which stand out from their page.
	_asker.z_index = 10
	_asker.clicked.connect(func() -> void: clicked.emit())
	_asker.named.connect(func(words: String) -> void:
		if _asks_chirp >= 0:
			_take_chirp(words)
		else:
			_take_name(words))
	_asker.closed.connect(func() -> void:
		# Friends have to know who you are.
		if _side.visible and settings.player_name == GameSettings.NO_NAME:
			_close_lobby())
	_ring = RingCard.new()
	add_child(_ring)
	_ring.build()
	_ring.z_index = 11
	_ring.said.connect(_answer_ring)
	visibility_changed.connect(_on_shown)
	_refresh()


func open_main() -> void:
	_home = Page.MAIN
	_show(Page.MAIN)


func open_pause(role: Role = Role.ALONE, sim: MatchSim = null, replays: bool = false) -> void:
	_home = Page.PAUSE
	_pause.set_game(sim, role == Role.ALONE and not season_game and not pro_game and night_game < 0, replays)
	if _online != null:
		show_online(_online)
	_show(Page.PAUSE)


## Between two periods. The game waits until next_period.
func open_period(sim: MatchSim, stats: MatchStats, replays: bool) -> void:
	_home = Page.PERIOD
	_period.open(sim, stats, replays)
	_show(Page.PERIOD)


func is_period() -> bool:
	return _home == Page.PERIOD


## Back from the replay room, to whatever screen it was opened from.
func come_back() -> void:
	visible = true


func say_period(words: String, ready: bool) -> void:
	_period.say(words, ready)


## The final score, with everything that was counted.
func open_result(sim: MatchSim, stats: MatchStats, role: Role = Role.ALONE, line: String = "") -> void:
	_show(Page.RESULT)
	var title: String = ""
	if ref_game:
		title = "Grade %s" % sim.whistle.letter()
		line = "%d right, %d wrong, %d missed.%s" % [sim.whistle.right, sim.whistle.wrong, sim.whistle.missed, " " + ref_career.tell(_news) if ref_job.for_career else ""]
	if pro_game:
		line = "Your grade: %s%s" % [ProNight.letter(career.last["grade"], career.tuning), ", %d skill points" % career.last["points"] if int(career.last["points"]) > 0 else ""]
		if int(career.last["tasks"]) > 0:
			line += "\n%d of the coach's %d goals" % [career.last["done"], career.last["tasks"]]
	_result.open(sim, stats, "Carry on" if is_night() or ref_game else "Career" if pro_game else ("Tournament" if at_cup else "Season") if season_game else "Rematch", line, role != Role.ALONE and not is_night(), title)


## True if Escape did something here, such as leaving the controls page.
func go_back() -> bool:
	if _asker.cancel():
		return true
	if _screens[_page] is SettingsPage and (_screens[_page] as SettingsPage).cancel():
		return true
	if _side.visible:
		_close_friends()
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
		Page.PLAYERS:
			_show(Page.MAIN)
		Page.REF:
			_show(Page.MAIN)
		Page.NEW_REF:
			open_ref()
		Page.CREATOR:
			if not _creator.go_back():
				_open_players()
		Page.SEASON_RULES when is_night():
			open_night()
		Page.SEASON_RULES:
			reopen_season()
		Page.PRO_RULES:
			open_pro()
		Page.NEW_PRO:
			if career != null:
				open_pro()
			else:
				_show(Page.MAIN)
		Page.NIGHT, Page.PICK:
			if _online.host != null:
				_online.host.night = null
				open_lobby()
			else:
				_close_lobby()
		Page.NEW_SEASON, Page.NEW_CUP when _with_friends:
			_with_friends = false
			if is_night():
				open_night()
			else:
				open_lobby()
		Page.NEW_SEASON:
			if season != null:
				open_season()
			else:
				_show(Page.MAIN)
		Page.NEW_CUP:
			if cup != null:
				open_cup()
			else:
				_show(Page.MAIN)
		Page.SHARED:
			open_lobby()
		Page.LOBBY, Page.JOIN, Page.RULES:
			_close_lobby()
		_:
			return false
	return true


## Whether the name of the song may stay on this screen, and whether it has no room at all.
func keeps_song() -> bool:
	return _page == Page.MAIN and not _side.visible


## The presets are where the card would be on the game settings.
func hides_song() -> bool:
	return _side.visible or not (_page in [Page.MAIN, Page.PAUSE, Page.PERIOD, Page.CONTROLS, Page.CREDITS] or _screens[_page] == _settings_list)


## The game stops behind these screens. Behind the others something is showing.
func can_pause_play(demo: bool) -> bool:
	return not demo and _page != Page.RESULT


func can_resume() -> bool:
	return _page == Page.PAUSE


func _show(page: Page) -> void:
	if page != _page:
		_drop_pictures()
		_copied = false
	_page = page
	_side.visible = false
	visible = true
	_rest_the_game()
	for i: int in _pages.size():
		_pages[i].visible = i == page
	if page == Page.PAUSE:
		_pause.open()
	if _online != null:
		_online.looking = page in [Page.LOBBY, Page.JOIN]
		_show_ring()


## Nothing is drawn in the arena while a menu covers it.
func _rest_the_game() -> void:
	# On the way out of the game there is no window any more.
	if is_inside_tree():
		get_viewport().disable_3d = visible


## The pictures are big, so they only stay in memory while they are looked at.
func _on_shown() -> void:
	_rest_the_game()
	if _online != null:
		_show_ring()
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
		_season.open(now_in())
	elif _page in [Page.NIGHT, Page.PICK]:
		if is_night():
			open_night()
	elif _page == Page.PRO:
		_pro.open(career)
	elif _page == Page.REF:
		_ref_page.open(ref_career)
	elif _page == Page.NEW_PRO:
		_open_new_pro()
	elif _screens[_page] is SettingsPage:
		(_screens[_page] as SettingsPage).reopen()


func _drop_pictures() -> void:
	if _page in [Page.TEAMS, Page.PAUSE, Page.PERIOD, Page.RESULT, Page.PLAYERS, Page.CREATOR, Page.SEASON, Page.PRO, Page.NEW_PRO, Page.CELLIES, Page.NIGHT, Page.REF] or _screens[_page] is SettingsPage:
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
			_front().call(&"steer", held.way)


## True if it was for the menu.
func _take_pad(event: InputEvent) -> bool:
	_teams.hand = event.device
	hand = event.device
	if not _held.has(event.device):
		_held[event.device] = Held.new()
	var stick := event as InputEventJoypadMotion
	if stick != null:
		if stick.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and _page in LEAGUES:
			var pulled: bool = stick.axis_value >= Pad.TRIGGER_AT
			if pulled and not _held[event.device].pulled and not _asker.visible:
				_screens[_page].call(&"swap_league")
			_held[event.device].pulled = pulled
			return true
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
			_front().call(&"accept")
			return true
	if _ring.visible and button.button_index in [JOY_BUTTON_Y, JOY_BUTTON_X]:
		_answer_ring(button.button_index == JOY_BUTTON_Y)
		return true
	if _asker.visible:
		return false
	match button.button_index:
		JOY_BUTTON_Y:
			if _page in [Page.PLAYERS, Page.CREATOR, Page.TEAMS]:
				_screens[_page].call(&"press_triangle")
				return true
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if _side.visible:
				if button.button_index == JOY_BUTTON_LEFT_SHOULDER:
					_side.close_down()
			elif _page in TURNED or _screens[_page] is SettingsPage:
				_screens[_page].call(&"change", 1 if button.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
			return true
		JOY_BUTTON_X:
			if _side.visible:
				_side.press_remove()
			elif _page in [Page.TEAMS, Page.CREATOR]:
				_screens[_page].call(&"press_square")
			elif _screens[_page] is SettingsPage:
				(_screens[_page] as SettingsPage).reset()
			return true
	return false


## Whatever hears the keys: the box on top, or the screen.
func _front() -> Control:
	return _asker if _asker.visible else _side if _side.visible else _screens[_page]


func _pad_steer(held: Held, way: Vector2i) -> void:
	if way == held.way:
		return
	held.way = way
	held.wait = _pad_tuning.repeat_after
	if way != Vector2i.ZERO:
		_front().call(&"steer", way)


## The controller was picked up, or put down.
func name_keys() -> void:
	_teams.name_keys()
	_controls.refresh()
	_cellies.name_keys()
	_season.name_keys()
	_night.name_keys()
	_pick.name_keys()
	_pro.name_keys()
	_pro_creator.name_keys()
	_creator.name_keys()
	_roster.name_keys()
	_period.name_keys()
	_side.name_keys()
	_show_ring()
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
	if event is InputEventKey or event is InputEventMouseButton:
		hand = LocalInput.KEYS
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if _asker.visible and event is InputEventMouse:
		return
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and _page == Page.TEAMS and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_teams.roll(-1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()
		return
	if wheel != null and wheel.pressed and _side.visible and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_side.roll(-1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if _ring.visible and key.physical_keycode in [KEY_Y, KEY_X]:
		if not key.echo:
			_answer_ring(key.physical_keycode == KEY_Y)
		get_viewport().set_input_as_handled()
		return
	if _side.visible and not _asker.visible and key.physical_keycode in [KEY_C, KEY_V, KEY_Q, KEY_X]:
		if not key.echo:
			match key.physical_keycode:
				KEY_C:
					_side.copy()
				KEY_V:
					_side.paste_code()
				KEY_Q:
					_side.close_down()
				KEY_X:
					_side.press_remove()
		get_viewport().set_input_as_handled()
		return
	if _page == Page.TEAMS and key.physical_keycode in [KEY_TAB, KEY_R]:
		if not key.echo:
			_teams.call(&"press_square" if key.physical_keycode == KEY_TAB else &"press_triangle")
		get_viewport().set_input_as_handled()
		return
	if _page in LEAGUES and key.physical_keycode == KEY_L:
		if not key.echo:
			_screens[_page].call(&"swap_league")
		get_viewport().set_input_as_handled()
		return
	if _page in [Page.PLAYERS, Page.CREATOR] and (key.physical_keycode == KEY_N or key.physical_keycode == KEY_R and _page == Page.CREATOR):
		if not key.echo:
			_screens[_page].call(&"press_triangle" if key.physical_keycode == KEY_N else &"press_square")
		get_viewport().set_input_as_handled()
		return
	if _screens[_page] is SettingsPage and key.physical_keycode == KEY_R:
		if not key.echo:
			(_screens[_page] as SettingsPage).reset()
		get_viewport().set_input_as_handled()
		return
	if (_page in TURNED or _screens[_page] is SettingsPage) and key.physical_keycode in [KEY_Q, KEY_E]:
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
	var screen: Control = _front()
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
	_boxes.moved.connect(func() -> void: host_moved.emit())
	_side = FriendsSide.new()
	_side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pages[Page.MAIN].add_child(_side)
	_side.build()


func _open_box(which: MenuBoxes.Box) -> void:
	clicked.emit()
	match which:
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
		MenuBoxes.Box.SPOT:
			if _boxes.spot() == 0:
				_ask_name("Your name")
			else:
				open_friends()
		_:
			_play_mode(which)


## Alone, or with everybody who is along the top of the screen.
func _play_mode(which: MenuBoxes.Box) -> void:
	_with_friends = false
	if KINDS.has(which):
		_take_kind(settings, KINDS[which])
		_changed()
	if _online != null and _online.host != null:
		if _online.connected():
			shares = Shares.CUP if which == MenuBoxes.Box.CUP else Shares.SEASON if which == MenuBoxes.Box.SEASON else Shares.GAME
			if shares == Shares.GAME:
				open_shared()
			else:
				_host_night()
			return
		# Nobody came, and now he plays alone.
		online_closed.emit()
	match which:
		MenuBoxes.Box.CUP:
			open_cup()
		MenuBoxes.Box.SEASON:
			open_season()
		MenuBoxes.Box.PRO:
			open_pro()
		MenuBoxes.Box.REF:
			open_ref()
		_:
			_open_teams()
			_teams.gather()


## The size of the pond stays as it was.
static func _take_kind(into: GameSettings, kind: GameSettings.Kind) -> void:
	if kind != GameSettings.Kind.POND or into.kind != GameSettings.Kind.POND_ONE:
		into.kind = kind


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
	_teams.half_wanted.connect(_take_half)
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
func _game_sections(from: GameSettings, extra: Array[SettingsPage.Row], with_players: bool = true, with_kinds: bool = false) -> Array[SettingsPage.Section]:
	var usual := GameSettings.new()
	var on_off: Array = ["Off", "On"]
	var kept := func(change: Callable) -> Callable:
		return func(to: int) -> void:
			change.call(to)
			_changed()
	var parts: Dictionary[StringName, Array] = {&"game": extra.duplicate(), &"rules": [], &"hits": [], &"skating": [], &"puck": [], &"shooting": [], &"goalies": []}
	var level := SettingsPage.Row.choice("Level", "level", "How good the computer's players are.",
		func() -> int: return from.level, kept.call(func(to: int) -> void: from.level = to), usual.level, GameSettings.LEVEL_NAMES)
	var is_match := func() -> bool: return not with_kinds or from.kind == GameSettings.Kind.MATCH
	var on_pond := func() -> bool: return with_kinds and from.kind >= GameSettings.Kind.POND
	if with_kinds:
		parts[&"game"].append(SettingsPage.Row.choice("Mode", "players", "A real match, one against one, only the shootout, or outdoors on the pond.",
			func() -> int: return mini(from.kind, GameSettings.Kind.POND), kept.call(func(to: int) -> void: _take_kind(from, to as GameSettings.Kind)), GameSettings.Kind.MATCH, GameSettings.KIND_NAMES))
	parts[&"game"].append(level)
	var side := func() -> int: return _size() if from == settings else from.players
	if with_players:
		var players := SettingsPage.Row.choice("Players", "players", "Three skaters a side, or the full five.",
			func() -> int: return int(from.kind == GameSettings.Kind.POND_ONE) if on_pond.call() else side.call(), kept.call(func(to: int) -> void:
				if on_pond.call():
					from.kind = (GameSettings.Kind.POND + to) as GameSettings.Kind
				else:
					from.players = to), usual.players, GameSettings.PLAYERS)
		players.shown = func(at: int) -> String:
			var many: int = [3, 1][at] if on_pond.call() else GameSettings.PLAYERS[at]
			return "%d on %d" % [many, many]
		players.tells = func() -> String: return "Three a side, or only the two of you." if on_pond.call() else "Three skaters a side, or the full five."
		players.usable = func() -> bool: return on_pond.call() or is_match.call() and (_page != Page.MATCH or not settings.is_crowded())
		parts[&"game"].append(players)
	parts[&"game"].append(SettingsPage.Row.choice("Periods", "periods", "How long each of the three periods lasts.",
		func() -> int: return GameSettings.MINUTES.find(from.minutes), kept.call(func(to: int) -> void: from.minutes = GameSettings.MINUTES[to]),
		GameSettings.MINUTES.find(usual.minutes), GameSettings.MINUTES.map(func(long: int) -> String: return "%d min" % long)))
	parts[&"game"][-1].usable = is_match
	if with_kinds:
		var length := SettingsPage.Row.choice("Length", "periods", "", func() -> int: return GameSettings.LENGTHS[from.kind].find(from.lengths[from.kind]),
			kept.call(func(to: int) -> void: from.lengths[from.kind] = GameSettings.LENGTHS[from.kind][to]), 0, GameSettings.LENGTHS[GameSettings.Kind.DUEL])
		length.usual_now = func() -> int: return GameSettings.LENGTHS[from.kind].find(usual.lengths[from.kind])
		length.turn = func(way: int) -> void:
			from.turn_length(way)
			_changed()
		length.shown = func(_at: int) -> String: return GameSettings.length_words(from.kind, from.lengths[from.kind]) if from.kind != GameSettings.Kind.MATCH else "By periods"
		length.tells = func() -> String:
			return ["A match has periods instead.", "Turns with the puck for each side. Still level after that: sudden death.",
				"Shots for each side. Still level after that: sudden death.", "Goals to win. There is no clock.", "Goals to win. There is no clock."][from.kind]
		length.usable = func() -> bool: return from.kind != GameSettings.Kind.MATCH
		parts[&"game"].append(length)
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
	parts[&"goofy"] = [
		SettingsPage.Row.choice("Powerups", "hits", "Hits, goals, saves and dekes earn one. A button uses it.",
			func() -> int: return int(from.powerups), kept.call(func(to: int) -> void: from.set_powerups(to == 1)), int(usual.powerups), on_off),
		SettingsPage.Row.slider("Chaos", "crowd", "How much goofy stuff goes on between the whistles.",
			func() -> int: return from.chaos, kept.call(from.set_chaos), usual.chaos, 0, RuleSlider.MOST, GameSettings.STEP, GameSettings.refs_shown)]
	for row: SettingsPage.Row in parts[&"goofy"]:
		row.usable = is_match
	var all: Array[RuleSlider] = GameSettings.sliders().all
	for i: int in all.size():
		parts[all[i].section].append(SettingsPage.Row.slider(all[i].words, all[i].picture, all[i].help, func() -> int: return from.picks[i],
			kept.call(func(to: int) -> void: from.set_slider(i, to)), usual.picks[i], 0, RuleSlider.MOST, GameSettings.STEP, all[i].shown))
	for row: SettingsPage.Row in parts[&"rules"]:
		# Nobody calls anything in the other modes.
		row.usable = is_match
	var made: Array[SettingsPage.Section] = []
	var names: Dictionary[StringName, String] = {&"game": "Game", &"rules": "Rules & penalties", &"hits": "Hits & injuries", &"skating": "Skating",
		&"puck": "Puck & passing", &"shooting": "Shooting", &"goalies": "Goalies", &"goofy": "Goofy stuff"}
	for part: StringName in names:
		var rows: Array[SettingsPage.Row] = []
		rows.assign(parts[part])
		made.append(SettingsPage.Section.new(names[part], rows))
	return made


func _build_lists() -> void:
	var nothing: Array[SettingsPage.Row] = []
	_match_list = _list(Page.MATCH, "Game settings", _game_sections(settings, nothing, true, true), "Start", settings)
	_match_list.finished.connect(func() -> void: play_chosen.emit())
	# The same for a game with friends, who see it change.
	_shared_list = _list(Page.SHARED, "Game settings", _with_fair(settings), "Next", settings)
	_shared_list.finished.connect(open_sides)
	_rules_list = _list(Page.RULES, "The host is setting the rules", _with_fair(_his))
	_rules_list.watching = true
	_rules_list.name_keys()
	var here: Array[SettingsPage.Row] = [_people_here()]
	_season_rules = _list(Page.SEASON_RULES, "Game settings", _game_sections(settings, here), "", settings)
	# A career keeps the number of players it started with.
	_pro_rules = _list(Page.PRO_RULES, "Game settings", _game_sections(settings, nothing, false), "", settings)
	_build_settings()


## The same rules, and what only counts online.
func _with_fair(from: GameSettings) -> Array[SettingsPage.Section]:
	var nothing: Array[SettingsPage.Row] = []
	var made: Array[SettingsPage.Section] = _game_sections(from, nothing, true, true)
	made[0].rows.append(_fair_row(from))
	return made


func _fair_row(from: GameSettings) -> SettingsPage.Row:
	return SettingsPage.Row.choice("Fair online", "versus", "The host's buttons wait as long as his friend's do. Only when you play against each other.",
		func() -> int: return int(from.fair_online), func(to: int) -> void:
			from.fair_online = to == 1
			_changed(), 0, ["Off", "On"])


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
		volume.call("Crowd", "crowd", "How loud the fans are.", &"crowd"),
		volume.call("Announcer", "sound", "The voice of the arena.", &"announcer")]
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
			_cellies.open()),
		SettingsPage.Row.choice("Shootout shooters", "goalie", "Pick who goes each time, or always send the best one you have left.",
			func() -> int: return int(settings.auto_shooter), func(to: int) -> void:
				settings.auto_shooter = to == 1
				_changed(), 0, ["I pick", "Best one"])]
	var chirps: Array[SettingsPage.Row] = []
	for i: int in settings.chirps.size():
		var row: SettingsPage.Row = SettingsPage.Row.opens(["Left or 1", "Up or 2", "Down or 3", "Right or 4"][i], "style", "What you say when you press it on the D-pad or the keyboard.", _ask_chirp.bind(i))
		row.shown = func(_at: int) -> String: return settings.chirps[i]
		chirps.append(row)
	var together: Array[SettingsPage.Row] = [
		SettingsPage.Row.choice("Friends see you", "online", "Friends see when your game is open and can invite you. Your router keeps a door open for that. When off, only while you are inviting.",
			func() -> int: return int(settings.seen_online), func(to: int) -> void:
				settings.seen_online = to == 1
				_changed(), 1, ["Off", "On"]),
		_fair_row(settings)]
	var about: Array[SettingsPage.Row] = [
		SettingsPage.Row.opens("Credits", "versus", "Who made the songs and the sounds.", func() -> void: _show(Page.CREDITS))]
	_cellies = CellyPage.new()
	_fill(Page.CELLIES, _cellies)
	_cellies.build(settings, _men, _changed)
	_cellies.clicked.connect(func() -> void: clicked.emit())
	_cellies.finished.connect(func() -> void: go_back())
	_settings_list = _list(Page.SETTINGS, "Settings", [SettingsPage.Section.new("Sound", sound), SettingsPage.Section.new("Picture", picture),
		SettingsPage.Section.new("Controls", controls), SettingsPage.Section.new("Chirps", chirps), SettingsPage.Section.new("Online", together), SettingsPage.Section.new("About", about)])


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
	_season.moved_on.connect(keep_season)
	_season.back_pressed.connect(go_back)
	_season.cup_won.connect(func() -> void: cup_won.emit(false))
	_season.new_pressed.connect(_open_new_season)
	_season.rules_pressed.connect(func() -> void:
		_show(Page.SEASON_RULES)
		_season_rules.open())
	_build_new_season()
	_build_new_cup()
	_build_night()
	_build_ref()


## Everybody at this PC is on your team.
func _people_here() -> SettingsPage.Row:
	var row := SettingsPage.Row.choice("Players at this PC", "versus", "Everybody plays on your team. Whoever starts the game is first, and the others take the controllers that are left, or the keyboard.",
		func() -> int: return settings.together - 1, func(to: int) -> void: settings.together = to + 1, 0, ["Just me", "2 players", "3 players", "4 players"])
	row.usable = func() -> bool: return not _with_friends and not is_night()
	return row


## One row for how many teams are in the playoffs, and one for how long a series is.
func _playoff_rows(plan: Season.Plan, most: Callable) -> Array[SettingsPage.Row]:
	var usual := Season.Plan.new()
	var words: Array = FIELDS.map(func(many: int) -> String: return "%d teams" % many)
	var field := SettingsPage.Row.choice("Playoff teams", "crowd", "How many teams play for the cup.", func() -> int: return FIELDS.find(mini(plan.teams_in, most.call())),
		func(to: int) -> void: plan.teams_in = mini(FIELDS[to], most.call()), 0, words)
	field.usual_now = func() -> int: return FIELDS.find(mini(usual.teams_in, most.call()))
	field.turn = func(way: int) -> void:
		var sizes: Array = FIELDS.filter(func(many: int) -> bool: return many <= most.call())
		plan.teams_in = sizes[posmod(sizes.find(mini(plan.teams_in, most.call())) + way, sizes.size())]
	var series := SettingsPage.Row.choice("Playoff series", "periods", "How many games it takes to go through. Best of 7 means the first to win 4.",
		func() -> int: return plan.needed - 1, func(to: int) -> void: plan.needed = to + 1, usual.needed - 1, range(1, Season.MOST_NEEDED + 1).map(SeasonPage.series_words))
	return [field, series]


## The line with your team. from says which teams there are to go through.
func _own_team(from: Callable) -> SettingsPage.Row:
	var row := SettingsPage.Row.choice("Your team", _rink_of(_new_club), "", func() -> int: return _new_club, func(to: int) -> void:
		var all: Array[int] = from.call()
		_new_club = to if to in all else all[0], 0, [])
	row.most = League.size() - 1
	row.usual_now = func() -> int: return settings.team if settings.team in from.call() else from.call()[0]
	row.shown = func(at: int) -> String: return League.club(at).nickname
	row.turn = func(way: int) -> void:
		var all: Array[int] = from.call()
		_new_club = all[posmod(all.find(_new_club) + way, all.size())]
	row.tells = func() -> String:
		row.picture = _rink_of(_new_club)
		var words: String = "%s. Overall %d. Offense %d, defense %d, goalie %d." % ([League.club(_new_club).city] + (League.club(_new_club).shown_ratings() as Array))
		var going: Season = null if _with_friends else cup if at_cup else season
		if going != null and not going.is_over():
			words += " Starting ends the %s you are in." % ("tournament" if at_cup else "season")
		return words
	return row


func _build_new_season() -> void:
	var lengths: PackedInt32Array = (load("res://tuning/season.tres") as SeasonTuning).lengths
	_new_club = settings.team
	_new_length = lengths[0]
	var from := func() -> Array[int]: return League.teams_of(_new_plan.league)
	var league := SettingsPage.Row.choice("League", "season", "", func() -> int: return _new_plan.league, func(to: int) -> void:
		_new_plan.league = to as League.Group
		# With 8 countries it would be everybody.
		_new_plan.teams_in = 16 if _new_plan.league == League.Group.AHA else 4
		if _new_club not in from.call():
			_new_club = from.call()[0], 0, League.GROUPS)
	league.tells = func() -> String: return "The normal season with all 32 teams." if _new_plan.league == League.Group.AHA else "A season with just the 8 countries."
	var games := SettingsPage.Row.choice("Games", "periods", "How many games each team plays before the playoffs.",
		func() -> int: return lengths.find(_new_length), func(to: int) -> void: _new_length = lengths[to], 0, Array(lengths))
	var rows: Array[SettingsPage.Row] = [league, _own_team(from), games]
	rows.append_array(_playoff_rows(_new_plan, func() -> int: return from.call().size()))
	rows.append(_people_here())
	_new_season = _list(Page.NEW_SEASON, "New season", [SettingsPage.Section.new("Season", rows)], "Start")
	_new_season.finished.connect(func() -> void:
		if _with_friends:
			var night: Night = _new_night(false)
			night.season = Season.begin(_new_club, _new_length, int(Time.get_unix_time_from_system()), null, _new_plan)
			_begin_night(night)
			return
		season = Season.begin(_new_club, _new_length, int(Time.get_unix_time_from_system()), null, _new_plan)
		season.write()
		open_season())


## Who can be in the tournament.
func _cup_teams() -> Array[int]:
	return Night.teams_in(_cup_field)


func _build_new_cup() -> void:
	_cup_plan.teams_in = 8
	var field := SettingsPage.Row.choice("Who plays", "season", "", func() -> int: return _cup_field, func(to: int) -> void:
		_cup_field = to as Night.Field
		if _new_club not in _cup_teams():
			_new_club = _cup_teams()[0], Night.Field.COUNTRIES, ["Countries", "Clubs", "Mixed"])
	field.tells = func() -> String:
		return ["The countries only. All 8 fill a bracket of 8.", "Teams from the AHA. The others are drawn from a hat.", "Clubs and countries together, drawn from a hat."][_cup_field]
	var rows: Array[SettingsPage.Row] = [field, _own_team(_cup_teams)]
	rows.append_array(_playoff_rows(_cup_plan, func() -> int: return _cup_teams().size()))
	rows[2].words = "Teams"
	rows[2].help = "How many teams are in the bracket."
	rows[2].usual_now = func() -> int: return 1
	rows[3].words = "Each round"
	rows.append(_people_here())
	var teams := SettingsPage.Row.choice("Friends", "online", "", func() -> int: return int(_all_own), func(to: int) -> void: _all_own = to == 1, 1, ["All on my team", "Own teams"])
	teams.tells = func() -> String:
		return "Everybody picks a team, and you can meet in the bracket. Games against the computer are played at the same time, and whoever is done first waits." if _all_own else "Everybody plays on your team, against the computer."
	teams.usable = func() -> bool: return _with_friends
	rows.append(teams)
	_new_cup = _list(Page.NEW_CUP, "New tournament", [SettingsPage.Section.new("Tournament", rows)], "Start")
	_new_cup.finished.connect(func() -> void:
		var now: int = int(Time.get_unix_time_from_system())
		if _with_friends:
			var night: Night = _new_night(true)
			night.own = _all_own
			night.field = _cup_field
			night.many = mini(_cup_plan.teams_in, _cup_teams().size())
			night.needed = _cup_plan.needed
			if not _all_own:
				night.men[0].club = _new_club
				night.draw(now)
			_begin_night(night)
			return
		var sure: Array[int] = [_new_club]
		cup = Season.begin_cup(_new_club, Season.draw_field(sure, _cup_teams(), mini(_cup_plan.teams_in, _cup_teams().size()), now), _cup_plan.needed, now)
		cup.write(Season.CUP_FILE)
		open_cup())


static func _rink_of(club: int) -> String:
	return TeamSelect.rink_picture(club).get_file().get_basename()


## The season or the tournament, whichever was opened last.
func now_in() -> Season:
	return cup if at_cup else season


func keep_season() -> void:
	now_in().write(Season.CUP_FILE if at_cup else Season.FILE)


func reopen_season() -> void:
	if at_cup:
		open_cup()
	else:
		open_season()


## The season you are in, or the start of a new one.
func open_season() -> void:
	at_cup = false
	if season == null:
		season = Season.read()
	if season == null:
		_open_new_season()
		return
	_show(Page.SEASON)
	_season.open(season)


## The same for the tournament.
func open_cup() -> void:
	at_cup = true
	if cup == null:
		cup = Season.read(Season.CUP_FILE)
	if cup == null:
		_open_new_season()
		return
	_show(Page.SEASON)
	_season.open(cup)


func _open_new_season() -> void:
	var from: Array[int] = _cup_teams() if at_cup else League.teams_of(_new_plan.league)
	if _new_club not in from:
		_new_club = from[0]
	_show(Page.NEW_CUP if at_cup else Page.NEW_SEASON)
	(_new_cup if at_cup else _new_season).open()


# ---- a tournament or a season with friends ----

func _build_night() -> void:
	_night = NightPage.new()
	_fill(Page.NIGHT, _night)
	_night.build()
	_night.clicked.connect(func() -> void: clicked.emit())
	_night.heard.connect(func(sound: String, loudness: float) -> void: heard.emit(sound, loudness))
	_night.back_pressed.connect(_click_back)
	_night.game_wanted.connect(func(game: int) -> void: night_game_chosen.emit(game))
	_night.ready_wanted.connect(func() -> void: ready_pressed.emit())
	_night.moved_on.connect(func() -> void:
		_online.host.night.keep()
		_online.host.send_night())
	_night.new_pressed.connect(func() -> void:
		shares = Shares.CUP if _online.host.night.is_cup else Shares.SEASON
		_open_new_night())
	_night.rules_pressed.connect(func() -> void:
		_show(Page.SEASON_RULES)
		_season_rules.open())
	_pick = PickPage.new()
	_fill(Page.PICK, _pick)
	_pick.build()
	_pick.clicked.connect(func() -> void: clicked.emit())
	_pick.back_pressed.connect(_click_back)
	_pick.club_wanted.connect(func(club: int) -> void:
		if _online.join != null:
			_online.join.set_stage(Link.Stage.LOBBY)
		_online.link().choose_club(club))
	_pick.go_pressed.connect(func() -> void:
		if _online.host == null:
			ready_pressed.emit()
			return
		_online.host.night.draw(int(Time.get_unix_time_from_system()))
		_online.host.night.keep()
		_online.host.open_night(_online.host.night))


## Everybody is in a tournament or a season together.
func is_night() -> bool:
	return _online != null and _online.line() != null and _online.line().night != null and _online.line().setup != null and _online.line().setup.step == LobbySetup.Step.NIGHT


## The host picked a tournament or a season: the last one, if it is not over yet.
func _host_night() -> void:
	var old: Night = Night.read_file(Night.CUP_FILE if shares == Shares.CUP else Night.SEASON_FILE)
	if old == null or old.season.is_over():
		_open_new_night()
		return
	old.men[0].name = _online.host.myself.title()
	old.picks = settings.picks.duplicate()
	_begin_night(old)


func _open_new_night() -> void:
	at_cup = shares == Shares.CUP
	_with_friends = true
	_open_new_season()


func _new_night(is_cup: bool) -> Night:
	var night := Night.new()
	night.is_cup = is_cup
	night.picks = settings.picks.duplicate()
	var host := Night.Man.new()
	host.place = 0
	host.name = _online.host.myself.title()
	host.club = _new_club
	night.men.append(host)
	return night


func _begin_night(night: Night) -> void:
	_with_friends = false
	_take_kind(settings, GameSettings.Kind.MATCH)
	night.kept = true
	_online.host.open_night(night)
	night.keep()
	step = LobbySetup.Step.NIGHT
	settings_changed.emit()
	open_night()


## The bracket or the table, or before that everybody's teams.
func open_night() -> void:
	var link: Link = _online.link()
	if link == null or link.night == null:
		return
	_shared = true
	if link.night.season == null:
		_show(Page.PICK)
		_pick.open(link)
	else:
		_show(Page.NIGHT)
		_night.open_night(link)


## The rules of a game you play on your own in there: the host's.
func night_rules() -> GameSettings:
	return settings if _online.line() is HostLink else _his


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
	_pro.cup_won.connect(func() -> void: cup_won.emit(true))
	_pro.new_pressed.connect(_open_new_pro)
	_pro.rules_pressed.connect(func() -> void:
		_show(Page.PRO_RULES)
		_pro_rules.open())
	_pro_creator = ProCreator.new()
	_fill(Page.NEW_PRO, _pro_creator)
	_pro_creator.build(_men)
	_pro_creator.clicked.connect(func() -> void: clicked.emit())
	_pro_creator.back_pressed.connect(_click_back)
	_pro_creator.made.connect(func(player: CreatedPlayer, position: int, size: int, length: int, plan: ProCareer.Plan, level: int) -> void:
		career = ProCareer.begin(player, position, size, length, int(Time.get_unix_time_from_system()), plan)
		if settings.level != level:
			settings.level = level
			_changed()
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
	_pro_creator.open(settings.team, settings.star(), career != null, settings.level)


# ---- the referee ----

func _build_ref() -> void:
	_ref_page = RefPage.new()
	_fill(Page.REF, _ref_page)
	_ref_page.build()
	_ref_page.clicked.connect(func() -> void: clicked.emit())
	_ref_page.back_pressed.connect(go_back)
	_ref_page.play_pressed.connect(func() -> void:
		ref_job = ref_career.job()
		ref_game_chosen.emit())
	_ref_page.new_pressed.connect(_open_new_ref.bind(true))
	_ref_page.one_pressed.connect(_open_new_ref.bind(false))
	var one := func() -> bool: return not ref_job.for_career
	var how := SettingsPage.Row.choice("Your job", "referee", "", func() -> int: return ref_job.style, func(to: int) -> void: ref_job.style = to as Whistle.Style, 0, ["On the ice", "Judge plays"])
	how.tells = func() -> String:
		return "You are on the ice. See something, blow the whistle, say what it was." if ref_job.style == Whistle.Style.SKATE else "You watch the game. After a close play it stops, and you decide."
	var calls := SettingsPage.Row.choice("What you call", "penalties", "", func() -> int: return int(ref_job.lines), func(to: int) -> void: ref_job.lines = to == 1, 1, ["Penalties", "Lines too"])
	calls.tells = func() -> String:
		return "Penalties, offside and icing." if ref_job.lines else "Only penalties. The linesman has the rest."
	var rows: Array[SettingsPage.Row] = [how, calls]
	for i: int in 2:
		var club := SettingsPage.Row.choice(["Home team", "Away team"][i], _rink_of(0), "", func() -> int: return ref_job.clubs[i], func(to: int) -> void: ref_job.clubs[i] = to, i, [])
		club.most = League.size() - 1
		club.shown = func(at: int) -> String: return League.club(at).nickname
		club.turn = func(way: int) -> void:
			ref_job.clubs[i] = posmod(ref_job.clubs[i] + way, League.size())
			if ref_job.clubs.x == ref_job.clubs.y:
				ref_job.clubs[i] = posmod(ref_job.clubs[i] + way, League.size())
		club.tells = func() -> String:
			club.picture = _rink_of(ref_job.clubs[i])
			return "%s. Overall %d." % [League.club(ref_job.clubs[i]).city, League.club(ref_job.clubs[i]).shown_ratings()[0]]
		rows.append(club)
	rows.append(SettingsPage.Row.choice("Players", "roster", "Skaters on each side.", func() -> int: return GameSettings.PLAYERS.find(ref_job.skaters),
		func(to: int) -> void: ref_job.skaters = GameSettings.PLAYERS[to], GameSettings.PLAYERS.find(3), GameSettings.PLAYERS.map(func(many: int) -> String: return "%d on %d" % [many, many])))
	rows.append(SettingsPage.Row.choice("Periods", "periods", "How long each of the three periods is.", func() -> int: return ref_job.minutes - 1,
		func(to: int) -> void: ref_job.minutes = to + 1, 2, range(1, 11).map(func(long: int) -> String: return "%d min" % long)))
	for i: int in range(2, rows.size()):
		rows[i].usable = one
	_new_ref = _list(Page.NEW_REF, "Be a Ref", [SettingsPage.Section.new("Your game", rows)], "Start")
	_new_ref.finished.connect(func() -> void:
		if not ref_job.for_career:
			ref_game_chosen.emit()
			return
		ref_career = RefCareer.begin(ref_job.style, ref_job.lines, int(Time.get_unix_time_from_system()))
		ref_career.write()
		open_ref())


func open_ref() -> void:
	if ref_career == null:
		ref_career = RefCareer.read()
	_show(Page.REF)
	_ref_page.open(ref_career)


func _open_new_ref(for_career: bool) -> void:
	var before: RefCareer.Job = ref_job
	ref_job = RefCareer.Job.new()
	ref_job.style = before.style
	ref_job.lines = before.lines
	ref_job.level = settings.level
	ref_job.for_career = for_career
	if not for_career and not before.for_career:
		ref_job.clubs = before.clubs
		ref_job.skaters = before.skaters
		ref_job.minutes = before.minutes
	_show(Page.NEW_REF)
	_new_ref.open()


## The game is over. In a career it counts.
func ref_done(sim: MatchSim) -> void:
	_news = RefCareer.News.NOTHING
	if not ref_job.for_career:
		return
	var done := RefCareer.Done.new()
	done.clubs = ref_job.clubs
	done.score = Vector2i(sim.score[0], sim.score[1])
	done.percent = sim.whistle.percent()
	done.calls = Vector3i(sim.whistle.right, sim.whistle.wrong, sim.whistle.missed)
	_news = ref_career.finish(done)
	ref_career.write()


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


func _build_period() -> void:
	_period = PeriodPage.new()
	_fill(Page.PERIOD, _period)
	_period.build()
	_period.chosen.connect(_choose_in_break)


func _choose_in_break(which: PeriodPage.Item) -> void:
	clicked.emit()
	match which:
		PeriodPage.Item.GO:
			next_period.emit()
		PeriodPage.Item.REPLAY:
			replay_opened.emit()
		PeriodPage.Item.SETTINGS:
			_open_settings()
		PeriodPage.Item.CONTROLS:
			_open_controls()
		PeriodPage.Item.QUIT:
			quit_to_menu.emit()


func _choose_in_pause(which: PauseList.Item) -> void:
	clicked.emit()
	match which:
		PauseList.Item.RESUME:
			resumed.emit()
		PauseList.Item.NEW_GAME:
			play_chosen.emit()
		PauseList.Item.REPLAY:
			replay_opened.emit()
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
	_result.lobby_pressed.connect(func() -> void:
		clicked.emit()
		lobby_opened.emit())
	_result.again_pressed.connect(func() -> void:
		clicked.emit()
		if is_night():
			lobby_opened.emit()
		elif _online != null and _online.connected():
			rematch_wanted.emit()
		elif season_game:
			season_opened.emit()
		elif pro_game:
			pro_opened.emit()
		elif ref_game:
			ref_opened.emit()
		else:
			play_chosen.emit())


# ---- playing with friends ----

## The host has everybody along the top of his main screen, and the others wait on theirs. Then he
## sets the rules while they watch, and they all pick sides and teams.
func _build_online() -> void:
	_wait = WaitPage.new()
	_fill(Page.LOBBY, _wait)
	_wait.build()
	_wait.leave_pressed.connect(_click_back)
	_side.back_pressed.connect(_click_back)
	_side.copy_pressed.connect(_copy_code)
	_side.code_pressed.connect(func() -> void:
		clicked.emit()
		code_pasted.emit(DisplayServer.clipboard_get()))
	_side.friend_removed.connect(func(who: Friend) -> void:
		clicked.emit()
		_online.phone.remove(who))
	_side.friend_pressed.connect(func(who: Friend) -> void:
		clicked.emit()
		if who.can_be_joined() and not _online.connected() and not who.invited:
			join_friend(who)
		elif who.invited or _online.is_fetching(who):
			_online.take_back(who)
		else:
			_online.invite(who))
	_side.close_pressed.connect(func() -> void:
		clicked.emit()
		_close_lobby())
	_join = ConnectPage.new()
	_fill(Page.JOIN, _join)
	_join.build()
	_join.back_pressed.connect(_click_back)
	_join.copy_pressed.connect(_copy_code)
	_join.try_pressed.connect(func() -> void:
		clicked.emit()
		_online.try_now())


func _copy_code() -> void:
	clicked.emit()
	DisplayServer.clipboard_set(_online.phone.code)
	_copied = true
	_sent_code = true
	show_online(_online)


func paste(words: String) -> void:
	lineup = GameSettings.new()
	code_pasted.emit(words)
	if _online.way != Online.Way.NONE:
		open_join()


func join_friend(who: Friend) -> void:
	lineup = GameSettings.new()
	_online.join_friend(who)
	open_join()


## A new lobby, with you in it.
func host_now() -> void:
	open_host()
	host_opened.emit()
	if _online.host != null:
		open_lobby()


## Whom to invite and whose game to join. Everybody can be reached from here, so your own lobby is open.
func open_friends() -> void:
	if _online.host == null:
		open_host()
		host_opened.emit()
		if _online.host == null:
			# The page that says what went wrong.
			open_join()
			return
	_show(Page.MAIN)
	_go_to_step(LobbySetup.Step.LOBBY)
	_copied = false
	_side.open(_online, _copied)
	_online.looking = true
	_online.phone.look_again()
	if settings.player_name == GameSettings.NO_NAME:
		_ask_name("What do they call you?")


## Friends who are in, or on their way, stay: they are along the top of the main screen.
func _close_friends() -> void:
	if _online.connected() or _sent_code or not _online.expected().is_empty():
		open_lobby()
	else:
		_close_lobby()


## Out of the lobby, or everybody out of yours.
func _close_lobby() -> void:
	_side.visible = false
	_sent_code = false
	online_closed.emit()
	_shared = false
	_show(Page.MAIN)


func _answer_ring(yes: bool) -> void:
	clicked.emit()
	if not yes:
		_online.refuse_ring()
		return
	_asker.shut()
	var asks: bool = _online.ringing[-1].asks
	# Whatever is behind the menu makes room for it.
	quit_to_menu.emit()
	lineup = GameSettings.new()
	_online.accept_ring()
	if not asks:
		open_join()


## Never over a game that is being played.
func _show_ring() -> void:
	if _online == null:
		return
	var can: bool = _page not in [Page.PAUSE, Page.PERIOD] and not _online.ringing.is_empty() and not (_online.link() != null and _online.link().myself.in_match)
	if can and visible and not _ring.visible:
		heard.emit("bell", 0.6)
	_ring.refresh(_online.ringing[-1] if can and visible else null)


func _ask_chirp(which: int) -> void:
	_asks_chirp = which
	_asker.take_letters(Chirps.LETTERS, 40)
	_asker.ask("Your chirp", "One press says it over your head, and friends online read it too.", settings.chirps[which], Chirps.IDEAS, "OK")


func _take_chirp(words: String) -> void:
	var line: String = Chirps.clean(words)
	_asker.shut()
	settings.chirps[_asks_chirp] = line if line != "" else Chirps.YOURS[_asks_chirp]
	_changed()


func _ask_name(title: String) -> void:
	_asks_chirp = -1
	_asker.take_letters(GameSettings.NAME_LENGTH, 54)
	var known: bool = settings.player_name != GameSettings.NO_NAME
	_asker.ask(title, "Your friends see this over your head and in the game. Type it, or go through a few ideas.",
		settings.player_name if known else "", GameSettings.NICKNAMES, "OK", "", "Cancel" if known else "Back")


func _take_name(words: String) -> void:
	var name: String = GameSettings.clean_name(words)
	if name == GameSettings.NO_NAME:
		_asker.say("Type a name first. Your friends have to know who you are.")
		return
	_asker.shut()
	settings.player_name = name
	_changed()
	if _online != null and _online.link() != null:
		_online.link().rename(name)
	if _online != null:
		show_online(_online)


func open_host() -> void:
	lineup = GameSettings.new()
	lineup.team = settings.team
	lineup.foe = settings.foe
	lineup.wear = Vector2i(settings.wear[0], League.Wear.AWAY)
	lineup.put_on(0, lineup.wear[0])
	step = LobbySetup.Step.LOBBY


func open_join() -> void:
	lineup = GameSettings.new()
	_with_friends = false
	_show(Page.JOIN)


## The first step: the host picks what to play on the main screen, and his friends wait and watch.
func open_lobby() -> void:
	_with_friends = false
	_shared = _online.host == null
	if _online.host != null:
		_show(Page.MAIN)
		_show_people()
	else:
		_show(Page.LOBBY)
		_wait.refresh(_online, settings.star())
	_go_to_step(LobbySetup.Step.LOBBY)


## You and your friends along the top.
func _show_people() -> void:
	var here: Array[Person] = []
	var coming: Array[Friend] = []
	if _online != null and _online.link() != null:
		here = _online.link().people
		coming = _online.expected()
	_boxes.show_people(here, coming, plain(settings.player_name) if settings.player_name != GameSettings.NO_NAME else "You", settings.star())


## The host's second step: the rules.
func open_shared() -> void:
	_show(Page.SHARED)
	_shared_list.open()
	_go_to_step(LobbySetup.Step.RULES)


## What the host points at on his main screen.
func pointed_at() -> MenuBoxes.Box:
	return _boxes.pointed_at()


func _go_to_step(to: LobbySetup.Step) -> void:
	step = to
	if _online != null and _online.host != null:
		settings_changed.emit()


## The last step, for everybody: sides, teams and jerseys. All of them start in the middle.
func open_sides() -> void:
	_shared = true
	_go_to_step(LobbySetup.Step.SIDES)
	_set_table()
	_show(Page.TEAMS)
	_teams.open()


## One step back for the host, all the way out for the friend.
func _leave_lobby() -> void:
	if _online.host != null:
		open_shared()
	else:
		_close_lobby()


func _take_half(half: int) -> void:
	if _online.host != null:
		_online.host.choose_side(_online.host.myself, half)
	elif _online.join != null and _online.join.connected:
		_online.join.ask_side(half)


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
	var alone: bool = join.others().all(func(who: Person) -> bool: return not who.seated or who.team == 0 or who.place > join.myself.place)
	if turned and join.myself.seated and alone and not join.has_picked():
		join.pick(settings.team, League.Wear.AWAY)
	if not join.is_settled():
		return
	var teams := Vector2i(join.setup.team, join.setup.foe)
	var wear: Vector2i = join.setup.wear
	lineup.away = turned != join.setup.away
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
	link.show_hand(Person.Hand.KEYS if not Pad.on else Person.Hand.PLAYSTATION if Pad.make == Pad.Make.PLAYSTATION else Person.Hand.XBOX)
	var table := TeamSelect.Table.new()
	table.myself = link.myself
	table.half = link.half_of(link.myself)
	table.people = link.people
	var on_side: Array[int] = [0, 0]
	for who: Person in link.people:
		table.places.append([-1, 1, 0][link.half_of(who)])
		if who.seated:
			on_side[0 if who.team == ours else 1] += 1
	var seated: bool = link.myself.seated
	var versus: bool = on_side[1] > 0
	table.names[0] = "Your side" if seated else "Nobody yet" if on_side[0] == 0 else "One side"
	table.names[1] = "Other side" if versus else "Computer" if link.all_seated() else "Nobody yet"
	# The host picks for his side, and those who play against him for theirs.
	table.hands[0] = seated and (hosting or ours == 1)
	table.hands[1] = seated and hosting and not versus
	var ready: bool = _online.status_here() == "READY"
	table.rules = setup.words()
	table.hint = _online.status
	table.left_words = "Match settings" if hosting else "Leave"
	table.next_words = "Start" if hosting else "Cancel" if ready else "Ready"
	table.can_go = _online.can_start() if hosting else seated
	_teams.use(lineup, table, settings.star())


static func plain(words: String) -> String:
	var parts := PackedStringArray()
	for part: String in words.split(" "):
		parts.append(part.left(1) + part.substr(1).to_lower())
	return " ".join(parts)


## Where hosting or joining has got to.
func show_online(online: Online) -> void:
	_online = online
	var hosting: bool = online.host != null
	var together: bool = online.connected()
	var known: bool = together and online.link().others().any(func(who: Person) -> bool: return who.name != "")
	if hosting and online.setup() != null:
		mode = online.setup().mode
		lineup.take_side(online.setup().away)
	_show_people()
	if _side.visible:
		if hosting:
			_side.refresh(online, _copied)
		else:
			_side.visible = false
	_join.refresh(online, _copied)
	var words := PackedStringArray()
	if together:
		for who: Person in online.link().others():
			words.append("%s: %s%s" % [who.title(), who.status().to_lower(), ", %d ms" % (roundi(who.ping / 5.0) * 5) if who.place > 0 else ""])
		if online.join != null:
			words.append("you: %d ms" % (roundi(online.link().ping() / 5.0) * 5))
	_pause.show_friend("    ".join(words))
	if online.join != null and together and online.setup() != null:
		_hear_lineup()
	_show_ring()
	if not visible:
		return
	if _page == Page.RESULT:
		if not is_night():
			_result.show_friends(online if together else null)
	if online.join != null and online.setup() != null:
		_hear_rules(online.setup())
	if online.link() == null:
		# He lost the host, or never got to him.
		if online.is_apart():
			pass
		elif _page in [Page.LOBBY, Page.RULES, Page.NIGHT, Page.PICK] or _page == Page.TEAMS and _shared:
			_show(Page.JOIN)
	elif hosting:
		if not together and (_page == Page.SHARED or _page == Page.TEAMS and _shared):
			open_lobby()
	elif known and online.setup() != null:
		_follow_step(online.setup().step)
	if _page == Page.LOBBY and online.link() != null:
		_wait.refresh(online, settings.star())
	elif _page == Page.RULES:
		_rules_list.refresh()
	elif _page == Page.TEAMS and _shared:
		_set_table()
		_teams.refresh()
	elif _page in [Page.NIGHT, Page.PICK] and is_night() and online.link() != null:
		if (_page == Page.PICK) != (online.link().night.season == null):
			open_night()
		elif _page == Page.PICK:
			_pick.refresh()
		else:
			_night.hear()


## Friends are always where the host is.
func _follow_step(to: LobbySetup.Step) -> void:
	if to == LobbySetup.Step.NIGHT:
		if is_night() and (_page in [Page.JOIN, Page.LOBBY, Page.RULES] or _page == Page.TEAMS and _shared):
			_asker.shut()
			open_night()
		return
	var there: Page = [Page.LOBBY, Page.RULES, Page.TEAMS][to]
	if _page == there or _page not in [Page.JOIN, Page.LOBBY, Page.RULES, Page.NIGHT, Page.PICK] and not (_page == Page.TEAMS and _shared):
		return
	_asker.shut()
	match to:
		LobbySetup.Step.LOBBY:
			open_lobby()
		LobbySetup.Step.RULES:
			_show(Page.RULES)
			_rules_list.open()
		LobbySetup.Step.SIDES:
			open_sides()


## So the friends' screen shows what the host has.
func _hear_rules(setup: LobbySetup) -> void:
	mode = setup.mode
	_his.level = setup.level
	_his.minutes = setup.minutes
	_his.kind = setup.kind
	_his.lengths[setup.kind] = setup.length
	_his.take_rules(setup.rules)
	_his.fair_online = setup.fair


# ---- pieces ----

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
	_show_people()
