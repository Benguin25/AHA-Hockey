class_name Main
extends Node3D
## Runs the sim at 60 ticks a second and draws it, blending between ticks.

const SIM_FILE := "sim.tres"
const CAMERA_FILE := "camera.tres"
const NET_FILE := "net.tres"
## Yours, always. Online, a friend on the other team sees the rink turned round.
const HUMAN_TEAM: int = 0
## Everybody is put in his place at these, and does not skate there.
const LINED_UP: Array[StringName] = [SimEvent.FACEOFF_SET, SimEvent.SOLO_SET, SimEvent.TURN_SET]
## Which card he takes, when the keys for the cellies pick something else.
const FIRST_FOUR: Array[int] = [1, 2, 3, 4]

var sim: MatchSim
var panel: TuningPanel
var hud: Hud
var camera: CameraRig
var seat: HumanSeat:
	get:
		return _you.seat
	set(value):
		_you.seat = value
var stats: MatchStats
var menu: Menu
var settings := GameSettings.new()
var sounds: SoundBoard
var announcer: Announcer
var music: Jukebox
var song_card: SongCard
var effects: Effects
var arena: ArenaView
var rink_view: RinkView
var benches: BenchView
var roof: RoofView
var light: ArenaLight
var shots: CameraShots
var online: Online
## Null unless the tutorial is running.
var lessons: Tutorial
## Null unless you are playing Be a Pro. Then your seat is a ProSeat.
var night: ProNight
## Null once the first few seconds are over.
var opening: Opening
var pro_hud: ProHud

var _sim_tuning: SimTuning
## The same with the sliders on top. This is what the matches here are played with.
var _played := SimTuning.new()
var _picks: Array[int] = []
var _camera_tuning: CameraTuning
var _net_tuning: NetTuning
## Who plays whom in this match, and in whose building.
var _matchup := League.Matchup.new()
## The co-op or versus friend's seat, on the host only.
## Online, for the host: everybody's, in the order of the crew. Yours is the first.
var _seats: Array[HumanSeat] = []
var _you := LocalPlayer.new(0, null, null)
## The other people at this PC in this match, and everybody there could be. Those wait with their
## keys, and hear nothing.
var _others: Array[LocalPlayer] = []
var _spare: Array[LocalPlayer] = []
## Set until the screen has said who holds what.
var _tell_who: bool = false
## 1 while your team attacks up the screen. Two people against each other trade every period.
var _turned: float = 1.0
var _keys: LocalInput:
	get:
		return _you.keys
	set(value):
		_you.keys = value
## Holds everything that belongs to one match, so a new one can replace it.
var _players: Node3D
var _skater_views: Array[SkaterView] = []
var _goalie_views: Array[GoalieView] = []
var _puck_view: PuckView
var _draw_ring: FaceoffRing
var _stick_ring: FaceoffRing
var _preview: AimPreview:
	get:
		return _you.preview
	set(value):
		_you.preview = value
var _before_skaters: Array[SkaterState] = []
var _before_puck := PuckState.new()
var _scene := SkaterView.Scene.new()
var _world: Node3D
var _built_for: League.Matchup
var _built_rink: RinkSpec
var officials: Officials
var box_men: BoxMen
## The computer plays both sides behind the main menu.
var _demo: bool = false
## Who the goal and final shots follow, and seconds until the goal shot starts.
var _star: int = 0
var _until_goal_shot: float = 0.0
## Seconds the picture of the scorer has been on.
var _goal_time: float = 0.0
## Seconds until the final score covers the winners.
var _until_result: float = 0.0
## The replay room, and the frame of it that is on the stage.
var _room: ReplayRoom
var _skip_card: SkipCard
var _room_at: int = 0
var _was_winding: bool = false
## The three stars are on, or have been.
var _stars: StarsCard
var _stars_on: bool = false
## The hit of the period is on, before the page between two periods.
var _hit_on: bool = false
## Friend: just back in a game whose connection broke, and nothing has moved here yet.
var _just_back: bool = false
## What was counted before it broke, and in which match.
var _kept_stats: MatchStats
var _kept_match: int = -1
## The three stars or the champions on the ice, while the game itself is out of sight.
var _ice_show: IceShow
## Your team has just won it all, and nobody has seen the cup yet.
var _cup_due: bool = false
## The host of a game between two of his friends.
var _watching: bool = false
## The final was simmed: from the cup it goes back to that page of the menu.
var _cup_back: Callable
## The period is over, and then: everybody looks at the numbers.
var _rest_due: bool = false
var _resting: bool = false
var _rest_since: int = 0
## The host wants to play the same again as soon as the others do too.
var _rematch: bool = false
var _replay: Replay
## Panes that were out before the replay started, and seconds it has been on.
var _panes := PackedFloat32Array()
var _fight_spot := Vector3.ZERO
var _replay_time: float = 0.0
## The last punch of a fight runs this slow, for this many real seconds.
const KNOCKOUT_SPEED: float = 0.28
const KNOCKOUT_SLOW: float = 2.2
## Metres from where he stood to where his head lands.
const FELL: float = 1.3
## The sim is held for the replay when this little of the stop is left.
const REPLAY_AT: float = 0.05
## A click this soon after it starts was meant for something else.
const REPLAY_GUARD: float = 0.4
## After a goal both teams are still pressing buttons for a moment. That must not skip the celebration.
const GOAL_GUARD: float = 1.0
## How long the winners celebrate before the final score, and how soon a click ends that.
const RESULT_WAIT: float = 4.0
## How much is left of the stop after a period when the numbers come up.
const REST_AT: float = 0.04
## Seconds the crowd is on its feet for the three stars, and twice that for the cup.
const CHEERING: float = 20.0
## Ticks played again before a moment you jump to, so everybody lies or stands as he should. For
## somebody who lies there it is from before he fell, but never more than the longest. And how far one drawn picture may run on without that.
const RUN_UP: int = 45
const LONGEST_RUN_UP: int = 600
const FAR: int = 30
const RESULT_GUARD: float = 1.0
## How fast the linesman throws the puck down.
const DROP_SPEED: float = 2.6
var _crew: GlassCrew
var _stretcher: Stretcher
## The goofy things between whistles, what is due in this stop, and what the crowd is up to.
var _goofy: GoofyShow
var _to_goof: SimEvent
## Whoever cannot leave the ice by himself in this stop.
var _to_carry: SimEvent
var _slow_left: float = 0.0
## Where the puck was let go for a faceoff, and seconds since then.
var _drop_from := Vector3.ZERO
var _drop_time: float = 10.0
## Be a Pro: running ahead to your next shift.
var _skipping: bool = false
## How long each tick may spend on that, in milliseconds.
const SKIP_WORK: int = 13
## How fast snow and glass fly while a huge hit stands still. The ticks stop altogether.
const FROZEN: float = 0.03
## When that ends, in microseconds on the clock. 0 is not frozen.
var _thaw_at: int = 0
## The first frames after loading are slow. The opening waits for them instead of jumping.
const LONGEST_FRAME: float = 0.05


func _ready() -> void:
	Keys.use()
	settings.read()
	_matchup = settings.matchup()
	League.now = _matchup
	_sim_tuning = TuningStore.load_tuning(SIM_FILE) as SimTuning
	_camera_tuning = TuningStore.load_tuning(CAMERA_FILE) as CameraTuning
	_net_tuning = TuningStore.load_tuning(NET_FILE) as NetTuning
	online = Online.new(_net_tuning, FriendBook.open())
	light = ArenaLight.new()
	add_child(light)
	_preview = AimPreview.new()
	add_child(_preview)
	camera = CameraRig.new()
	add_child(camera)
	shots = CameraShots.new()
	add_child(shots)
	_keys = LocalInput.new()
	add_child(_keys)
	_keys.device_changed.connect(_on_device_changed)
	for i: int in range(1, LocalPlayer.MOST):
		var one := LocalPlayer.new(i, LocalInput.new(), AimPreview.new())
		one.keys.only = LocalInput.NOTHING
		one.keys.tells = false
		add_child(one.keys)
		add_child(one.preview)
		one.preview.visible = false
		_spare.append(one)
	Input.joy_connection_changed.connect(func(_device: int, _on: bool) -> void: _on_pads_changed())
	hud = Hud.new()
	add_child(hud)
	hud.build()
	pro_hud = ProHud.new()
	add_child(pro_hud)
	pro_hud.build()
	_room = ReplayRoom.new()
	add_child(_room)
	_room.build()
	_room.left.connect(_close_room)
	_stars = StarsCard.new()
	add_child(_stars)
	_stars.build()
	_skip_card = SkipCard.new()
	add_child(_skip_card)
	_skip_card.build()
	panel = TuningPanel.new()
	add_child(panel)
	var files: Dictionary[String, Resource] = {SIM_FILE: _sim_tuning, CAMERA_FILE: _camera_tuning, NET_FILE: _net_tuning}
	panel.build(files)
	panel.changed.connect(_use_sliders)
	announcer = Announcer.new()
	add_child(announcer)
	sounds = SoundBoard.new()
	add_child(sounds)
	music = Jukebox.new()
	add_child(music)
	song_card = SongCard.new()
	add_child(song_card)
	music.song_changed.connect(song_card.show_song)
	song_card.skipped.connect(func() -> void:
		if menu.visible:
			music.skip())
	menu = Menu.new()
	add_child(menu)
	menu.build(settings)
	# The last one hears it first. The menu keeps what it uses, and this has to know what he holds.
	move_child(_keys, -1)
	menu.play_chosen.connect(func() -> void: start(false, true, settings.sharing))
	menu.season_game_chosen.connect(start_season_game)
	menu.pro_game_chosen.connect(start_pro_game)
	menu.night_game_chosen.connect(start_night_game)
	menu.ref_game_chosen.connect(start_ref_game)
	menu.ref_opened.connect(func() -> void:
		_start_demo()
		menu.open_ref()
		_update_mouse())
	menu.cup_won.connect(_show_simmed_cup)
	menu.pro_opened.connect(func() -> void:
		_start_demo()
		menu.open_pro()
		_update_mouse())
	menu.season_opened.connect(func() -> void:
		_start_demo()
		menu.reopen_season()
		_update_mouse())
	menu.practice_chosen.connect(func() -> void: start(true))
	menu.tutorial_chosen.connect(start_tutorial)
	menu.resumed.connect(_resume)
	menu.next_period.connect(_ready_to_go)
	menu.replay_opened.connect(_open_room)
	menu.rematch_wanted.connect(_want_rematch)
	menu.heard.connect(func(sound: String, loudness: float) -> void: sounds.play(sound, loudness))
	menu.clicked.connect(func() -> void: sounds.play("click", 1.0))
	UiKit.on_move = func() -> void: sounds.play("move", 1.0)
	menu.quit_to_menu.connect(_open_main_menu)
	menu.settings_changed.connect(_use_settings)
	menu.host_moved.connect(_propose)
	online.changed.connect(func() -> void:
		menu.show_online(online)
		if _rematch and online.can_start():
			# Not from inside the message that said so.
			_start_as_host.call_deferred())
	menu.ready_pressed.connect(_toggle_ready)
	menu.lobby_opened.connect(_open_lobby)
	menu.host_opened.connect(func() -> void:
		online.open_host()
		if online.host != null:
			_propose()
			online.host.friend_left.connect(_on_friend_left)
			online.host.friend_back.connect(_on_friend_back)
			online.host.friend_paused.connect(_on_friend_paused)
			online.host.chirped.connect(_hear_chirp)
			online.host.friend_picked.connect(func(team: int, jersey: int) -> void:
				if _demo:
					menu.friend_picked(team, jersey)))
	online.join_made.connect(_listen_to_host)
	menu.code_pasted.connect(func(words: String) -> void:
		if online.host != null:
			online.fetch(words)
		else:
			online.open_join(words))
	online.lobby_wanted.connect(func() -> void:
		if not _demo:
			_open_main_menu()
		menu.host_now())
	menu.host_started.connect(_start_as_host)
	menu.online_closed.connect(func() -> void: online.close())
	menu.show_online(online)
	_use_settings()
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	_open_main_menu()
	# Tools and tests put this scene inside their own, and nobody watches a headless one.
	if get_tree().current_scene == self and DisplayServer.get_name() != "headless":
		play_opening()


func _listen_to_host(made: JoinLink) -> void:
	made.friend_left.connect(_on_friend_left)
	made.friend_back.connect(_on_friend_back)
	made.host_lost.connect(_on_host_lost)
	made.friend_paused.connect(_on_friend_paused)
	made.chirped.connect(_hear_chirp)
	made.replay_called.connect(_on_replay_called)
	made.rest_called.connect(_begin_rest)
	made.truth_moved.connect(_record_truth)
	made.match_offered.connect(_start_as_friend)


## Puts the sliders on top of the tuning. Works in the middle of a match too, for F1.
func _use_sliders(picks: Array[int] = _picks) -> void:
	_picks = picks
	GameSettings.sliders().apply(_sim_tuning, _picks, _played)
	_thaw_at = 0
	_slow_left = 0.0
	# Two games have to run at the same speed.
	if sim != null and sim.tuning == _played and not online.connected():
		_run_at(_played.game_speed)


## A faster game is the same game with quicker ticks, so nothing else about it changes.
func _run_at(speed: float) -> void:
	Engine.physics_ticks_per_second = clampi(roundi(MatchSim.TICKS_PER_SECOND * speed), MatchSim.TICKS_PER_SECOND / 2, MatchSim.TICKS_PER_SECOND * 2)


## Every key and button on the screen gets its other name.
func _on_device_changed() -> void:
	_name_keys()
	menu.name_keys()
	_update_mouse()


func _name_keys() -> void:
	if _room.visible:
		_room.name_keys()
	hud.show_keys()
	song_card.show_key()
	if lessons != null:
		lessons.name_keys()
		hud.show_lesson(lessons)


func _use_settings() -> void:
	online.player_name = settings.player_name
	online.star = settings.star()
	online.club = settings.team
	# Tools and tests put this scene inside their own, and those stay off the network.
	online.always_on = settings.seen_online and settings.player_name != GameSettings.NO_NAME and get_tree().current_scene == self and DisplayServer.get_name() != "headless"
	_propose()
	_name_keys()
	_keys.cellies = settings.cellies
	for one: LocalPlayer in _spare:
		one.keys.cellies = settings.cellies
	hud.cellies = settings.cellies
	SoundBoard.set_volume(SoundBoard.gain_of(settings.volume))
	sounds.crowd_level = settings.crowd / 10.0
	announcer.level = settings.announcer / 7.0
	music.level = settings.music / 10.0
	light.set_quality(settings.graphics)
	# On a Mac, changing the window draws a frame at once, so wait until everything is built.
	_use_window.call_deferred()


