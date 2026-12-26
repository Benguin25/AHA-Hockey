class_name Main
extends Node3D
## Runs the sim at 60 ticks a second and draws it, blending between ticks.

const SIM_FILE := "sim.tres"
const CAMERA_FILE := "camera.tres"
const HUMAN_TEAM: int = 0

var sim: MatchSim
var panel: TuningPanel
var hud: Hud
var camera: CameraRig
var seat: HumanSeat
var stats: MatchStats
var menu: Menu
var settings := GameSettings.new()
var sounds: SoundBoard
var effects: Effects
var arena: ArenaView
var rink_view: RinkView
var benches: BenchView
var roof: RoofView

var _sim_tuning: SimTuning
var _camera_tuning: CameraTuning
var _input: LocalInput
## Holds everything that belongs to one match, so a new one can replace it.
var _players: Node3D
var _rink: RinkSpec
var _skater_views: Array[SkaterView] = []
var _goalie_views: Array[GoalieView] = []
var _puck_view: PuckView
var _aim_marker: MeshInstance3D
var _before_skaters: Array[SkaterState] = []
var _before_puck := PuckState.new()
var _scene := SkaterView.Scene.new()


func _ready() -> void:
	LocalInput.register_bindings()
	_sim_tuning = TuningStore.load_tuning(SIM_FILE) as SimTuning
	_camera_tuning = TuningStore.load_tuning(CAMERA_FILE) as CameraTuning
	_rink = load("res://tuning/rink.tres") as RinkSpec
	_build_world(_rink)
	camera = CameraRig.new()
	add_child(camera)
	_input = LocalInput.new()
	add_child(_input)
	hud = Hud.new()
	add_child(hud)
	hud.build()
	panel = TuningPanel.new()
	add_child(panel)
	var files: Dictionary[String, Resource] = {SIM_FILE: _sim_tuning, CAMERA_FILE: _camera_tuning}
	panel.build(files)
	settings.read()
	SoundBoard.set_volume(settings.volume / 10.0)
	sounds = SoundBoard.new()
	add_child(sounds)
	menu = Menu.new()
	add_child(menu)
	menu.build(settings)
	menu.play_chosen.connect(func() -> void: start(false))
	menu.practice_chosen.connect(func() -> void: start(true))
	menu.resumed.connect(_resume)
	menu.clicked.connect(func() -> void: sounds.play("click", 0.6))
	start(false)
	menu.open("AHA HOCKEY", "", false)
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	_update_mouse()


## Starts a new match with the menu's settings, or a practice. The level is the
## opponents'. Your own team always plays at Pro.
func start(practice: bool) -> void:
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var theirs: AiLevel = pro
	if not practice:
		theirs = load("res://tuning/ai_%s.tres" % GameSettings.LEVELS[settings.level]) as AiLevel
	var levels: Array[AiLevel] = [pro, theirs]
	var config: MatchConfig = load("res://tuning/%s.tres" % ("practice" if practice else "match")) as MatchConfig
	if not practice:
		config = config.duplicate() as MatchConfig
		config.period_seconds = settings.minutes * 60.0
	sim = MatchSim.new(_rink, _sim_tuning, config, int(Time.get_unix_time_from_system()), levels,
		load("res://tuning/ai.tres") as AiTuning)
	stats = MatchStats.new()
	rink_view.marks.clean()
	seat = HumanSeat.new(HUMAN_TEAM, sim.centre_of(HUMAN_TEAM).id)
	_build_players()
	camera.setup(_camera_tuning, _attack_dir(), sim.skaters[seat.skater].pos)
	hud.new_match(theirs.title, practice)
	_resume()


func _resume() -> void:
	menu.visible = false
	_input.forget()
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
		var view := SkaterView.new()
		_players.add_child(view)
		view.build(s.team, s.id)
		_skater_views.append(view)
		_before_skaters.append(SkaterState.new())
	for g: GoalieState in sim.goalies:
		var view := GoalieView.new()
		_players.add_child(view)
		view.build(g.team)
		_goalie_views.append(view)
	_puck_view = PuckView.new()
	_players.add_child(_puck_view)
	_puck_view.build(_sim_tuning)
	effects = Effects.new()
	_players.add_child(effects)
	effects.build(sim.skaters.size())
	for i: int in sim.goalies.size():
		_goalie_views[i].remember(sim.goalies[i])
	_remember()


