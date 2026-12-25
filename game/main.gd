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
var start_screen: StartScreen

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
var _mouse_free: bool = false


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
	start_screen = StartScreen.new()
	add_child(start_screen)
	start_screen.build()
	start_screen.chosen.connect(start)
	start("pro")
	start_screen.show_title("ARCADE HOCKEY")
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	_update_mouse()


## Starts a new match: "rookie", "pro", "all_star" or "practice". The level is
## the opponents'. Your own team always plays at Pro.
func start(mode: String) -> void:
	var practice: bool = mode == "practice"
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var theirs: AiLevel = pro if practice else load("res://tuning/ai_%s.tres" % mode) as AiLevel
	var levels: Array[AiLevel] = [pro, theirs]
	var config: MatchConfig = load("res://tuning/%s.tres" % ("practice" if practice else "match")) as MatchConfig
	sim = MatchSim.new(_rink, _sim_tuning, config, int(Time.get_unix_time_from_system()), levels,
		load("res://tuning/ai.tres") as AiTuning)
	stats = MatchStats.new()
	seat = HumanSeat.new(HUMAN_TEAM, sim.centre_of(HUMAN_TEAM).id)
	_build_players()
	camera.setup(_camera_tuning, _attack_dir(), sim.skaters[seat.skater].pos)
	hud.new_match(theirs.title, practice)
	start_screen.visible = false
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
		view.build(s.team)
		_skater_views.append(view)
		_before_skaters.append(SkaterState.new())
	for g: GoalieState in sim.goalies:
		var view := GoalieView.new()
		_players.add_child(view)
		view.build(g.team, _sim_tuning)
		_goalie_views.append(view)
	_puck_view = PuckView.new()
	_players.add_child(_puck_view)
	_puck_view.build(_sim_tuning)
	_remember()


func _physics_process(_delta: float) -> void:
	if start_screen.visible:
		_input.take_switch()
		return
	_remember()
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	if _input.take_switch():
		seat.switch_player(sim)
	inputs[seat.skater] = _input.read(_aim_point(), _attack_dir())
	if sim.config.periods > 0:
		inputs[seat.skater].call_puck = false
	seat.assist(inputs[seat.skater], sim)
	sim.tick(inputs)
	seat.follow_play(sim)
	stats.update(sim)
	for e: SimEvent in sim.events:
		hud.on_event(e, sim)
		if e.type == SimEvent.GAME_END:
			start_screen.show_title(_result())
			_update_mouse()
		if e.type == SimEvent.FACEOFF_SET:
			# Players are placed, not skated, to the dot.
			_remember()
		if e.type == SimEvent.PUCK_RESET:
			# Do not draw the puck sliding across the rink to its new spot.
			_before_puck.copy_from(sim.puck)


func _process(delta: float) -> void:
	var blend: float = Engine.get_physics_interpolation_fraction()
	for i: int in _skater_views.size():
		_skater_views[i].show_state(_before_skaters[i], sim.skaters[i], blend, _sim_tuning, delta)
	_mark_skaters()
	for i: int in _goalie_views.size():
		_goalie_views[i].show_state(sim.goalies[i], _sim_tuning)
	_puck_view.show_state(_before_puck, sim.puck, blend)
	var me: SkaterState = sim.skaters[seat.skater]
	camera.follow(_before_puck.pos.lerp(sim.puck.pos, blend), sim.puck.vel,
		_before_skaters[seat.skater].pos.lerp(me.pos, blend), delta)
	hud.show_state(me, sim, stats, delta)
	_aim_marker.position = _aim_point() + Vector3(0, 0.03, 0)


func _result() -> String:
	var ours: int = sim.score[HUMAN_TEAM]
	var theirs: int = sim.score[1 - HUMAN_TEAM]
	var word: String = "YOU WIN" if ours > theirs else "YOU LOSE" if ours < theirs else "TIE GAME"
	return "%s  %d - %d" % [word, ours, theirs]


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
	elif event.is_action_pressed(&"new_game"):
		start_screen.show_title("PAUSED" if not start_screen.visible else "ARCADE HOCKEY")
		_update_mouse()
	elif event.is_action_pressed(&"resume"):
		start_screen.visible = sim.phase == MatchSim.Phase.OVER
		_update_mouse()
	elif event.is_action_pressed(&"free_mouse"):
		_mouse_free = not _mouse_free
		_update_mouse()
	elif event.is_action_pressed(&"fullscreen"):
		var full: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_MAXIMIZED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif event is InputEventMouseButton and _mouse_free:
		_mouse_free = false
		_update_mouse()


## Keep the cursor in the window while playing, so a click never lands on
## another screen.
func _update_mouse() -> void:
	var held: bool = not _mouse_free and not panel.visible and not start_screen.visible
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if held else Input.MOUSE_MODE_VISIBLE


func _attack_dir() -> float:
	return MatchSim.attack_dir(HUMAN_TEAM)


func _aim_point() -> Vector3:
	return Aiming.world_point(camera, _input.cursor,
		sim.skaters[seat.skater].pos, _attack_dir(), sim.rink, _camera_tuning)


func _remember() -> void:
	for i: int in sim.skaters.size():
		_before_skaters[i].copy_from(sim.skaters[i])
	_before_puck.copy_from(sim.puck)


func _build_world(rink: RinkSpec) -> void:
	var rink_view := RinkView.new()
	add_child(rink_view)
	rink_view.build(rink)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-70, 25, 0)
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.03, 0.04, 0.07)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.80, 0.86, 1.0)
	environment.ambient_light_energy = 0.45
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	_aim_marker = Materials.add(self, Materials.sphere(0.09), Materials.marker(Color(0.0, 0.85, 0.35, 0.9)))
	(_aim_marker.material_override as StandardMaterial3D).no_depth_test = true
	_aim_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