func _use_window() -> void:
	var full: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	# Tools run in a window whatever the settings say.
	if full != settings.fullscreen and "--windowed" not in OS.get_cmdline_args() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_MAXIMIZED)


func _open_main_menu() -> void:
	if online.is_apart():
		# He gives up this game of the tournament, and can start it again.
		online.line().go_away(false)
		_open_lobby()
		return
	online.close()
	_start_demo()
	menu.open_main()
	_update_mouse()


## A hit in slow motion and the name of the game, before the menu. Any key ends it.
func play_opening() -> void:
	menu.visible = false
	opening = Opening.new()
	add_child(opening)
	opening.build(self)
	opening.finished.connect(_end_opening)
	# He would stand right in the picture.
	officials.visible = false
	_put_on_stage(sim)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _end_opening() -> void:
	opening.clear_up()
	opening.queue_free()
	opening = null
	effects.set_speed(1.0)
	_open_main_menu()


## One drawn frame of it.
func _show_opening(delta: float) -> void:
	var nobody: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		nobody.append(SkaterInput.new())
	for i: int in opening.ticks(delta):
		_remember()
		sim.tick(nobody)
		opening.direct(sim)
		for s: SkaterState in sim.skaters:
			effects.spray_from(_before_skaters[s.id], s)
		for e: SimEvent in sim.events:
			SkaterView.act(e, sim, _skater_views)
			sounds.on_replay(e)
			if e.type == SimEvent.GLASS_BREAK:
				arena.break_glass(e.pos, e.power)
			if e.flattened():
				effects.burst(e.pos, 0.5)
	effects.set_speed(opening.speed)
	arena.follow_play(sim, delta * opening.speed)
	_draw_play(sim, opening.blend(), delta * opening.speed)
	if opening.show_state(delta):
		sounds.play("hit_big", 1.0, 0.0, Vector3.INF, 0.8)
		sounds.play("ooh", 0.6)


## Friends see every change the host makes to the next game.
func _propose() -> void:
	if online.host == null:
		return
	var next := LobbySetup.new()
	next.mode = menu.mode
	next.team = menu.lineup.team
	next.foe = menu.lineup.foe
	next.wear = menu.lineup.wear
	next.minutes = settings.minutes
	next.level = settings.level
	next.kind = settings.kind
	next.length = settings.lengths[settings.kind]
	next.rules = settings.rules()
	next.step = menu.step
	next.away = menu.lineup.away
	next.fair = settings.fair_online
	next.box = menu.pointed_at()
	online.host.propose(next)


func _toggle_ready() -> void:
	if online.join != null and online.join.connected:
		online.join.set_stage(Link.Stage.LOBBY if online.join.myself.stage == Link.Stage.READY else Link.Stage.READY)


## After a game. A host whose friends are all gone waits for them on the same invite.
func _open_lobby() -> void:
	online.step_back()
	if online.link() == null:
		_open_main_menu()
		return
	_start_demo()
	online.back_to_lobby()
	online.link().show_looks(settings.team)
	if menu.is_night():
		menu.open_night()
	else:
		menu.open_lobby()
	_update_mouse()


## A match behind the menu. It may start again while you wait for a friend.
func _start_demo() -> void:
	_matchup = settings.matchup()
	_use_sliders(settings.picks.duplicate())
	_open_match(_new_sim(settings.config(), [_level(1), _level(settings.level)], _played), false, false)
	_demo = true
	announcer.hush()
	_cut_to(CameraShots.Show.MENU)


## Hands the picture to another camera, or back to the play camera.
func _cut_to(show: CameraShots.Show) -> void:
	# Two games have to run at the same speed.
	Engine.time_scale = CameraShots.GOAL_SPEED if show == CameraShots.Show.GOAL and not online.connected() and sim.celly == Celly.Kind.NONE and not hud.asks_celly() else 1.0
	if show != CameraShots.Show.GOAL:
		hud.ask_celly(false)
	var playing: bool = show == CameraShots.Show.NONE
	if playing:
		shots.finish()
		camera.current = true
	else:
		var man: SkaterState = sim.skaters[_star]
		var near: bool = show == CameraShots.Show.GOAL or show == CameraShots.Show.FINAL
		var others: Array[Vector2] = []
		for s: SkaterState in sim.skaters:
			if s != man:
				others.append(s.pos)
		for g: GoalieState in sim.goalies:
			others.append(g.pos)
		shots.begin(show, Vector3(man.pos.x, 0, man.pos.y) if near else sim.puck.pos, man.facing_dir(), others)
	roof.show_board(not playing)
	hud.set_playing(playing, show == CameraShots.Show.BENCH)
	hud.visible = show != CameraShots.Show.MENU and show != CameraShots.Show.FINAL
	hud.show_title(show == CameraShots.Show.INTRO, _title())
	_preview.visible = playing and not _watching and not _refs()
	for one: LocalPlayer in _others:
		one.preview.visible = playing
	_puck_view.show_mark(playing)
	effects.show_trail(playing)


## What to go back to after any other camera: the play, or your seat on the bench.
func _play_view() -> CameraShots.Show:
	return CameraShots.Show.BENCH if night != null and not (seat as ProSeat).out else CameraShots.Show.NONE


## Any click or key ends a camera shot. After a goal it also jumps ahead to the faceoff.
func _skip_shot() -> void:
	if _replay.showing:
		if _replay_time < REPLAY_GUARD:
			return
		if online.connected():
			online.link().set_skip()
		else:
			_end_replay()
		return
	if shots.showing == CameraShots.Show.GOAL and _goal_time < GOAL_GUARD:
		return
	if shots.showing in [CameraShots.Show.GOAL, CameraShots.Show.REPAIR, CameraShots.Show.CARRY, CameraShots.Show.GOOFY] or _until_goal_shot > 0.0:
		_until_goal_shot = 0.0
		if online.connected():
			# Everybody sees the same pictures, so it takes everybody to go on.
			online.link().set_hurry()
			return
		var none: Array[SkaterInput] = []
		none.resize(sim.skaters.size())
		for i: int in 600:
			if sim.phase != MatchSim.Phase.DEAD or _is_replay_due() or _stretcher.busy and sim.dead_timer <= _glass_time() + _goofy_time() \
					or _goofy.busy and _goofy.has_picture and sim.dead_timer <= _glass_time():
				break
			_step(none)
	if shots.showing != CameraShots.Show.FINAL:
		_cut_to(_play_view())
	_forget_keys()


## Starts a new match with the menu's settings, or a practice. The level is the
## opponents'. Your own team always plays at Pro.
## With sharing several people play at this PC, against each other or together.
func start(practice: bool, intro: bool = false, sharing: GameSettings.Sharing = GameSettings.Sharing.OFF) -> void:
	online.close()
	_matchup = settings.matchup()
	_matchup.invite(HUMAN_TEAM, settings.star())
	if practice:
		_matchup.home = HUMAN_TEAM
	var levels: Array[AiLevel] = [_level(1), _level(1 if practice or sharing == GameSettings.Sharing.VERSUS else settings.level)]
	var config: MatchConfig = load("res://tuning/practice.tres") as MatchConfig if practice else settings.config_here()
	_use_sliders(settings.picks.duplicate())
	_open_match(_new_sim(config, levels, _played), practice, intro)
	if sharing != GameSettings.Sharing.OFF:
		var versus: bool = sharing == GameSettings.Sharing.VERSUS
		var picked: bool = settings.sitting.size() > 1 and settings.sitting.has(1) == versus
		var teams: Array[int] = [0, int(versus)]
		if picked:
			teams = settings.sitting.duplicate()
		_sit_down_together(teams)
	hud.tutorial = not practice and _others.is_empty() and not settings.taught and settings.kind == GameSettings.Kind.MATCH


## Several people at one PC: whose team each of them is on.
func _sit_down_together(teams: Array[int]) -> void:
	_seats = [seat]
	for i: int in range(1, mini(teams.size(), LocalPlayer.MOST)):
		var one: LocalPlayer = _spare[i - 1]
		one.use(sim, camera, _camera_tuning)
		one.seat = HumanSeat.new(teams[i], sim.centre_of(teams[i]).id)
		one.keys.cellies = settings.cellies
		_others.append(one)
		_seats.append(one.seat)
	for one: LocalPlayer in _everybody():
		one.colour = settings.colours[one.number] if settings.colours.size() == _seats.size() else one.number
	HumanSeat.share(_seats, sim)
	camera.people = _seats.size()
	camera.versus = _is_against()
	hud.share(_everybody())
	_tell_who = true
	_hand_out(true)
	_update_mouse()


func _everybody() -> Array[LocalPlayer]:
	var all: Array[LocalPlayer] = [_you]
	all.append_array(_others)
	return all


## The people at this PC are not all on one team.
func _is_against() -> bool:
	return _others.any(func(one: LocalPlayer) -> bool: return one.seat.team != seat.team)


func _all_hold() -> Array[int]:
	var all: Array[int] = []
	for one: LocalPlayer in _everybody():
		all.append(one.keys.only)
	return all


## Who plays with what, as they chose it when they picked sides. In the middle of a game
## nobody's is taken away.
func _hand_out(all: bool) -> void:
	var pads: Array[int] = Pad.plugged()
	var here: Array[LocalPlayer] = _everybody()
	for i: int in here.size():
		if all:
			here[i].keys.only = settings.holding[i] if i < settings.holding.size() else LocalInput.NOTHING
		if here[i].keys.only >= 0 and here[i].keys.only not in pads:
			here[i].keys.only = LocalInput.NOTHING
	for one: LocalPlayer in here:
		if one.keys.only == LocalInput.NOTHING:
			for device: int in pads:
				if device not in _all_hold():
					one.keys.only = device
					break
	# Somebody is always at the keyboard if there is no controller for him.
	if _keys.only == LocalInput.NOTHING and LocalInput.KEYS not in _all_hold():
		_keys.only = LocalInput.KEYS
	# The computer plays for whoever holds nothing.
	for one: LocalPlayer in here:
		one.seat.gone = one.keys.only == LocalInput.NOTHING


func _on_pads_changed() -> void:
	if _others.is_empty():
		return
	var before: Array[int] = _all_hold()
	_hand_out(false)
	var now: Array[int] = _all_hold()
	if before == now:
		return
	_tell_who = true
	_name_for_first()
	if now.count(LocalInput.NOTHING) > before.count(LocalInput.NOTHING) or LocalInput.KEYS in now and LocalInput.KEYS not in before:
		if not menu.visible and sim.phase != MatchSim.Phase.OVER:
			menu.open_pause(_role(), sim, not online.connected() and sim.config.periods > 0 and _replay.tape.size() > 60)
			_update_mouse()


## Nobody blows a whistle on the pond.
func _has_officials() -> bool:
	return sim.config.periods > 0 and sim.config.first_to == 0


## The keys on the screen are the first one's while the game is on.
func _name_for_first() -> void:
	_keys.tells = _others.is_empty() or menu.visible
	if _keys.tells:
		return
	Pad.on = _keys.on_pad()
	if _keys.only >= 0:
		Pad.make = Pad.make_of(_keys.only)
	_name_keys()


func _say_who() -> void:
	_tell_who = false
	var parts: Array[String] = []
	for one: LocalPlayer in _everybody():
		if _others.size() == 1:
			parts.append("%s: %s" % [one.title(), one.keys.holds()])
		else:
			parts.append("P%d: %s" % [one.number + 1, one.keys.holds().trim_suffix(" CONTROLLER").trim_suffix(" AND MOUSE")])
	hud.notice("     ".join(parts), 7.0, true)


## People against each other share one picture, so they trade ends of it every period.
func _turn_view() -> void:
	var now: float = -1.0 if _is_against() and sim.period % 2 == 0 else 1.0
	if now == _turned:
		return
	_turned = now
	camera.setup(_camera_tuning, _attack_dir(), sim.faceoff_spot)
	var up: Array[String] = []
	for one: LocalPlayer in _everybody():
		if one.way() == _attack_dir():
			up.append(str(one.number + 1))
	hud.notice("PLAYER %s GOES UP THE SCREEN NOW" % up[0] if up.size() == 1 else "PLAYERS %s GO UP THE SCREEN NOW" % " AND ".join(up), 5.0, true)


func _forget_keys() -> void:
	for one: LocalPlayer in _everybody():
		one.keys.forget()


## The next game of the season, by your own match settings.
func start_season_game() -> void:
	online.close()
	var now: Season = menu.now_in()
	var game: Season.Game = now.next_game()
	var at_home: bool = game.clubs.x == now.club
	var wear := Vector2i(League.Wear.HOME, League.Wear.AWAY) if at_home else Vector2i(League.Wear.AWAY, League.Wear.HOME)
	_matchup = League.Matchup.new(now.club, game.other(now.club), HUMAN_TEAM if at_home else 1 - HUMAN_TEAM, wear)
	_matchup.invite(HUMAN_TEAM, settings.star())
	_use_sliders(settings.picks.duplicate())
	# Four on one team need five a side.
	var config: MatchConfig = settings.config(GameSettings.PLAYERS[-1] if settings.together > GameSettings.PLAYERS[settings.players] else 0)
	_open_match(_new_sim(config, [_level(1), _level(settings.level)], _played), false, true)
	if settings.together > 1:
		_seat_everybody_here(settings.together)
	menu.season_game = true
	hud.tutorial = not settings.taught and _others.is_empty()


## This many people on your team. Whoever pressed the button is the first, and the others have
## the controllers that are left, or the keyboard.
func _seat_everybody_here(many: int) -> void:
	var devices: Array[int] = Pad.plugged()
	devices.append(LocalInput.KEYS)
	var first: int = menu.hand
	devices.erase(first)
	devices.push_front(first)
	settings.holding = devices.slice(0, many)
	settings.colours.clear()
	var teams: Array[int] = []
	teams.resize(many)
	teams.fill(HUMAN_TEAM)
	_sit_down_together(teams)