func _physics_process(_delta: float) -> void:
	if menu.visible:
		return
	_remember()
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	if _input.take_switch():
		seat.switch_player(sim)
	inputs[seat.skater] = _input.read(_aim_point(), _attack_dir())
	if _is_one_timer(inputs[seat.skater].shoot):
		inputs[seat.skater].aim = _one_timer_point()
	if sim.config.periods > 0:
		inputs[seat.skater].call_puck = false
	seat.assist(inputs[seat.skater], sim)
	sim.tick(inputs)
	seat.follow_play(sim)
	stats.update(sim)
	for e: SimEvent in sim.events:
		hud.on_event(e, sim)
		sounds.on_event(e, HUMAN_TEAM)
		_show_event(e)
		if e.type == SimEvent.GAME_END:
			menu.open(_result(), _summary(), false)
			_update_mouse()
		if e.type == SimEvent.FACEOFF_SET:
			# Players are placed, not skated, to the dot.
			_remember()
		if e.type == SimEvent.PUCK_RESET:
			# Do not draw the puck sliding across the rink to its new spot.
			_before_puck.copy_from(sim.puck)
			effects.clear_trail()
	for i: int in sim.skaters.size():
		effects.spray_from(_before_skaters[i], sim.skaters[i])
	for i: int in sim.goalies.size():
		_goalie_views[i].remember(sim.goalies[i])
	effects.track_puck(sim.puck)


## Animation, snow and camera shake for something that just happened.
func _show_event(e: SimEvent) -> void:
	SkaterView.act(e, sim, _skater_views)
	arena.on_event(e, HUMAN_TEAM)
	match e.type:
		SimEvent.SHOT:
			if e.detail != "wrist":
				camera.shake(0.35)
		SimEvent.HIT:
			var big: bool = e.detail == "down"
			effects.burst(e.pos, 1.0 if big else 0.45)
			camera.shake(0.85 if big else 0.5)
		SimEvent.BUMP:
			effects.burst(e.pos, 0.3)
		SimEvent.POST:
			camera.shake(0.45)
		SimEvent.SAVE:
			camera.shake(clampf(e.power / 60.0, 0.0, 0.5))
			_goalie_views[e.team].jolt(clampf(e.power / 30.0, 0.0, 1.0))
		SimEvent.GOAL:
			camera.shake(1.0)
			benches.cheer(e.team)
			for i: int in _goalie_views.size():
				_goalie_views[i].feel(1.0 if sim.goalies[i].team == e.team else -1.0)
		SimEvent.PERIOD_START:
			rink_view.marks.clean()
		SimEvent.FACEOFF_SET, SimEvent.PUCK_RESET:
			for view: GoalieView in _goalie_views:
				view.feel(0.0)


func _process(delta: float) -> void:
	sounds.follow_play(sim, delta)
	arena.follow_play(sim, delta)
	roof.show_score(sim, Hud.clock_text(sim), Hud.period_name(sim))
	if menu.visible:
		return
	var blend: float = Engine.get_physics_interpolation_fraction()
	var puck_at: Vector3 = _before_puck.pos.lerp(sim.puck.pos, blend)
	_scene.puck = puck_at
	_scene.puck_vel = sim.puck.vel
	_scene.carrier = sim.puck.carrier
	_scene.faceoff = sim.phase == MatchSim.Phase.FACEOFF
	for i: int in _skater_views.size():
		_skater_views[i].show_state(_before_skaters[i], sim.skaters[i], blend, _sim_tuning, delta, _scene)
		_skater_views[i].mark_ice(rink_view.marks)
		if _skater_views[i].stride_landed:
			sounds.play("stride", 0.22 if i == seat.skater else 0.07, 0.12)
	_mark_skaters()
	for i: int in _goalie_views.size():
		_goalie_views[i].holding = sim.held_by == i
		_goalie_views[i].show_state(blend, puck_at, delta)
	var held: bool = sim.puck.carrier != PuckState.NOBODY
	_puck_view.show_state(puck_at + (_skater_views[sim.puck.carrier].puck_sway if held else Vector3.ZERO))
	effects.draw_trail(puck_at)
	var me: SkaterState = sim.skaters[seat.skater]
	camera.follow(puck_at, sim.puck.vel,
		_before_skaters[seat.skater].pos.lerp(me.pos, blend), delta)
	hud.show_state(me, sim, stats, delta)
	_aim_marker.position = (_one_timer_point() if _is_one_timer(false) else _aim_point()) + Vector3(0, 0.03, 0)