## A game of the tournament or season with friends. Against the computer everybody plays his own at
## his own PC, all at once. The others run on the host's.
func start_night_game(game: int) -> void:
	var night: Night = online.link().night
	if night.is_online(game):
		_host_night_game(game)
		return
	var by: GameSettings = menu.night_rules()
	var ours: int = night.club_of(online.link().myself.place)
	online.link().go_away(true)
	online.step_aside()
	_matchup = _night_teams(night.season.games[game], ours)
	_matchup.invite(HUMAN_TEAM, settings.star())
	_use_sliders(night.picks.duplicate())
	_open_match(_new_sim(by.config(), [_level(1), _level(by.level)], _played), false, true)
	menu.night_game = game


func _night_teams(game: Season.Game, ours: int) -> League.Matchup:
	var at_home: bool = game.clubs.x == ours
	return League.Matchup.new(ours, game.other(ours), HUMAN_TEAM if at_home else 1 - HUMAN_TEAM,
		Vector2i(League.Wear.HOME, League.Wear.AWAY) if at_home else Vector2i(League.Wear.AWAY, League.Wear.HOME))


## Only those who are in this one play. The host runs it even if he is not, and watches.
func _host_night_game(game: int) -> void:
	var night: Night = online.host.night
	var clubs: Vector2i = night.season.games[game].clubs
	var host: Person = online.host.myself
	var plays: bool = night.club_of(host.place) in [clubs.x, clubs.y]
	var ours: int = night.club_of(host.place) if plays else clubs.x
	var playing: Array[Person] = [host]
	for who: Person in online.host.people:
		who.team = 0
		who.seated = true
		var man: Night.Man = night.man_at(who.place)
		if man in night.players_of(game) and who != host:
			who.team = int(night.club_of(who.place) != ours)
			playing.append(who)
	_matchup = _night_teams(night.season.games[game], ours)
	_run_as_host(playing)
	menu.night_game = game
	if not plays:
		seat.gone = true
		_watching = true
		hud.notice("YOU ARE WATCHING THIS ONE", 5.0)


## It counts once it is over. If the host is gone, there is nobody to tell.
func _keep_night_game() -> void:
	var home: int = _matchup.home
	if online.line() != null:
		online.line().tell_score(menu.night_game, Vector2i(sim.score[home], sim.score[1 - home]), sim.is_overtime() or sim.shootout != null)


## A season game counts once it is over, not before.
func _keep_season_game() -> void:
	var home: int = _matchup.home
	var now: Season = menu.now_in()
	now.play(Vector2i(sim.score[home], sim.score[1 - home]), sim.is_overtime() or sim.shootout != null)
	now.sim_wait()
	menu.keep_season()
	_cup_due = now.champion() == now.club


## The next game of your career, or the tryout that decides the draft.
func start_pro_game() -> void:
	online.close()
	var career: ProCareer = menu.career
	_matchup = career.matchup()
	_use_sliders(settings.picks.duplicate())
	if not career.injuries:
		_played.injury_chance = 0.0
	var config: MatchConfig = ProLines.fit(settings.config(career.size))
	var made: MatchSim = _new_sim(config, [_level(1), _level(settings.level)], _played)
	var man: int = career.place_on(_matchup.squad(HUMAN_TEAM))
	made.set_lines(career.lines_for(_matchup))
	made.shifts.trusted[Vector2i(HUMAN_TEAM, man)] = career.pull()
	_open_match(made, false, true)
	night = ProNight.new(career.tuning, man, career.position, int(Time.get_unix_time_from_system()), HUMAN_TEAM)
	seat = ProSeat.new(HUMAN_TEAM, man, sim)
	benches.follow(sim)
	pro_hud.begin()
	camera.one_man = true
	_you.one_man = true
	menu.pro_game = true


## Two teams of computers, and you make the calls.
func start_ref_game() -> void:
	online.close()
	var job: RefCareer.Job = menu.ref_job
	_matchup = League.Matchup.new(job.clubs.x, job.clubs.y, HUMAN_TEAM)
	_use_sliders(settings.picks.duplicate())
	var rules: RefTuning = load("res://tuning/ref.tres") as RefTuning
	Whistle.loosen(_played, rules)
	var config: MatchConfig = settings.config(job.skaters)
	config.period_seconds = job.minutes * 60.0
	config.ref_strictness = 1.0
	config.late_hits = MatchConfig.LateHits.FREE
	# He has enough to look at.
	config.powerups = false
	if job.lines:
		config.offside = true
		config.icing = true
	var made: MatchSim = _new_sim(config, [_level(job.level), _level(job.level)], _played)
	made.whistle = Whistle.new(job.style, job.lines, rules)
	_open_match(made, false, true)
	seat.gone = true
	hud.refs = true
	hud.set_playing(false)
	menu.ref_game = true
	_keys.cellies = FIRST_FOUR
	hud.notice(Keys.fill("SEE A FOUL?  {pass_puck} BLOWS THE WHISTLE" if job.style == Whistle.Style.SKATE else "WATCH CLOSELY. YOU WILL BE ASKED"), 8.0, true)


func _refs() -> bool:
	return sim.whistle != null and not _demo


## Up is always up on the screen, wherever he looks.
func _read_calls() -> RefInput:
	var calls := RefInput.new()
	_keys.play = SkillStick.Play.LOOSE
	calls.skate = _keys.read(Vector3.ZERO, -1.0)
	calls.skate.move = calls.skate.move.rotated(camera.ahead() + PI * 0.5)
	calls.whistle = calls.skate.pass_puck
	calls.choice = calls.skate.celly
	return calls


## What it could have been, on four cards.
func _ask_call() -> void:
	var on: bool = sim.whistle.asking and not menu.visible and not _replay.showing
	if on == hud.asks_call:
		return
	if not on:
		hud.ask_celly(false)
		return
	var names: Array[String] = []
	var play: Whistle.Play = sim.whistle.about
	var title: String = "WHAT WAS IT?"
	for say: Whistle.Say in sim.whistle.choices():
		match say:
			Whistle.Say.TEAM_0, Whistle.Say.TEAM_1:
				names.append(League.team(int(say)).short_name + " penalty")
			Whistle.Say.OFFSIDE:
				names.append("Offside")
			Whistle.Say.ICING:
				names.append("Icing")
			Whistle.Say.YES:
				names.append(play.kind if play.kind in Whistle.LINES else "Penalty")
			Whistle.Say.NO:
				names.append("Play on")
	if play != null:
		title = "%s: %s OR NOT?" % [League.team(play.team).nickname.to_upper(), play.kind.to_upper()] if play.by < 0 else "%s ON %s. PENALTY OR NOT?" % [_shirt(play.by), _shirt(play.on)]
	hud.ask_call(title, names)


func _shirt(id: int) -> String:
	var kit: TeamData = League.team(sim.skaters[id].team)
	return "%s #%d" % [kit.short_name, kit.player_numbers[sim.roster_spot(id)]]


## Playable lessons, one move at a time.
func start_tutorial() -> void:
	online.close()
	_matchup = League.Matchup.new(settings.team, settings.foe)
	# The lessons are timed for the normal game.
	_use_sliders(GameSettings.preset(GameSettings.NORMAL).picks)
	_open_match(_new_sim(load("res://tuning/tutorial.tres") as MatchConfig, [_level(1), _level(0)], _played), true, false)
	lessons = Tutorial.new(load("res://data/tutorial.tres") as LessonPlan, sim, seat)
	lessons.changed.connect(func() -> void: hud.show_lesson(lessons))
	lessons.placed.connect(_on_lesson_placed)
	lessons.lesson_done.connect(func() -> void: sounds.play("claps", 0.5))
	lessons.finished.connect(_open_main_menu)
	lessons.begin()


## Everyone was moved, so nothing should be drawn sliding there.
func _on_lesson_placed() -> void:
	_remember()
	effects.clear_trail()
	for i: int in sim.goalies.size():
		_goalie_views[i].remember(sim.goalies[i])
		_goalie_views[i].feel(0.0)
		_goalie_views[i].recover()
	camera.setup(_camera_tuning, _attack_dir(), sim.puck.flat_pos())
	_forget_keys()


## The real game runs here, and the friend gets told about it.
func _start_as_host() -> void:
	if not online.can_start():
		return
	_rematch = false
	# Whoever is on the left is at home.
	_matchup = menu.lineup.matchup()
	_run_as_host(online.host.people.duplicate())
	# Whoever comes in from now on, and everybody afterwards, is in the lobby.
	menu.step = LobbySetup.Step.LOBBY
	_propose()


## Everybody in it, the host first, with the teams that are on the table.
func _run_as_host(playing: Array[Person]) -> void:
	var versus: bool = online.host.mode() == Link.Mode.VERSUS
	_matchup.invite(HUMAN_TEAM, settings.star())
	for guest: Guest in online.host.guests:
		if guest.person in playing:
			_matchup.invite(guest.person.team, guest.star)
	var levels: Array[AiLevel] = [_level(1), _level(1 if versus else settings.level)]
	var sides: Array[int] = [0, 0]
	for who: Person in playing:
		sides[who.team] += 1
	var most: int = maxi(sides[0], sides[1])
	var config: MatchConfig = settings.config_of(most)
	_use_sliders(settings.picks.duplicate())
	online.host.start_match(_matchup, settings.minutes, settings.level, settings.kind_for(most), settings.lengths[settings.kind], settings.rules(), config, _played, playing)
	_open_match(_new_sim(config, levels, _played), false, true)
	for who: Person in online.host.crew:
		_seats.append(seat if who == online.host.myself else HumanSeat.new(who.team, sim.centre_of(who.team).id))
	HumanSeat.share(_seats, sim)


## The host started a match. This side only shows it.
func _start_as_friend(offer: JoinLink.Offer) -> void:
	var versus: bool = offer.mode == Link.Mode.VERSUS
	_matchup = League.Matchup.new(offer.team, offer.foe, offer.home, offer.wear)
	_matchup.guests = offer.guests
	var theirs: MatchConfig = GameSettings.config_for(offer.minutes, offer.rules) if offer.kind == GameSettings.Kind.MATCH else GameSettings.kind_config(offer.kind as GameSettings.Kind, offer.length)
	online.join.side = Side.new(offer.turned, [theirs.skaters_team_0, theirs.skaters_team_1])
	var config: MatchConfig = online.join.side.config(theirs)
	var levels: Array[AiLevel] = [_level(1), _level(1 if versus else offer.level)]
	var rink: RinkSpec = online.join.side.rink(load(config.rink_file) as RinkSpec)
	var shown: MatchSim = _new_sim(config, levels, offer.tuning, rink)
	# Only the host's referee makes calls, so the guess never stops play by itself.
	var ahead: MatchConfig = config.duplicate() as MatchConfig
	ahead.ref_strictness = 0.0
	ahead.offside = false
	ahead.icing = false
	online.join.begin(shown, _new_sim(ahead, levels, offer.tuning, rink), _new_sim(config, levels, offer.tuning, rink))
	_open_match(shown, false, not offer.again)
	seat = online.join.seat_now()
	_just_back = offer.again
	if offer.again and _kept_match == online.join.match_number:
		stats = _kept_stats
	_kept_stats = null


func _level(which: int) -> AiLevel:
	return load("res://tuning/ai_%s.tres" % GameSettings.LEVELS[which]) as AiLevel


func _new_sim(config: MatchConfig, levels: Array[AiLevel], tuning: SimTuning, rink: RinkSpec = null) -> MatchSim:
	var made := MatchSim.new(rink if rink != null else load(config.rink_file) as RinkSpec, tuning, config, int(Time.get_unix_time_from_system()), levels,
		load(config.ai_file) as AiTuning)
	var both: Array[PackedInt32Array] = []
	for team: int in 2:
		both.append(_matchup.squad(team).lefties)
	made.set_lefties(both)
	made.set_skills([_matchup.squad(0).all_skills(), _matchup.squad(1).all_skills()], [_matchup.squad(0).goalie_skills, _matchup.squad(1).goalie_skills])
	return made


func _title() -> String:
	if not _others.is_empty():
		var with_you: int = _seats.filter(func(one: HumanSeat) -> bool: return one.team == seat.team).size()
		if not _is_against():
			return ["Two", "Three", "Four"][with_you - 2] + " players, one team"
		if _seats.size() == 2:
			return "Player 1 against Player 2"
		return "%d against %d" % [with_you, _seats.size() - with_you]
	if not online.connected():
		return GameSettings.LEVEL_NAMES[settings.level]
	return "Online versus" if online.link().mode() == Link.Mode.VERSUS else "Online co-op"


func _role() -> Menu.Role:
	if online.link() == null:
		return Menu.Role.ALONE
	return Menu.Role.HOST if online.host != null else Menu.Role.FRIEND


func _open_match(p_sim: MatchSim, practice: bool, intro: bool) -> void:
	_demo = false
	announcer.hush()
	menu.season_game = false
	menu.pro_game = false
	menu.night_game = -1
	menu.ref_game = false
	hud.refs = false
	_keys.cellies = settings.cellies
	_watching = false
	night = null
	camera.one_man = false
	_skipping = false
	pro_hud.visible = false
	lessons = null
	_until_goal_shot = 0.0
	_until_result = 0.0
	_rest_due = false
	_resting = false
	_rematch = false
	_stars_on = false
	_hit_on = false
	hud.chirp.hush()
	_stars.close()
	_drop_ice_show()
	_cup_due = false
	_cup_back = Callable()
	if _room.visible:
		_room.close()
	HumanSeat.part(_seats)
	_seats.clear()
	for one: LocalPlayer in _others:
		one.keys.only = LocalInput.NOTHING
		one.preview.visible = false
	_others.clear()
	_turned = 1.0
	_tell_who = false
	_keys.only = LocalInput.ANY
	_keys.tells = true
	camera.people = 1
	camera.versus = false
	hud.share([])
	if not _matchup.same(_built_for) or _built_rink != p_sim.rink:
		League.now = _matchup
		shots.setup(p_sim.rink)
		_build_world(p_sim.rink, p_sim.roster_of(HUMAN_TEAM))
	sim = p_sim
	_run_at(sim.tuning.game_speed)
	stats = MatchStats.new()
	rink_view.marks.clean()
	seat = HumanSeat.new(HUMAN_TEAM, sim.centre_of(HUMAN_TEAM).id)
	_you.one_man = false
	_you.use(sim, camera, _camera_tuning)
	_build_players()
	camera.setup(_camera_tuning, _attack_dir(), sim.skaters[seat.skater].pos)
	hud.new_match(practice)
	hud.tutorial = false
	hud.ping = -1.0
	hud.waiting_for = ""
	_star = 0
	_replay = Replay.new(sim)
	arena.mend_glass()
	_cut_to(CameraShots.Show.INTRO if intro else CameraShots.Show.NONE)
	if intro:
		music.open_match()
	else:
		music.silence()
	_resume()