func _result() -> String:
	var ours: int = sim.score[HUMAN_TEAM]
	var theirs: int = sim.score[1 - HUMAN_TEAM]
	var word: String = "YOU WIN" if ours > theirs else "YOU LOSE" if ours < theirs else "TIE GAME"
	return "%s  %d - %d" % [word, ours, theirs]


func _summary() -> String:
	return "vs %s     Shots on goal %d - %d     Hits %d - %d     Passes %d - %d" % [
		GameSettings.LEVEL_NAMES[settings.level], stats.on_goal[0], stats.on_goal[1],
		stats.hits[0], stats.hits[1], stats.passes_done[0], stats.passes_done[1]]


func _mark_skaters() -> void:
	var target: SkaterState = null
	if sim.puck.carrier == seat.skater:
		target = Passing.pick_receiver(sim, sim.skaters[seat.skater], _aim_point())
	for i: int in _skater_views.size():
		_skater_views[i].show_marks(i == seat.skater, target != null and target.id == i)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"tuning_panel"):
		panel.visible = not panel.visible
		hud.show_help(not panel.visible)
		_update_mouse()
	elif event.is_action_pressed(&"pause"):
		if not menu.visible:
			menu.open("PAUSED", "", true)
			_update_mouse()
		elif not menu.go_back() and menu.can_resume():
			_resume()
	elif event.is_action_pressed(&"fullscreen"):
		var full: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_MAXIMIZED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


## Keep the cursor in the window while playing, so a click never lands on
## another screen.
func _update_mouse() -> void:
	var held: bool = not panel.visible and not menu.visible
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if held else Input.MOUSE_MODE_VISIBLE


func _attack_dir() -> float:
	return MatchSim.attack_dir(HUMAN_TEAM)


func _aim_point() -> Vector3:
	return Aiming.world_point(camera, _input.cursor,
		sim.skaters[seat.skater].pos, _attack_dir(), sim.rink, _camera_tuning)


## Shoot is pressed, or was a moment ago, with a pass on its way to you near their net.
func _is_one_timer(shooting: bool) -> bool:
	var me: SkaterState = sim.skaters[seat.skater]
	return ((shooting or me.one_timer_ready) and sim.pass_coming_to(me)
		and Aiming.near_net(me.pos, _attack_dir(), sim.rink))


func _one_timer_point() -> Vector3:
	return Aiming.one_timer_point(camera, _input.cursor, _attack_dir(), sim.rink, _camera_tuning)


func _remember() -> void:
	for i: int in sim.skaters.size():
		_before_skaters[i].copy_from(sim.skaters[i])
	_before_puck.copy_from(sim.puck)


func _build_world(rink: RinkSpec) -> void:
	var home: TeamData = SkaterView.team_data(HUMAN_TEAM)
	rink_view = RinkView.new()
	add_child(rink_view)
	rink_view.build(rink, home)
	var away: TeamData = SkaterView.team_data(1 - HUMAN_TEAM)
	arena = ArenaView.new()
	add_child(arena)
	arena.build(rink, home, away)
	benches = BenchView.new()
	add_child(benches)
	benches.build(rink, [home, away])
	roof = RoofView.new()
	add_child(roof)
	roof.build(rink, home, away)
	roof.show_board(false)
	add_child(ArenaLight.new())

	_aim_marker = Materials.add(self, Materials.sphere(0.09), Materials.marker(Color(0.0, 0.85, 0.35, 0.9)))
	(_aim_marker.material_override as StandardMaterial3D).no_depth_test = true
	_aim_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