## Nobody has to stop playing: the computer takes his skater for the rest of the game.
func _on_friend_left(who: Person, why: String) -> void:
	if _demo:
		return
	if online.host != null:
		var found: int = online.host.crew.find(who)
		if found < 0 or found >= _seats.size():
			return
	elif online.is_apart():
		hud.notice("%s %s." % [who.title().to_upper(), why.to_upper()], 4.0)
		return
	elif online.join != null and who not in online.join.crew:
		return
	if online.host != null:
		var at: int = online.host.crew.find(who)
		_seats[at].gone = true
		if not online.connected():
			hud.ping = -1.0
			hud.waiting_for = ""
	if sim.phase != MatchSim.Phase.OVER:
		hud.notice("%s %s. THE COMPUTER PLAYS ON." % [who.title().to_upper(), why.to_upper()], 4.0)


## The game ran on the host's PC, so without him it is over.
func _on_host_lost(why: String) -> void:
	# Closing from inside the link's own message would pull it away under itself.
	if online.is_apart():
		hud.notice("THE HOST IS GONE. THIS GAME DOES NOT COUNT ANY MORE.", 6.0)
		online.close.call_deferred(why)
	elif _demo:
		online.close.call_deferred(why)
	else:
		_leave_lost_game.call_deferred(why)


func _leave_lost_game(why: String) -> void:
	_kept_stats = stats
	_kept_match = online.join.match_number if online.join != null else -1
	_start_demo()
	menu.open_main()
	_update_mouse()
	menu.open_join()
	online.go_back(why)


## His connection had broken. He takes his skater back from the computer.
func _on_friend_back(who: Person) -> void:
	if _demo:
		return
	if online.host != null:
		_seats[online.host.crew.find(who)].come_back(sim)
		# Alone until now, the host may have stopped the game without telling anybody.
		online.host.wait_with(_resting, _replay.showing and not _hit_on and not _stars_on)
		if (menu.visible or _room.visible) and not _resting:
			online.host.set_paused(true)
		online.host.show_now(sim, _seated(), who)
	hud.notice("%s IS BACK." % who.title().to_upper(), 3.0)


func _on_friend_paused(on: bool) -> void:
	_forget_keys()
	if not on:
		_update_mouse()


func _resume() -> void:
	if _resting:
		return
	if online.connected():
		online.link().set_paused(false)
	menu.visible = false
	_forget_keys()
	_update_mouse()


func _build_players() -> void:
	if _players != null:
		_players.queue_free()
	_players = Node3D.new()
	add_child(_players)
	_skater_views.clear()
	_goalie_views.clear()
	_before_skaters.clear()
	for s: SkaterState in sim.skaters:
		var view: SkaterView = SkaterView.stand_in(_players)
		view.build(League.team(s.team), sim.roster_spot(s.id), League.team(s.team).face_of(sim.roster_spot(s.id), s.id), s.id)
		_skater_views.append(view)
		_before_skaters.append(SkaterState.new())
	officials = Officials.new()
	_players.add_child(officials)
	officials.build()
	officials.slapped.connect(func() -> void: sounds.play("boards", 0.55, 0.03))
	officials.rang.connect(func() -> void: sounds.play("bell", 1.0, 0.0))
	officials.visible = _has_officials()
	officials.place(sim)
	box_men = BoxMen.new()
	_players.add_child(box_men)
	_crew = GlassCrew.new()
	_players.add_child(_crew)
	_crew.build(sim.rink)
	_crew.pane_in.connect(func() -> void:
		arena.mend_glass()
		sounds.play("glass", 0.9)
		sounds.play("boards", 0.5))
	_stretcher = Stretcher.new()
	_players.add_child(_stretcher)
	_stretcher.build()
	_to_carry = null
	_stretcher.dropped.connect(func() -> void:
		sounds.play("hit_big", 0.7, 0.05, _stretcher.spot())
		sounds.react("ooh", 0.9)
		camera.shake(0.5))
	_stretcher.cheered.connect(func() -> void: sounds.play("claps", 0.7))
	_goofy = GoofyShow.new()
	_players.add_child(_goofy)
	_goofy.build(sim.rink, arena, League.team(League.now.home), League.team(1 - League.now.home))
	_to_goof = null
	_goofy.sounded.connect(func(sound: String, loudness: float, at: Vector3) -> void:
		if not _demo:
			sounds.play(sound, loudness, 0.03, at))
	_goofy.shook.connect(func(amount: float) -> void: camera.shake(amount))
	arena.let_loose(sim.config.chaos)
	for g: GoalieState in sim.goalies:
		var view := GoalieView.new()
		_players.add_child(view)
		view.build(g.team)
		view.rink = sim.rink
		view.tiny = _sim_tuning.power_tiny_size
		_goalie_views.append(view)
	_puck_view = PuckView.new()
	_players.add_child(_puck_view)
	_puck_view.build(_sim_tuning)
	_draw_ring = FaceoffRing.new()
	_players.add_child(_draw_ring)
	_draw_ring.build()
	_stick_ring = FaceoffRing.new()
	_players.add_child(_stick_ring)
	_stick_ring.build()
	for one: LocalPlayer in _spare:
		one.ring = FaceoffRing.new()
		_players.add_child(one.ring)
		one.ring.build()
	effects = Effects.new()
	_players.add_child(effects)
	effects.build(sim.skaters.size())
	effects.snow = rink_view.snow
	for i: int in sim.goalies.size():
		_goalie_views[i].remember(sim.goalies[i])
	_remember()


func _physics_process(_delta: float) -> void:
	online.playing = not _demo
	online.poll()
	if opening != null or _thaw_at > 0 or _ice_show != null and not online.connected():
		return
	if _resting and online.connected():
		_wait_for_rest()
	if online.connected() and not _demo:
		if _is_held_up():
			if not _replay.showing and not _room.visible:
				_stand_still()
			return
		if not _just_back and (_replay.showing or online.link().in_replay()):
			# The replay looks after who is drawn where. The match must not.
			if not _replay.showing:
				hud.waiting_for = "WAITING FOR " + online.link().names_of(&"seen", false)
				_stand_still()
			return
	elif (menu.visible and menu.can_pause_play(_demo)) or shots.showing == CameraShots.Show.INTRO or _replay.showing or _resting or _room.visible:
		return
	if _skipping:
		_skip_on()
		return
	if online.join == null and _is_replay_due():
		if online.host != null:
			online.host.call_replay()
		_start_replay()
		return
	if online.join == null and _rest_due and sim.phase == MatchSim.Phase.DEAD and sim.dead_timer <= REST_AT and not _demo:
		if online.host != null and online.connected():
			online.host.call_rest()
		_begin_rest()
		return
	_remember()
	_say_chirps()
	if online.join != null and not _demo:
		_follow_host()
		return
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	if _demo:
		_step(inputs)
		return
	var orders: Array[PressReader.Order] = []
	if online.host != null and online.connected():
		orders = online.host.take_orders()
	if sim.phase == MatchSim.Phase.OVER:
		# Glide to a stop behind the final score.
		for i: int in inputs.size():
			inputs[i] = SkaterInput.new()
		_step(inputs)
		return
	if _refs():
		if sim.puck.carrier >= 0:
			seat.skater = sim.puck.carrier
		_step(inputs, _read_calls())
		return
	var own: int = -1
	if online.host != null and online.connected() and online.host.is_fair() and not seat.gone:
		own = online.host.crew.find(online.host.myself)
		orders[own] = online.host.take_own(_read_input(), _keys.take_switch(), sim.phase == MatchSim.Phase.FACEOFF)
	elif _keys.take_switch() and not seat.gone:
		seat.switch_player(sim)
	if _tell_who:
		_say_who()
	for one: LocalPlayer in _others:
		if one.keys.take_switch():
			one.seat.switch_player(sim)
	for i: int in orders.size():
		if orders[i] != null and orders[i].switched:
			_seats[i].switch_player(sim)
	if night != null and not (seat as ProSeat).out:
		_step(inputs)
		return
	for one: LocalPlayer in _others:
		if one.seat.gone or one.seat.is_watching(sim):
			continue
		var other: SkaterInput = one.read(_attack_dir())
		other.call_puck = false
		one.seat.assist(other, sim)
		inputs[one.seat.skater] = other
	if _watching and sim.puck.carrier >= 0:
		# He sees whoever has the puck.
		seat.skater = sim.puck.carrier
	if not seat.gone and own < 0:
		inputs[seat.skater] = _read_input()
		seat.assist(inputs[seat.skater], sim)
	if night != null:
		inputs[seat.skater].want_puck = (seat as ProSeat).take_call()
	for i: int in orders.size():
		if orders[i] != null:
			var theirs: SkaterInput = orders[i].input()
			_seats[i].assist(theirs, sim)
			inputs[_seats[i].skater] = theirs
	if lessons != null:
		if inputs[seat.skater].call_puck:
			inputs[seat.skater].call_puck = false
			lessons.restart()
		lessons.fill(inputs)
	_step(inputs)
	if lessons != null:
		lessons.watch()


## The four celly buttons talk while there is no celly to pick.
func _say_chirps() -> void:
	if _demo or _refs():
		return
	for one: LocalPlayer in _everybody():
		var which: int = one.keys.take_chirp()
		if which < 0 or hud.asks_celly() or Celly.is_on(sim) or Time.get_ticks_msec() < one.quiet_until or one.me().place != SkaterState.Place.ICE:
			continue
		one.quiet_until = Time.get_ticks_msec() + roundi(_net_tuning.chirp_wait * 1000.0)
		hud.chirp.say(one.seat.skater, settings.chirps[which])
		if online.connected():
			online.link().chirp(settings.chirps[which])


## A friend said something: over the head of whoever he plays.
func _hear_chirp(who: Person, words: String) -> void:
	if _demo or sim == null or online.link() == null:
		return
	var everybody: Array[HumanSeat] = _seats if online.host != null else online.join.forecast.seats
	var at: int = online.link().crew.find(who)
	if at >= 0 and at < everybody.size():
		hud.chirp.say(everybody[at].skater, words)


## Everybody's game starts together, and one pause stops them all.
func _is_held_up() -> bool:
	var link: Link = online.link()
	hud.ping = link.ping()
	hud.line = link.level()
	if shots.showing != CameraShots.Show.INTRO:
		link.set_ready()
	hud.waiting_for = ""
	if _just_back:
		_just_back = link.resting() or link.in_replay()
		if link.resting():
			hud.waiting_for = "BETWEEN TWO PERIODS"
		elif link.in_replay():
			hud.waiting_for = "THE OTHERS WATCH A REPLAY"
		return false
	if link.resting():
		return true
	if link.playing() and not link.paused():
		if online.join != null and online.join.is_quiet():
			hud.waiting_for = "WAITING FOR THE CONNECTION"
		return false
	if link.paused() and link.names_of(&"paused", true) != "Your friends":
		hud.waiting_for = link.names_of(&"paused", true).to_upper() + " PAUSED"
	elif link.myself.ready and not link.playing():
		hud.waiting_for = "WAITING FOR " + link.names_of(&"ready", false).to_upper()
	return true


func _stand_still() -> void:
	_remember()
	for i: int in sim.goalies.size():
		_goalie_views[i].remember(sim.goalies[i])


func _read_input() -> SkaterInput:
	var input: SkaterInput = _you.read(_attack_dir())
	if settings.auto_shooter and ShooterPick.is_open(sim) and sim.shootout.next_team() == HUMAN_TEAM:
		input.celly = 1
	if night != null:
		input.change = input.call_puck
	if sim.config.periods > 0:
		input.call_puck = false
	return input


## The friend's side of a tick: the host runs the game, this shows it.
func _follow_host() -> void:
	var switched: bool = _keys.take_switch()
	var input: SkaterInput = _read_input()
	if sim.phase == MatchSim.Phase.OVER:
		input = SkaterInput.new()
	online.join.step(input, switched)
	_tell_everyone(online.join.shown)
	for s: SkaterState in sim.skaters:
		if s.pos.distance_to(_before_skaters[s.id].pos) > _net_tuning.longest_slide:
			_before_skaters[s.id].copy_from(s)


## One tick of the sim and everything that listens to it.
func _step(inputs: Array[SkaterInput], calls: RefInput = null) -> void:
	sim.tick(inputs, calls)
	if _seats.is_empty():
		seat.follow_play(sim)
	else:
		for one: HumanSeat in _seats:
			one.follow_play(sim)
		if online.host != null:
			online.host.after_tick(sim, _seated())
	if night != null:
		night.update(sim)
	_tell_everyone(sim.events)
	if shots.showing in [CameraShots.Show.NONE, CameraShots.Show.BENCH] and shots.showing != _play_view():
		_cut_to(_play_view())
		_forget_keys()


## Which skater everybody plays: -1 for who left.
func _seated() -> Array[int]:
	var skaters: Array[int] = []
	for one: HumanSeat in _seats:
		skaters.append(-1 if one.gone else one.skater)
	return skaters


## Runs the game on without showing it, a bit every tick, until you are back on the ice.
func _skip_on() -> void:
	var nobody: Array[SkaterInput] = []
	nobody.resize(sim.skaters.size())
	var stop: int = Time.get_ticks_msec() + SKIP_WORK
	while Time.get_ticks_msec() < stop:
		sim.tick(nobody)
		stats.update(sim)
		night.update(sim)
		seat.follow_play(sim)
		box_men.step(sim)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.GOAL and e.detail != "shootout":
				benches.cheer(e.team)
		if (seat as ProSeat).out and not (seat as ProSeat).can_skip_box(sim) or sim.phase == MatchSim.Phase.OVER:
			_end_skip()
			return
	_remember()


## Your pro sits in the box, and there is enough left of it to be worth skipping.
func _is_box_skip() -> bool:
	return night != null and shots.showing == CameraShots.Show.NONE and (seat as ProSeat).can_skip_box(sim)


func _end_skip() -> void:
	_skipping = false
	_until_goal_shot = 0.0
	arena.mend_glass()
	_crew.stop()
	_goofy.sweep()
	_to_goof = null
	benches.calm()
	_replay = Replay.new(sim)
	_put_on_stage(sim)
	_clear_views()
	officials.place(sim)
	camera.setup(_camera_tuning, _attack_dir(), sim.skaters[seat.skater].pos)
	_forget_keys()
	if sim.phase == MatchSim.Phase.OVER:
		_end_game()
	else:
		_cut_to(_play_view())


## The stop is nearly over, and something in the last stretch is worth seeing again.
func _is_replay_due() -> bool:
	# It comes before they take anybody off and put new glass in.
	var last: float = maxf(_carry_time() + _goofy_time() + _glass_time(), REPLAY_AT)
	return (not _demo and sim.config.periods > 0 and sim.phase == MatchSim.Phase.DEAD and sim.fight == null
		and sim.dead_timer <= last and _replay.ready())


## Seconds of this stop that belong to the men who put the glass in, as far as this screen knows.
func _glass_time() -> float:
	return 0.0 if arena.hole().is_empty() else sim.tuning.glass_fix_time


## And to those who take somebody off before that.
func _carry_time() -> float:
	return 0.0 if _to_carry == null else sim.tuning.carry_time


## And to something goofy between the two.
func _goofy_time() -> float:
	return 0.0 if _to_goof == null else Goofy.time_of(_to_goof.detail, sim.tuning)


## Whatever the sim says is goofy in this stop, once everybody has seen the replay.
func _goof_about() -> void:
	if _to_goof == null:
		return
	var long: float = _goofy_time()
	var left: float = sim.dead_timer - _glass_time()
	if sim.phase != MatchSim.Phase.DEAD or left <= 0.0:
		_end_goofing()
		return
	if not _goofy.busy:
		if sim.fight != null or left > long or _demo or _replay.ready() or hud.asks_celly():
			return
		var at := Vector2(_to_goof.pos.x, _to_goof.pos.z)
		var man: int = 0
		var looks: int = 0
		var bare: bool = false
		if _to_goof.skater >= 0:
			var s: SkaterState = sim.skaters[_to_goof.skater]
			at = s.pos
			man = s.man
			looks = _skater_views[s.id].face()
			bare = _skater_views[s.id].is_bare()
		_goofy.start(_to_goof, at, man, looks, bare, officials.referee_at(1.0))
		announcer.joke(_to_goof.detail, 1.0)
		if _goofy.has_picture:
			_until_goal_shot = 0.0
			if online.connected():
				online.link().forget_hurry()
			_cut_to(CameraShots.Show.GOOFY)
	if _goofy.has_picture:
		_offer_skip(_glass_time())
	_goofy.work(long - left, _sim_tuning, _scene)
	if shots.showing == CameraShots.Show.GOOFY:
		shots.watch_goofy(_goofy.eye, _goofy.look, _goofy.lens)
	for view: SkaterView in _skater_views:
		var spot := Vector2(view.global_position.x, view.global_position.z)
		if view == _skater_views[maxi(_goofy.stands_in_for, 0)] and _goofy.stands_in_for >= 0 or _goofy.has_picture and spot.distance_to(_goofy.clear_at) < _goofy.clear_room:
			view.visible = false
	if _goofy.hides_officials:
		officials.visible = false


func _end_goofing() -> void:
	_goofy.stop()
	_to_goof = null
	if online.connected():
		online.link().forget_hurry()
	if shots.showing == CameraShots.Show.GOOFY:
		_cut_to(_play_view())


## Two men take whoever cannot leave by himself off the ice.
func _help_off(delta: float) -> void:
	if _to_carry == null:
		return
	var left: float = sim.dead_timer - _glass_time() - _goofy_time()
	if _stretcher.busy and (sim.phase != MatchSim.Phase.DEAD or left <= 0.0):
		_end_carry()
		return
	if not _stretcher.busy:
		if sim.phase != MatchSim.Phase.DEAD or sim.fight != null or left > sim.tuning.carry_time or _demo or _replay.ready() \
				or hud.asks_celly():
			return
		if left <= 0.0:
			_to_carry = null
			return
		var man: SkaterState = sim.skaters[_to_carry.skater]
		var view: SkaterView = _skater_views[man.id]
		_stretcher.start(_to_carry, man.pos, man.man, view.face(), view.is_bare(), sim.rink)
		_until_goal_shot = 0.0
		if online.connected():
			online.link().forget_hurry()
		_cut_to(CameraShots.Show.CARRY)
		shots.begin_carry(_stretcher.from, _stretcher.way, _stretcher.falls_off())
	for s: SkaterState in sim.skaters:
		if s.id == _stretcher.patient or _stretcher.blocks(_skater_views[s.id].global_position):
			_skater_views[s.id].visible = false
	for view: GoalieView in _goalie_views:
		if _stretcher.blocks(view.global_position):
			view.visible = false
	officials.visible = false
	_offer_skip(_glass_time() + _goofy_time())
	_stretcher.work(sim.tuning.carry_time - left, _sim_tuning, _scene)


func _end_carry() -> void:
	_stretcher.stop()
	_to_carry = null
	if online.connected():
		online.link().forget_hurry()
	if shots.showing == CameraShots.Show.CARRY:
		_cut_to(_play_view())


## Online it takes everybody to skip a stop. Then the host jumps to where this many seconds
## of it are left.
func _offer_skip(rest: float) -> void:
	if online.host != null and online.link().hurried():
		sim.dead_timer = minf(sim.dead_timer, rest + MatchSim.DT)


## The button to skip with, while there is something to skip. Online it names who has not
## asked for it yet, where it takes everybody.
func _show_skip(delta: float) -> void:
	var flag: StringName = &""
	var ends: bool = _until_result > 0.0 or _hit_on and _replay.showing or _ice_show is CupShow
	if menu.visible or _room.visible or _demo or hud.asks_celly():
		_skip_card.hide_card()
		return
	if not ends:
		if _are_stars_out():
			flag = &"hurry"
		elif _replay.showing:
			flag = &"skip"
		elif shots.showing == CameraShots.Show.INTRO:
			flag = &"ready"
		elif shots.showing in [CameraShots.Show.REPAIR, CameraShots.Show.CARRY, CameraShots.Show.GOOFY]:
			flag = &"hurry"
		elif shots.showing == CameraShots.Show.GOAL and _goal_time >= GOAL_GUARD:
			flag = &"hurry"
		else:
			_skip_card.hide_card()
			return
	var names: PackedStringArray = []
	var done: Array[bool] = []
	var mine: bool = false
	if flag != &"" and online.connected():
		mine = online.link().myself.get(flag)
		for who: Person in online.link().others():
			if not who.in_match:
				continue
			names.append(who.title())
			done.append(bool(who.get(flag)))
	_skip_card.offer(_stars_on or shots.showing == CameraShots.Show.INTRO, names, done, mine, delta)


## Two men mend the glass in the last part of a stop.
func _mend(delta: float) -> void:
	if _crew.busy and sim.phase != MatchSim.Phase.DEAD:
		_crew.stop()
		if shots.showing == CameraShots.Show.REPAIR:
			_cut_to(_play_view())
	elif not _crew.busy and sim.phase == MatchSim.Phase.DEAD and sim.fight == null and sim.config.periods > 0 and sim.dead_timer <= sim.tuning.glass_fix_time:
		var hole: Array[Vector3] = arena.hole()
		if hole.is_empty() or (not _demo and _replay.ready()):
			return
		_crew.start(hole[0], hole[1])
		if not _demo:
			_until_goal_shot = 0.0
			if online.connected():
				online.link().forget_hurry()
			_cut_to(CameraShots.Show.REPAIR)
			shots.begin_repair(hole[0], hole[1])
	# Nobody but the crew is on the ice.
	for view: GoalieView in _goalie_views:
		view.visible = not _crew.busy
	officials.visible = not _crew.busy and _has_officials()
	if _crew.busy:
		_offer_skip(0.0)
		_crew.work(clampf(1.0 - sim.dead_timer / sim.tuning.glass_fix_time, 0.0, 1.0), _sim_tuning, delta, _scene)


## The friend's replays show the host's match, not the guess he plays with.
func _record_truth() -> void:
	if not _demo and sim.config.periods > 0:
		_replay.record(online.join.truth, online.join.truth.events)


## The host's game stopped for a replay. This side shows its own copy of it.
func _on_replay_called() -> void:
	if _replay.ready():
		_start_replay()
	else:
		online.link().set_seen()


## Of what just happened, or of something from earlier in the game.
func _start_replay(old: Replay.Moment = null) -> void:
	_until_goal_shot = 0.0
	if online.connected():
		online.link().forget_hurry()
	_replay_time = 0.0
	_panes = arena.broken_glass()
	arena.mend_glass()
	if old != null:
		_replay.begin_old(old)
	else:
		_replay.begin()
	effects.snow = null
	for view: SkaterView in _skater_views:
		view.set_helmet_aside()
	_clear_views()
	_put_on_stage(_replay.stage)
	officials.place(_replay.stage)
	var start: int = _replay.start_on_tape()
	if start > 0 and _replay.tape[start].anybody_down():
		# He fell before the clip begins, so he has to be lying there already.
		_seek(start, _replay.tape)
	_cut_to(CameraShots.Show.REPLAY)
	shots.begin_replay(_replay.best, _replay.first_look(), _replay.in_the_way())
	hud.chirp.hush()
	if _hit_on:
		hud.name_clip("HIT OF THE GAME" if _replay.is_hardest() and sim.period > 1 else "HIT OF THE PERIOD", old.by, _replay.stage)
	elif old == null:
		hud.name_foul(_replay.best.foul, _replay.best.by, sim)
	if not _stars_on:
		hud.show_replay(true)
	sounds.play("sweep", 0.6)


func _end_replay() -> void:
	_replay.finish()
	_clear_views()
	if not _stars_on and _replay.tape[-1].anybody_down():
		# Whoever was hurt still lies there.
		_seek(_replay.tape.size() - 1, _replay.tape)
	arena.leave_broken(_panes)
	_put_on_stage(sim)
	for view: SkaterView in _skater_views:
		view.bring_helmet_back()
	officials.place(sim)
	effects.set_speed(1.0)
	effects.snow = rink_view.snow
	hud.show_replay(false)
	_cut_to(_play_view())
	_forget_keys()
	sounds.play("sweep", 0.4)
	if _stars_on or _hit_on:
		return
	if online.connected():
		online.link().set_seen()


# ---- between two periods ----

func _begin_rest() -> void:
	if _demo or _resting:
		return
	_rest_due = false
	_resting = true
	_rest_since = Time.get_ticks_msec()
	if _replay.showing:
		_end_replay()
	if online.connected():
		online.link().set_paused(false)
	var hit: Replay.Moment = _replay.hit_of_period()
	if hit == null:
		_open_period()
		return
	_hit_on = true
	_start_replay(hit)


func _open_period() -> void:
	if _hit_on:
		_end_replay()
		_hit_on = false
	menu.open_period(sim, stats, not _replay.tape.is_empty())
	_update_mouse()


## He pressed the button. Alone that is all it takes.
func _ready_to_go() -> void:
	if online.connected():
		online.link().set_rested()
		_wait_for_rest()
	else:
		_end_rest()


func _wait_for_rest() -> void:
	var link: Link = online.link()
	if not link.resting():
		_end_rest()
		return
	var left: int = maxi(ceili(_net_tuning.rest_seconds - (Time.get_ticks_msec() - _rest_since) * 0.001), 0)
	var ready: bool = link.myself.rested
	menu.say_period(("Waiting for %s, %d" % [link.names_of(&"rested", false), left]) if ready else "Starts in %d seconds" % left, ready)


func _end_rest() -> void:
	_resting = false
	if _hit_on:
		# The others are ready already.
		_end_replay()
		_hit_on = false
	if _room.visible:
		_close_room()
	menu.visible = false
	_forget_keys()
	_update_mouse()


# ---- the replay room ----

func _open_room() -> void:
	var reels: Array[Replay.Reel] = [Replay.Reel.new("the last 30 seconds", _replay.tape)]
	reels.append_array(_replay.goals)
	if _replay.tape.size() < 2:
		return
	menu.visible = false
	_panes = arena.broken_glass()
	effects.snow = null
	for view: SkaterView in _skater_views:
		view.set_helmet_aside()
	hud.visible = false
	pro_hud.visible = false
	_draw_ring.visible = false
	_stick_ring.visible = false
	for view: SkaterView in _skater_views:
		view.show_marks(false, false)
	_puck_view.show_mark(false)
	_preview.visible = false
	roof.show_board(false)
	_crew.visible = false
	_stretcher.visible = false
	_goofy.visible = false
	_room.open(reels, Vector2(sim.rink.half_width(), sim.rink.half_length()))
	_seek(0)
	_update_mouse()


func _close_room() -> void:
	if not _room.visible:
		return
	# Everybody is put back where he was, in the middle of whatever he was doing.
	_seek(_replay.tape.size() - 1, _replay.tape)
	_room.close()
	arena.leave_broken(_panes)
	_put_on_stage(sim)
	for view: SkaterView in _skater_views:
		view.bring_helmet_back()
	officials.place(sim)
	effects.set_speed(1.0)
	effects.snow = rink_view.snow
	# Only if they were at work: their bodies stand at centre ice until they are called.
	_crew.visible = _crew.busy
	_stretcher.visible = _stretcher.busy
	_goofy.visible = true
	pro_hud.visible = night != null
	if shots.showing == CameraShots.Show.NONE:
		camera.current = true
	else:
		shots.current = true
	roof.show_board(shots.showing != CameraShots.Show.NONE)
	hud.visible = true
	_preview.visible = shots.showing == CameraShots.Show.NONE
	_puck_view.show_mark(shots.showing == CameraShots.Show.NONE)
	if not _resting or online.connected() and online.link().resting() or not online.connected():
		menu.come_back()
	_update_mouse()


## Jumps to a moment. What came just before is played first, unseen, so whoever fell is down.
func _seek(to: int, frames: Array[Replay.Frame] = _room.frames()) -> void:
	_clear_views()
	arena.mend_glass()
	var from: int = Replay.run_up(frames, to, RUN_UP, LONGEST_RUN_UP)
	for i: int in from:
		if frames[i].lined_up():
			arena.mend_glass()
		for e: SimEvent in frames[i].events:
			if e.type == SimEvent.GLASS_BREAK:
				arena.break_glass(e.pos, 0.0)
	_replay.put(frames[from])
	_put_on_stage(_replay.stage)
	officials.place(_replay.stage)
	_room_at = from
	while _room_at < to:
		_step_room(frames, false)
		_draw_play(_replay.stage, 1.0, MatchSim.DT)


## The next frame comes on the stage, and what happened in it is acted out.
func _step_room(frames: Array[Replay.Frame], loud: bool) -> void:
	var stage: MatchSim = _replay.stage
	_room_at += 1
	var last: Replay.Frame = frames[_room_at - 1]
	_replay.put(frames[_room_at])
	if frames[_room_at].lined_up():
		arena.mend_glass()
	if frames[_room_at].cut:
		_put_on_stage(stage)
		officials.place(stage)
		_clear_views()
		return
	_before_puck.copy_from(last.puck)
	for s: SkaterState in stage.skaters:
		_before_skaters[s.id].copy_from(last.skaters[s.id])
	for i: int in stage.goalies.size():
		_goalie_views[i].remember(stage.goalies[i])
	effects.track_puck(stage.puck, stage.rink)
	officials.step(stage)
	for e: SimEvent in stage.events:
		SkaterView.act(e, stage, _skater_views)
		if loud:
			sounds.on_replay(e)
			if e.flattened():
				effects.burst(e.pos, 0.35)
		if e.type == SimEvent.GLASS_BREAK:
			arena.break_glass(e.pos, e.power if loud else 0.0)
		elif e.type == SimEvent.GOALIE_DOWN:
			_goalie_views[e.team].flatten(e.power)


func _show_room(delta: float) -> void:
	_room.advance(delta)
	var frames: Array[Replay.Frame] = _room.frames()
	var to: int = mini(floori(_room.at) + 1, frames.size() - 1)
	var winding: bool = _room.winding != 0.0
	var puck_at: Vector3
	if winding:
		# Nobody acts anything out on the way. That is done where it stops.
		_clear_views()
		_replay.put(frames[to])
		_put_on_stage(_replay.stage)
		officials.place(_replay.stage)
		_room_at = to
		puck_at = _draw_play(_replay.stage, 1.0, delta)
	else:
		if _was_winding or to < _room_at or to - _room_at > FAR:
			_seek(to)
		while _room_at < to:
			_step_room(frames, _room.pace() >= 0.25)
		effects.set_speed(maxf(_room.pace(), 0.01))
		puck_at = _draw_play(_replay.stage, clampf(_room.at - (to - 1), 0.0, 1.0), delta * _room.pace())
	_was_winding = winding
	arena.follow_play(_replay.stage, delta * _room.pace())
	var man: Vector3 = _skater_views[_room.man].global_position if _room.man >= 0 else puck_at
	_room.aim(man, puck_at, delta)
	# Whoever is right in front of the camera is not in the picture.
	for view: SkaterView in _skater_views:
		if view.visible and view.global_position.distance_to(_room.camera.position - Vector3(0, 1.1, 0)) < SkaterView.TOO_CLOSE * 0.5:
			view.visible = false


# ---- after the game ----

func _begin_stars() -> void:
	_stars_on = true
	var best: Array[Vector2i] = stats.stars(sim, load("res://tuning/stars.tres") as StarTuning)
	if best.is_empty():
		_open_result()
		return
	_stars.open(best, stats)
	if _replay.top != null:
		_start_replay(_replay.top)
		_stars.show_clip()
	else:
		_skate_stars()
	hud.visible = false


## After the best moment of the game the three of them come out, third star first.
func _skate_stars() -> void:
	_replay_time = 0.0
	if _replay.showing:
		_end_replay()
	var show := StarsShow.new()
	_open_ice_show(show)
	show.turn.connect(func(which: int) -> void:
		_stars.reveal(which)
		announcer.star(which, _stars.stars[which])
		sounds.react("claps" if which > 0 else "cheer", 0.7))
	show.threw.connect(func() -> void:
		sounds.play("sweep", 0.7)
		sounds.react("ooh", 0.7))
	show.caught.connect(func() -> void: sounds.react("cheer", 0.9))
	show.begin(_stars.stars)
	arena.roar(CHEERING)


## The clip before them or the three themselves.
func _are_stars_out() -> bool:
	return _stars_on and (_replay.showing or _ice_show is StarsShow)


func _is_everybody_done() -> bool:
	return _are_stars_out() and online.connected() and online.link().hurried()


## The same as with a replay: one press for all of it, and online it takes everybody.
func _skip_stars() -> void:
	if _replay_time < REPLAY_GUARD:
		return
	if online.connected():
		online.link().set_hurry()
	else:
		_end_stars()


func _end_stars() -> void:
	if _replay.showing:
		_end_replay()
	_stars.close()
	_drop_ice_show()
	_cut_to(CameraShots.Show.FINAL)
	_open_result()


## Everybody in the game makes room for them.
func _open_ice_show(show: IceShow) -> void:
	_cut_to(CameraShots.Show.FINAL)
	hud.visible = false
	_show_rink_only(true)
	_ice_show = show
	add_child(show)
	show.build(sim.rink, _sim_tuning)
	show.eye.current = true
	_replay_time = 0.0


func _drop_ice_show() -> void:
	if _ice_show == null:
		return
	_ice_show.queue_free()
	_ice_show = null
	_show_rink_only(false)
	_cut_to(CameraShots.Show.FINAL)


func _show_rink_only(on: bool) -> void:
	_players.visible = not on
	_preview.visible = false
	for one: LocalPlayer in _others:
		one.preview.visible = false


## One drawn frame of it.
func _show_ice(delta: float) -> void:
	_replay_time += delta
	if not _ice_show.advance(minf(delta, LONGEST_FRAME)) or _is_everybody_done():
		_end_ice_show()


func _push_ice_show() -> void:
	if _replay_time < REPLAY_GUARD:
		return
	var cup := _ice_show as CupShow
	if cup != null and cup.push():
		return
	_end_ice_show()


func _end_ice_show() -> void:
	if _ice_show is StarsShow:
		_end_stars()
		return
	_drop_ice_show()
	if _cup_back.is_valid():
		var back: Callable = _cup_back
		_open_main_menu()
		back.call()
	else:
		_open_result()


## Yours is the first pair of hands on it in your career, and in a season the best scorer's.
func _begin_cup() -> void:
	_cup_due = false
	var show := CupShow.new()
	_open_ice_show(show)
	show.lifted.connect(func() -> void:
		sounds.play("horn", 0.8)
		sounds.react("cheer", 1.0))
	show.lap_began.connect(func() -> void: sounds.react("cheer", 0.9))
	show.photo_taken.connect(func() -> void:
		sounds.play("click", 1.0)
		sounds.play("claps", 0.8))
	var squad: TeamData = League.team(HUMAN_TEAM)
	var man: int = squad.best_skater()
	var words: PackedStringArray = []
	if menu.pro_game:
		man = menu.career.place_on(squad)
		words = menu.career.photo_words()
	else:
		words = menu.now_in().photo_words()
	show.begin(HUMAN_TEAM, man, words)
	arena.roar(CHEERING * 2.0)


## The final was simmed, so the rink is opened just for the cup.
func _show_simmed_cup(career: bool) -> void:
	online.close()
	_matchup = menu.career.cup_matchup() if career else League.Matchup.new(menu.now_in().club, menu.now_in().beaten())
	if not career:
		_matchup.invite(HUMAN_TEAM, settings.star())
	_use_sliders(settings.picks.duplicate())
	_open_match(_new_sim(settings.config(), [_level(1), _level(settings.level)], _played), false, false)
	menu.pro_game = career
	menu.season_game = not career
	_cup_back = menu.open_pro if career else menu.reopen_season
	menu.visible = false
	_begin_cup()
	_update_mouse()


## Online everybody has to want it. The host's PC then starts it.
func _want_rematch() -> void:
	if online.host != null:
		_rematch = not _rematch
		online.host.set_stage(Link.Stage.LOBBY if _rematch else Link.Stage.RESULTS)
		if _rematch and online.can_start():
			_start_as_host()
			return
	else:
		var wants: bool = online.join.myself.stage != Link.Stage.READY
		online.join.set_stage(Link.Stage.LOBBY)
		online.join.set_stage(Link.Stage.READY if wants else Link.Stage.RESULTS)
	menu.show_online(online)


## Nobody is in the middle of a move any more.
func _clear_views() -> void:
	effects.clear_trail()
	for view: SkaterView in _skater_views:
		view.calm_down()
	for view: GoalieView in _goalie_views:
		view.recover()
		view.feel(0.0)


## Both ends of the next drawn moment are this one, so nothing slides there.
func _put_on_stage(shown: MatchSim) -> void:
	_before_puck.copy_from(shown.puck)
	for s: SkaterState in shown.skaters:
		_before_skaters[s.id].copy_from(s)
	for i: int in shown.goalies.size():
		_goalie_views[i].remember(shown.goalies[i])
		_goalie_views[i].remember(shown.goalies[i])


## One drawn frame of the replay.
func _show_replay(delta: float) -> void:
	_replay_time += delta
	var going: bool = _replay.advance(delta)
	var stage: MatchSim = _replay.stage
	while true:
		var last: Replay.Frame = _replay.next_frame()
		if last == null:
			break
		_before_puck.copy_from(last.puck)
		for s: SkaterState in stage.skaters:
			_before_skaters[s.id].copy_from(last.skaters[s.id])
			effects.spray_from(last.skaters[s.id], s)
		for i: int in stage.goalies.size():
			_goalie_views[i].remember(stage.goalies[i])
		effects.track_puck(stage.puck, stage.rink)
		officials.step(stage)
		for e: SimEvent in stage.events:
			SkaterView.act(e, stage, _skater_views)
			sounds.on_replay(e)
			if e.type == SimEvent.GLASS_BREAK:
				arena.break_glass(e.pos, e.power)
			elif e.type == SimEvent.GOALIE_DOWN:
				_goalie_views[e.team].flatten(e.power)
			if e.flattened():
				# Less of it than live: slow snow hangs in front of him.
				effects.burst(e.pos, 0.35)
	effects.set_speed(_replay.speed)
	_draw_play(stage, _replay.blend(), delta * _replay.speed)
	shots.advance(delta, _replay_subject())
	if _stars_on:
		if _is_everybody_done():
			_end_stars()
		elif not going:
			_skate_stars()
		return
	if _hit_on:
		if not going:
			_open_period()
		return
	if not going or (online.connected() and online.link().skipped()):
		_end_replay()


func _replay_subject() -> Vector3:
	var m: Replay.Moment = _replay.best
	if m.kind == SimEvent.GOAL:
		return _puck_view.spot()
	if m.kind == SimEvent.GOALIE_DOWN:
		return _goalie_views[m.team].position
	return _skater_views[m.skater].global_position if m.skater >= 0 else Vector3(m.spot.x, 0.0, m.spot.y)


## Events are what happened this tick, as far as this screen should show.
func _tell_everyone(events: Array[SimEvent]) -> void:
	stats.update(sim)
	if not _demo and sim.config.periods > 0 and online.join == null:
		_replay.record(sim, events)
	for e: SimEvent in events:
		hud.on_event(e, sim, stats)
		if not _demo:
			sounds.on_event(e, HUMAN_TEAM)
			announcer.on_event(e, sim, stats)
			music.on_event(e, HUMAN_TEAM)
		_show_event(e)
		if e.type == SimEvent.PERIOD_END and not _demo and not sim.is_decided():
			_rest_due = true
		if e.type in LINED_UP:
			_rest_due = false
		if e.type == SimEvent.GAME_END:
			_end_game()
		if e.type in LINED_UP and online.connected():
			online.link().forget_hurry()
		if e.type in LINED_UP:
			# Players are placed, not skated, to the dot.
			_remember()
			officials.place(sim)
		if e.type == SimEvent.PENALTY_OVER or e.type == SimEvent.LINE_CHANGE:
			_before_skaters[e.skater].copy_from(sim.skaters[e.skater])
		if e.type == SimEvent.PUCK_RESET:
			# Do not draw the puck sliding across the rink to its new spot.
			_before_puck.copy_from(sim.puck)
			effects.clear_trail()
	for i: int in sim.skaters.size():
		effects.spray_from(_before_skaters[i], sim.skaters[i])
	for i: int in sim.goalies.size():
		_goalie_views[i].remember(sim.goalies[i])
	effects.track_puck(sim.puck, sim.rink)
	officials.step(sim)
	box_men.step(sim)


## Animation, snow and camera shake for something that just happened.
func _show_event(e: SimEvent) -> void:
	SkaterView.act(e, sim, _skater_views)
	if night != null:
		pro_hud.on_event(e, seat as ProSeat, sim)
	arena.on_event(e, League.now.home)
	if not _demo and (sim.whistle == null or hud.chirp.skater < 0):
		hud.chirp.on_event(e)
	match e.type:
		SimEvent.SHOT:
			if e.detail != "wrist":
				camera.shake(1.0 if e.detail == "mega" else 0.35)
		SimEvent.REF_YELL:
			hud.chirp.say(e.skater, Chirps.to_the_ref(e.tick))
		SimEvent.REF_HIT:
			effects.burst(e.pos, 1.0)
			camera.shake(0.85)
			_freeze(0.5)
			hud.chirp.say(e.skater, Chirps.to_the_ref(e.tick))
		SimEvent.REF_DOWN:
			officials.flatten(sim.whistle, e.tick)
			effects.burst(e.pos, 1.0)
			camera.shake(1.0)
		SimEvent.HIT:
			var big: bool = e.flattened()
			effects.burst(e.pos, 1.0 if big else 0.45)
			camera.shake(1.3 if e.detail == "smash" else 0.85 if big else 0.5)
			if big:
				_freeze(1.0 if e.detail == "smash" else 0.5)
		SimEvent.BUMP:
			effects.burst(e.pos, 0.3)
		SimEvent.BACK_ON:
			benches.sit_down(e.skater)
		SimEvent.PUNCH:
			camera.shake(0.3)
		SimEvent.FIGHT_START:
			if not _demo:
				_watch_fight(e)
		SimEvent.FIGHT_OVER:
			benches.cheer(e.team)
			if e.detail == "knockout":
				_slow_down()
				var head: Vector2 = _lands_at(e)
				# The picture goes down to the two of them.
				_fight_spot = Vector3(head.x, -0.35, head.y).lerp(_fight_spot, 0.3)
				officials.count_out(head, CameraShots.behind_fight(sim.skaters[e.other].pos, (sim.skaters[e.other].pos - sim.skaters[e.skater].pos).angle()))
			for id: int in [e.skater, e.other]:
				if id == e.other and e.detail == "knockout":
					# He goes to the dressing room, not to the box.
					continue
				box_men.sit(sim.skaters[id], _skater_views[id].face(), e.power)
		SimEvent.CARRY:
			_to_carry = e
		SimEvent.REF_WRONG:
			# Not while they play: nobody can skate through that.
			if sim.phase == MatchSim.Phase.DEAD:
				_goofy.pelt(officials.referee_at(1.0))
		SimEvent.GOOFY:
			if e.detail == Goofy.FAN_DOWN:
				_goofy.fan_down(Vector2(e.pos.x, e.pos.z), sim.skaters[e.skater].vel)
				_skater_views[e.skater].play(&"hit", sim.skaters[e.skater].facing, sim.skaters[e.skater].vel)
				effects.burst(e.pos, 1.0)
				camera.shake(0.9)
			else:
				_to_goof = e
		SimEvent.GLASS_BREAK, SimEvent.OVER_BOARDS:
			if e.type == SimEvent.OVER_BOARDS:
				benches.make_room(e.skater, e.pos)
				effects.burst(e.pos, 1.0)
			camera.shake(1.0)
			if e.type == SimEvent.OVER_BOARDS or e.skater >= 0:
				_freeze(1.0)
		SimEvent.GOALIE_DOWN:
			camera.shake(1.0)
			_freeze(1.0)
			_goalie_views[e.team].flatten(e.power)
		SimEvent.POWER:
			camera.shake(0.5)
		SimEvent.POST:
			camera.shake(0.45)
		SimEvent.SAVE:
			camera.shake(clampf(e.power / 60.0, 0.0, 0.5))
			_goalie_views[e.team].jolt(clampf(e.power / 30.0, 0.0, 1.0))
		SimEvent.GOAL:
			camera.shake(1.0)
			_star = Hud.scorer_of(e, sim)
			if not _demo and sim.config.periods > 0 and e.detail != "shootout":
				_until_goal_shot = CameraShots.GOAL_DELAY
			benches.cheer(e.team)
			var picks: int = _who_picks(e.team)
			if picks > 0:
				hud.ask_celly(true, picks)
			elif not _demo and not _refs() and sim.star >= 0 and e.team == HUMAN_TEAM and (night == null or sim.star == seat.skater and (seat as ProSeat).out):
				hud.ask_celly(true)
			for i: int in _goalie_views.size():
				_goalie_views[i].feel(1.0 if sim.goalies[i].team == e.team else -1.0)
		SimEvent.PASS:
			if e.skater < 0 and e.team >= 0:
				_goalie_views[e.team].throw_it()
		SimEvent.PENALTY:
			officials.call_out(e.detail)
		SimEvent.WHISTLE:
			if e.detail in ["offside", "icing"]:
				officials.call_out(e.detail)
		SimEvent.CELLY:
			hud.ask_celly(false)
			# The slow part is over: dancing looks best at full speed.
			Engine.time_scale = 1.0
		SimEvent.TOGETHER:
			benches.cheer(e.team)
			shots.see_team(int(e.power), Vector2(0.0, sim.bench_spot(sim.skaters[e.skater]).y).normalized())
			# The computer plays behind the menu, where nobody should hear it.
			if not _demo:
				sounds.react("cheer", 0.6)
		SimEvent.PERIOD_START:
			_turn_view()
			rink_view.marks.clean()
			rink_view.snow.clean()
		SimEvent.FACEOFF_SET, SimEvent.PUCK_RESET:
			_until_goal_shot = 0.0
			_stretcher.stop()
			_to_carry = null
			_goofy.sweep()
			_to_goof = null
			if shots.showing in [CameraShots.Show.GOAL, CameraShots.Show.FIGHT, CameraShots.Show.REPAIR, CameraShots.Show.CARRY, CameraShots.Show.GOOFY]:
				_cut_to(_play_view())
			for view: GoalieView in _goalie_views:
				view.feel(0.0)
				view.recover()


## Everything stands still for a moment, so a huge hit has weight. The sim does not
## know: its ticks just come late, and clicks made meanwhile are kept.
func _freeze(share: float) -> void:
	if _demo or online.connected() or shots.showing not in [CameraShots.Show.NONE, CameraShots.Show.BENCH] or _camera_tuning.hit_freeze <= 0.0:
		return
	_thaw_at = maxi(_thaw_at, Time.get_ticks_usec() + int(_camera_tuning.hit_freeze * share * 1000000.0))
	Engine.time_scale = FROZEN


## The punch that ends a fight, in slow motion. Not online: two games have to run at the same speed.
func _slow_down() -> void:
	if not _demo and not online.connected() and not _skipping and shots.showing == CameraShots.Show.FIGHT:
		_slow_left = KNOCKOUT_SLOW
		Engine.time_scale = KNOCKOUT_SPEED


## Where the head of a man ends up who is knocked over: his own length from the other one.
func _lands_at(e: SimEvent) -> Vector2:
	var loser: Vector2 = sim.skaters[e.other].pos
	return loser + (loser - sim.skaters[e.skater].pos).normalized() * FELL


func _watch_fight(e: SimEvent) -> void:
	var others: Array[Vector2] = []
	for s: SkaterState in sim.active:
		if s.id != e.skater and s.id != e.other:
			others.append(s.pos)
	_cut_to(CameraShots.Show.FIGHT)
	shots.begin_fight(Vector3(e.pos.x, 0.0, e.pos.z), (sim.skaters[e.other].pos - sim.skaters[e.skater].pos).angle(), others)
	_fight_spot = Vector3(e.pos.x, 0.0, e.pos.z)


## Behind the menus, and when play stops. dt is in real seconds.
func _play_music(dt: float) -> void:
	var in_menu: bool = menu.visible and opening == null
	music.follow(null if _demo or sim.config.periods == 0 else sim, in_menu, dt)
	song_card.follow(in_menu, menu.keeps_song(), menu.hides_song(), dt)


func _process(delta: float) -> void:
	_play_music(delta / Engine.time_scale)
	if opening != null:
		_show_opening(minf(delta, LONGEST_FRAME))
		return
	if _thaw_at > 0:
		if Time.get_ticks_usec() < _thaw_at:
			# Nothing is drawn anew, but the shake goes on.
			camera.hold(delta / FROZEN)
			return
		_thaw_at = 0
		Engine.time_scale = 1.0
	if _slow_left > 0.0:
		_slow_left -= delta / Engine.time_scale
		if _slow_left <= 0.0:
			Engine.time_scale = 1.0
	sounds.follow_play(sim, null if _demo or shots.showing == CameraShots.Show.INTRO else sim.skaters[seat.skater], menu.visible, delta)
	arena.follow_play(sim, delta * (_replay.speed if _replay.showing else 1.0))
	roof.show_score(sim, Hud.clock_text(sim), Hud.period_name(sim))
	_show_skip(delta)
	if _room.visible:
		_show_room(delta)
		return
	if menu.visible and menu.can_pause_play(_demo):
		sounds.hush()
		return
	if _ice_show != null:
		_show_ice(delta)
		return
	if _until_result > 0.0:
		_until_result -= delta
		if _until_result <= 0.0:
			_go_to_result()
	if _until_goal_shot > 0.0:
		_until_goal_shot -= delta
		if _until_goal_shot <= 0.0:
			_goal_time = 0.0
			_cut_to(CameraShots.Show.GOAL)
	elif shots.showing == CameraShots.Show.GOAL:
		_goal_time += delta / Engine.time_scale
		# The scorer picks first: his celly starts the clock of this stop again.
		if sim.star < 0 or sim.celly != Celly.Kind.NONE:
			_offer_skip(maxf(_carry_time() + _goofy_time() + _glass_time(), REPLAY_AT))
	hud.tick(delta)
	_ask_shooter()
	if _refs():
		_ask_call()
	if hud.asks_call:
		hud.count_celly(sim.whistle.answer_left / sim.whistle.tuning.answer_time)
	elif hud.asks_shooter:
		hud.count_celly(sim.shootout.wait / sim.tuning.pick_time)
	elif hud.asks_celly():
		hud.count_celly(1.0 - sim.celly_clock / Celly.wait(sim) if Celly.is_on(sim) else 0.0)
	if _replay.showing:
		_show_replay(delta)
		return
	var blend: float = Engine.get_physics_interpolation_fraction()
	# Legs and arms keep up with the game speed.
	# Everything stands still while he is asked.
	var frozen: bool = _refs() and sim.whistle.asking and sim.whistle.body == null
	var puck_at: Vector3 = _draw_play(sim, blend, delta * (sim.tuning.game_speed if not frozen else 0.001))
	_mend(delta)
	_help_off(delta)
	_goof_about()
	_goofy.litter.move(delta)
	box_men.show_state(delta)
	var me: SkaterState = sim.skaters[seat.skater]
	var spots: Array[Vector2] = []
	for one: LocalPlayer in _others:
		spots.append(_drawn_spot(one.me(), blend))
	if _refs() and sim.whistle.body != null:
		var here: Vector2 = officials.referee_at(blend)
		camera.behind(here, Vector2(puck_at.x, puck_at.z), sim.rink, delta)
		if shots.showing == CameraShots.Show.NONE:
			# Whoever skates between him and the camera is not in the picture.
			var eye := Vector2(camera.position.x, camera.position.z)
			for view: SkaterView in _skater_views:
				var at := Vector2(view.global_position.x, view.global_position.z)
				if Geometry2D.get_closest_point_to_segment(at, eye, eye.lerp(here, 0.8)).distance_to(at) < SkaterView.TOO_CLOSE * 0.45:
					view.visible = false
	else:
		var fan: Vector3 = _goofy.chased()
		# While a fan is out there he is what everybody looks at.
		if fan.is_finite():
			camera.follow(fan, Vector3.ZERO, _drawn_spot(me, blend), delta, spots)
		else:
			camera.follow(puck_at, sim.puck.vel, _drawn_spot(me, blend), delta, spots)
	var draws: bool = sim.phase == MatchSim.Phase.FACEOFF and shots.showing == CameraShots.Show.NONE and not menu.visible and not _demo \
		and sim.centre_of(HUMAN_TEAM) == me and not _refs()
	hud.follow_faceoff(sim, me, draws, delta)
	_draw_ring.show_state(sim, draws, hud.drew_early())
	for one: LocalPlayer in _others:
		one.ring.show_stick(one.me(), sim.phase == MatchSim.Phase.PLAY and shots.showing == CameraShots.Show.NONE and not menu.visible, Time.get_ticks_msec() * 0.001)
	_stick_ring.show_stick(me, sim.phase == MatchSim.Phase.PLAY and shots.showing == CameraShots.Show.NONE and not menu.visible and not _demo and not _refs(), Time.get_ticks_msec() * 0.001)
	camera.frame_faceoff(not _refs() and sim.phase == MatchSim.Phase.FACEOFF and sim.faceoff_timer > 0.0, delta)
	if shots.showing == CameraShots.Show.FIGHT and sim.fight != null:
		shots.turn_with(sim.fight.angle)
	if shots.showing != CameraShots.Show.NONE:
		var star: Vector3 = _skater_views[_star].global_position
		var near: bool = shots.showing == CameraShots.Show.GOAL or shots.showing == CameraShots.Show.FINAL
		if not shots.advance(delta, star if near else _fight_spot if shots.showing == CameraShots.Show.FIGHT else _stretcher.spot() if shots.showing == CameraShots.Show.CARRY else puck_at):
			_cut_to(_play_view())
		elif shots.showing == CameraShots.Show.GOAL:
			# His teammates skate past the camera on their way to him.
			for i: int in _skater_views.size():
				if i != _star and _skater_views[i].global_position.distance_to(shots.position) < SkaterView.TOO_CLOSE:
					_skater_views[i].visible = false
	if shots.showing == CameraShots.Show.FIGHT:
		# Whoever glides in front of the picture is not in it.
		var eye := Vector2(shots.position.x, shots.position.z)
		var centre := Vector2(_fight_spot.x, _fight_spot.z)
		for view: SkaterView in _skater_views:
			var at := Vector2(view.global_position.x, view.global_position.z)
			if at.distance_to(centre) > _sim_tuning.fight_gap * 2.0 and Geometry2D.get_closest_point_to_segment(at, eye, centre).distance_to(at) < SkaterView.TOO_CLOSE * 0.6:
				view.visible = false
	var fighter: int = me.id
	for one: LocalPlayer in _others:
		if sim.fight != null and sim.fight.side_of(fighter) < 0:
			fighter = one.seat.skater
	hud.show_fight(-1 if _refs() else fighter if night == null or (seat as ProSeat).out else -1, sim, shots.second_on_right())
	if night != null:
		var gate := Vector3(sim.rink.bench_x(0.0), 1.0, sim.bench_spot(me).y)
		pro_hud.show_state(night, seat as ProSeat, sim, shots.showing, camera.unproject_position(gate), _skipping, hud.has_banner(), delta)
		var heard: int = pro_hud.heard_by()
		var above := Vector3(0, 2.15, 0) + _skater_views[maxi(heard, 0)].global_position
		pro_hud.show_heard(camera.unproject_position(above), delta)
	if hud.chirp.skater >= 0:
		var over: Vector3 = _skater_views[hud.chirp.skater].global_position + Vector3(0, 2.2, 0)
		var eye: Camera3D = get_viewport().get_camera_3d()
		hud.chirp.follow(eye.unproject_position(over), not eye.is_position_behind(over) and sim.skaters[hud.chirp.skater].place == SkaterState.Place.ICE and not _room.visible, delta)
	hud.show_state(me, sim, stats, camera.unproject_position(_skater_views[seat.skater].global_position + Vector3(0, 2.15, 0)), delta)
	if hud.taught() and not settings.taught and not _refs():
		settings.taught = true
		settings.write()
	if not _refs():
		_you.show_aim(_attack_dir(), puck_at)
	for one: LocalPlayer in _others:
		var him: SkaterState = one.me()
		hud.show_other(one.number, him, sim, camera.unproject_position(_skater_views[him.id].global_position + Vector3(0, 2.15, 0)))
		one.show_aim(_attack_dir(), puck_at)


## Everyone and the puck, somewhere between the last tick and this one. Returns
## where the puck was drawn.
func _draw_play(shown: MatchSim, blend: float, delta: float) -> Vector3:
	var puck_at: Vector3 = _dropped(shown, NetView.hold(_before_puck.pos.lerp(shown.puck.pos, blend), _before_puck.pos, shown.puck.pos, shown.rink, PuckView.size_of(_sim_tuning)), blend, delta)
	_scene.puck = puck_at
	_scene.puck_vel = shown.puck.vel
	_scene.carrier = shown.puck.carrier
	_scene.faceoff = shown.phase == MatchSim.Phase.FACEOFF
	_scene.rink = shown.rink
	_scene.fight = shown.fight
	_scene.see(shown.skaters)
	for i: int in _skater_views.size():
		_skater_views[i].show_state(_before_skaters[i], shown.skaters[i], blend, _sim_tuning, delta, _scene)
		_skater_views[i].mark_ice(rink_view.marks)
		if _skater_views[i].stride_landed:
			if not _demo:
				sounds.play("stride", 0.34 if i == seat.skater else 0.10, 0.10, _skater_views[i].global_position)
	benches.bump(shown, _skater_views)
	officials.show_state(blend, _sim_tuning, delta, _scene)
	_mark_skaters()
	for i: int in _goalie_views.size():
		_goalie_views[i].holding = shown.held_by == i
		_goalie_views[i].covering = shown.held_by == i and shown.phase != MatchSim.Phase.PLAY
		_goalie_views[i].show_state(blend, puck_at, delta)
		if shown.held_by == i and shown.phase != MatchSim.Phase.FACEOFF:
			var glove: Vector3 = _goalie_views[i].in_glove()
			puck_at = Vector3(glove.x, maxf(glove.y - 0.05, shown.tuning.puck_half_height), glove.z)
	var held: bool = shown.puck.carrier != PuckState.NOBODY
	_puck_view.show_state(puck_at + (_skater_views[shown.puck.carrier].puck_sway if held else Vector3.ZERO))
	effects.draw_trail(puck_at)
	return puck_at


## At a faceoff the linesman has the puck until the drop, and then it falls. In
## the sim it lies on the dot all along.
func _dropped(shown: MatchSim, at: Vector3, blend: float, delta: float) -> Vector3:
	var waiting: bool = shown.phase == MatchSim.Phase.FACEOFF and officials.visible and shown.faceoff_timer > 0.0
	if waiting:
		_drop_from = officials.puck_in_hand(shown, blend)
		_drop_time = 0.0
	officials.hold_puck(_drop_from, waiting, delta)
	if waiting:
		return _drop_from
	_drop_time += delta
	var high: float = _drop_from.y - DROP_SPEED * _drop_time - 4.9 * _drop_time * _drop_time
	if high <= at.y or _drop_time > 1.0:
		return at
	var down: float = 1.0 - high / _drop_from.y
	return Vector3(lerpf(_drop_from.x, at.x, down), high, lerpf(_drop_from.z, at.z, down))


## The winners get the picture first, and then the final score.
func _end_game() -> void:
	if _demo:
		_start_demo()
		menu.visible = true
		_update_mouse()
		return
	if menu.season_game:
		_keep_season_game()
	if menu.night_game >= 0:
		_keep_night_game()
	if menu.ref_game:
		menu.ref_done(sim)
	if menu.pro_game:
		menu.career.finish_game(night, Vector2i(sim.score[0], sim.score[1]), sim.is_overtime() or sim.shootout != null, stats.men)
		menu.career.write()
		_cup_due = menu.career.is_champion()
	var won: int = 0 if sim.score[0] >= sim.score[1] else 1
	for s: SkaterState in sim.skaters:
		if s.team == won:
			_star = s.id
	for i: int in _skater_views.size():
		_skater_views[i].celebrate(sim.skaters[i].team == won and sim.score[0] != sim.score[1], i)
	_cut_to(CameraShots.Show.FINAL)
	if online.connected():
		online.link().forget_hurry()
	_until_result = RESULT_WAIT


func _go_to_result() -> void:
	_until_result = 0.0
	if not _stars_on:
		_begin_stars()


func _open_result() -> void:
	_until_result = 0.0
	if _cup_due:
		_begin_cup()
		return
	if online.connected():
		# Nobody who still watches the stars has to wait for him.
		online.link().set_hurry()
		online.link().set_stage(Link.Stage.RESULTS)
	menu.open_result(sim, stats, _role(), online.link().summary() if online.connected() else "")
	_update_mouse()


## Four cards with the shooters to pick from, for whoever here plays for that team.
func _ask_shooter() -> void:
	var team: int = sim.shootout.next_team() if ShooterPick.is_open(sim) and not _demo and not menu.visible else -1
	var who: int = _who_picks(team) if team >= 0 else 0
	var one: LocalPlayer = _everybody()[who]
	var ask: bool = team >= 0 and one.seat.team == team and not one.seat.gone and not (settings.auto_shooter and team == HUMAN_TEAM)
	if ask == hud.asks_shooter:
		return
	for here: LocalPlayer in _everybody():
		here.keys.cellies = FIRST_FOUR if ask else settings.cellies
	if ask:
		var kit: TeamData = League.team(team)
		var names: Array[String] = []
		for man: int in ShooterPick.cards(sim, team):
			names.append("#%d %s" % [kit.player_numbers[man], kit.player_names[man]])
		hud.ask_shooter(names, who)
	else:
		hud.ask_celly(false)


## Which of the others here picks the celly: the scorer, or the first of his team. 0 is you, or nobody.
func _who_picks(team: int) -> int:
	var best: int = 0 if team == seat.team else -1
	for one: LocalPlayer in _others:
		if sim.star >= 0 and one.seat.team == team and (best < 0 or sim.star == one.seat.skater):
			best = one.number
	return maxi(best, 0)


func _drawn_spot(s: SkaterState, blend: float) -> Vector2:
	return _before_skaters[s.id].pos.lerp(s.pos, blend) if s.place == SkaterState.Place.ICE else sim.puck.flat_pos()


func _mark_skaters() -> void:
	var target: SkaterState = _you.pass_target(_attack_dir())
	for one: LocalPlayer in _others:
		if target == null:
			target = one.pass_target(_attack_dir())
	# Everybody else in the game has a ring in his own colour, and his name over his head.
	var rings: Dictionary[int, Color] = {}
	var names: Array[Hud.NameTag] = []
	var playing_now: bool = shots.showing == CameraShots.Show.NONE and not _room.visible and not _refs()
	if online.connected() and not _demo:
		var link: Link = online.link()
		var everybody: Array[HumanSeat] = _seats if online.host != null else online.join.forecast.seats
		for i: int in everybody.size():
			var who: Person = link.crew[i]
			var man: SkaterState = sim.skaters[everybody[i].skater]
			if who == link.myself or everybody[i].gone or man.place != SkaterState.Place.ICE:
				continue
			rings[man.id] = SkaterView.FRIEND_RINGS[who.place]
			var head: Vector3 = _skater_views[man.id].global_position + Vector3.UP * 2.15
			if playing_now and not camera.is_position_behind(head):
				names.append(Hud.NameTag.new(who.title(), rings[man.id], camera.unproject_position(head)))
		if playing_now and seat.is_watching(sim):
			hud.notice("YOU ARE BACK IN AS SOON AS THERE IS A FREE MAN", 0.2, true)
	if not _others.is_empty():
		for one: LocalPlayer in _everybody():
			if one.me().place == SkaterState.Place.ICE:
				rings[one.seat.skater] = LocalPlayer.RINGS[one.colour]
	if _refs() and sim.whistle.about != null and sim.whistle.asking and not menu.visible:
		for id: int in [sim.whistle.about.by, sim.whistle.about.on]:
			if id >= 0 and _skater_views[id].visible:
				names.append(Hud.NameTag.new(_shirt(id), UiKit.GOLD if id == sim.whistle.about.by else UiKit.SOFT, camera.unproject_position(_skater_views[id].global_position + Vector3.UP * 2.15)))
	hud.show_names(names)
	for i: int in _skater_views.size():
		var playing: bool = playing_now and sim.skaters[i].place == SkaterState.Place.ICE
		_skater_views[i].show_marks(playing and i == seat.skater, playing and target != null and target.id == i,
			rings.get(i, Color.TRANSPARENT) if playing else Color.TRANSPARENT)


## Any key or click skips the opening, before anything on the screen can take it.
func _input(event: InputEvent) -> void:
	if opening == null:
		return
	if event.is_pressed() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		_end_opening()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	var any: bool = click != null and click.pressed or event.is_action_pressed(&"pause") or _is_skip(event)
	if _until_result > 0.0:
		if any and _until_result < RESULT_WAIT - RESULT_GUARD:
			_go_to_result()
		return
	if _hit_on and _replay.showing:
		if any and _replay_time > REPLAY_GUARD:
			_open_period()
			get_viewport().set_input_as_handled()
		return
	if _are_stars_out():
		if any and not menu.visible:
			_skip_stars()
			get_viewport().set_input_as_handled()
		return
	if _ice_show != null:
		if any and not menu.visible:
			_push_ice_show()
			get_viewport().set_input_as_handled()
		return
	if any and not menu.visible and hud.asks_celly() and not event.is_action_pressed(&"pause"):
		# He was still shooting when it went in. That must not skip the picking.
		return
	if any and not menu.visible and shots.showing in [CameraShots.Show.INTRO, CameraShots.Show.GOAL, CameraShots.Show.REPLAY, CameraShots.Show.REPAIR, CameraShots.Show.CARRY]:
		_skip_shot()
		return
	if (shots.showing == CameraShots.Show.BENCH or _is_box_skip()) and not menu.visible and not _skipping and sim.phase != MatchSim.Phase.OVER \
			and _is_skip(event):
		_skipping = true
		hud.forget_news()
		return
	if lessons != null and not menu.visible and event.is_action_pressed(&"skip_lesson"):
		lessons.skip()
	elif event.is_action_pressed(&"tuning_panel"):
		panel.visible = not panel.visible
		_update_mouse()
	elif event.is_action_pressed(&"pause") or menu.visible and _is_back(event):
		if not menu.visible:
			menu.open_pause(_role(), sim, not online.connected() and sim.config.periods > 0 and _replay.tape.size() > 60)
			if online.connected():
				online.link().set_paused(true)
			_update_mouse()
		elif menu.go_back():
			sounds.play("back", Menu.BACK_LOUD)
		elif menu.can_resume():
			_resume()
	elif event.is_action_pressed(&"fullscreen"):
		settings.fullscreen = not settings.fullscreen
		settings.write()
		menu.refresh()
		_use_settings()


## What the screen calls skipping. Godot's own accept has no controller button in it.
static func _is_skip(event: InputEvent) -> bool:
	var button := event as InputEventJoypadButton
	return button != null and button.pressed and button.button_index == Pad.ACCEPT or event.is_action_pressed(&"stick_move") or event.is_action_pressed(&"ui_accept")


static func _is_back(event: InputEvent) -> bool:
	var button := event as InputEventJoypadButton
	return button != null and button.pressed and button.button_index == Pad.BACK


## Keep the cursor in the window while playing, so a click never lands on
## another screen.
func _update_mouse() -> void:
	var held: bool = not panel.visible and not menu.visible and not _room.visible
	_name_for_first()
	var mouse: bool = not Pad.on
	if not _others.is_empty() and not menu.visible:
		mouse = LocalInput.KEYS in _all_hold()
	if not mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if held else Input.MOUSE_MODE_HIDDEN
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED if held else Input.MOUSE_MODE_VISIBLE


## The way that is up on the screen. It is where you attack, but for two against each other.
func _attack_dir() -> float:
	return MatchSim.attack_dir(HUMAN_TEAM) * _turned


func _net_point() -> Vector3:
	return _you.net_point(_attack_dir())


func _remember() -> void:
	for i: int in sim.skaters.size():
		_before_skaters[i].copy_from(sim.skaters[i])
	_before_puck.copy_from(sim.puck)


## The building wears the home team's colours, so it is built again for other teams.
func _build_world(rink: RinkSpec, players: int) -> void:
	if _world != null:
		_world.queue_free()
	_world = Node3D.new()
	add_child(_world)
	_built_for = _matchup
	_built_rink = rink
	var home: TeamData = League.team(League.now.home)
	light.wear(home.rink)
	sounds.learn_horn(League.team(HUMAN_TEAM))
	sounds.outdoors = rink.outdoors
	announcer.outdoors = rink.outdoors
	rink_view = PondRink.new() if rink.outdoors else RinkView.new()
	_world.add_child(rink_view)
	rink_view.build(rink, home)
	rink_view.make_mirror(light)
	light.go_outside(rink.outdoors)
	var away: TeamData = League.team(1 - League.now.home)
	var sides: Array[TeamData] = [League.team(0), League.team(1)]
	arena = PondArena.new() if rink.outdoors else ArenaView.new()
	_world.add_child(arena)
	arena.build(rink, home, away)
	arena.show_snow(rink_view.snow)
	benches = BenchView.new()
	_world.add_child(benches)
	benches.build(rink, sides, players)
	roof = RoofView.new()
	_world.add_child(roof)
	roof.build(rink, sides, home)
	# The shader has its own, softer picture of the lamps for the ice.
	for node: Node in roof.find_children("*", "GeometryInstance3D", true, false):
		if (node as GeometryInstance3D).layers == ArenaLight.ICE_LAYER:
			(node as GeometryInstance3D).layers = IceMirror.FLAT_LAYER
	roof.show_board(false)
	for inside: Node3D in [roof, benches]:
		inside.visible = not rink.outdoors


func _notification(what: int) -> void:
	# Say goodbye, and close the router's port again.
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE] and online != null:
		online.quit()
