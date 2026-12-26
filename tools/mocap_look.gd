extends "res://tools/smash_look.gd"
## Films captured movements on our players next to today's animation, as numbered
## pictures in screenshots/mocap_*/. Needs the files in assets/private/mixamo (ASSETS.md).
## Run: godot --path . --windowed --resolution 1280x720 res://tools/mocap_look.tscn -- [celly] [fight] [fight_now]

const FOLDER: String = "res://assets/private/mixamo/"


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	AudioServer.set_bus_mute(0, true)
	_eye = Camera3D.new()
	add_child(_eye)
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for title: String in ["celly", "fight", "fight_now"]:
		if only.is_empty() or title in only:
			await call("_" + title)
	get_tree().quit()


func _set_up(spots: Array[Vector2], facing: Array[float]) -> void:
	var sim: MatchSim = _main.sim
	_idle.clear()
	var places := PackedVector2Array()
	for s: SkaterState in sim.skaters:
		_idle.append(SkaterInput.new())
		places.append(spots[s.id] if s.id < spots.size() else Vector2(-6.0 + s.id * 2.4, 24.0))
	sim.arrange(places, PuckState.NOBODY)
	sim.puck.pos = Vector3(0, 0.02, 22)
	for i: int in facing.size():
		sim.skaters[i].facing = facing[i]
		sim.skaters[i].vel = Vector2.ZERO
	_main.hud.visible = false
	for i: int in 20:
		_still(facing)


func _still(facing: Array[float]) -> void:
	for i: int in facing.size():
		_main.sim.skaters[i].facing = facing[i]
		_main.sim.skaters[i].vel = Vector2.ZERO
	_tick()


## Left: the celebration in the game today. Right: the captured one, stick in his top hand.
func _celly() -> void:
	var facing: Array[float] = [PI * 0.5, PI * 0.5]
	_set_up([Vector2(-0.95, -6), Vector2(0.95, -6)], facing)
	var clip := MocapClip.new(FOLDER + "Victory.fbx", self)
	print("Victory %.2f s" % clip.length)
	_main._skater_views[0].celebrate(true, 0)
	_eye.fov = 30.0
	_eye.look_at_from_position(Vector3(0, 1.5, -0.6), Vector3(0, 1.35, -6))
	for frame: int in int(clip.length * 30.0):
		_still(facing)
		_still(facing)
		var view: SkaterView = _main._skater_views[1]
		clip.pose(view._rig, frame / 30.0)
		_hold_stick(view)
		await _keep("celly", frame)


## Both men throw the captured combination, half a turn apart.
func _fight() -> void:
	var facing: Array[float] = [0.0, 0.0, 0.0, PI]
	_set_up([Vector2(-0.5, -6), Vector2(-6, 24), Vector2(6, 24), Vector2(0.5, -6)], facing)
	var clip := MocapClip.new(FOLDER + "Combo Punch.fbx", self)
	print("Combo Punch %.2f s" % clip.length)
	_eye.fov = 38.0
	_eye.look_at_from_position(Vector3(0.6, 1.55, -2.6), Vector3(0, 1.12, -6))
	for i: int in 2:
		_main._skater_views[i * 3]._bare_hands(true)
	for frame: int in int(clip.length * 2.0 * 30.0):
		_still(facing)
		_still(facing)
		for i: int in 2:
			var view: SkaterView = _main._skater_views[i * 3]
			view._bare_hands(true)
			clip.pose(view._rig, fmod(frame / 30.0 + i * clip.length * 0.5, clip.length))
			view._shaft.global_transform = view._dropped[0]
			view._blade.global_transform = view._dropped[1]
		await _keep("fight", frame)
	for i: int in 2:
		_main._skater_views[i * 3]._bare_hands(false)


## A real fight between two computer players, as it looks in the game today.
func _fight_now() -> void:
	var sim: MatchSim = _main.sim
	var ai: AiTuning = sim.ai.duplicate() as AiTuning
	ai.fight_will = 1.0
	sim.ai = ai
	_set_up([Vector2(-1.5, -6), Vector2(4, 0), Vector2(-4, 0), Vector2(1.5, -6)], [])
	_idle.clear()
	_idle.resize(sim.skaters.size())
	sim.phase = MatchSim.Phase.PLAY
	sim.offer_tick = -1
	Fight.anger(sim, sim.skaters[0], sim.skaters[3])
	var ticks: int = 0
	while (sim.fight == null or sim.fight.stage != Fight.Stage.FIGHT) and ticks < 1200:
		_tick()
		ticks += 1
	print("fight started after %d ticks: %s" % [ticks, sim.fight != null])
	for frame: int in 180:
		_tick()
		_tick()
		if sim.fight == null:
			break
		var a: Vector2 = sim.skaters[sim.fight.men[0].id].pos
		var b: Vector2 = sim.skaters[sim.fight.men[1].id].pos
		var middle: Vector2 = (a + b) * 0.5
		var out: Vector2 = middle + (b - a).normalized().orthogonal() * 3.4
		_eye.fov = 38.0
		_eye.look_at_from_position(Vector3(out.x, 1.55, out.y), Vector3(middle.x, 1.12, middle.y))
		await _keep("fight_now", frame)


## The stick runs through his closed top glove.
func _hold_stick(view: SkaterView) -> void:
	var rig: PlayerRig = view._rig
	var frame: Basis = PlayerRig._hand_frame(rig.rest[&"hand_L"] - rig.rest[&"forearm_L"], Vector3(0.25, 0.45, -1.0), -1.0)
	var hand: Transform3D = Transform3D(rig.pose_of(&"hand_L"), rig.place_of(&"hand_L")) * Transform3D(frame, Vector3.ZERO)
	var up: Vector3 = -hand.basis.x.normalized()
	var start: Vector3 = hand * PlayerRig.GRIP - up * (SkaterView.SHAFT_LENGTH - 0.12)
	var side: Vector3 = hand.basis.y.normalized()
	view._shaft.transform = Transform3D(Basis(side, up, side.cross(up)).scaled_local(Vector3(1, SkaterView.SHAFT_LENGTH, 1)), start)
	# The blade sits on the end of it, the way SkaterView._bend_arms joins them.
	var toe: Vector3 = (side.cross(up) - up).normalized()
	var blade := Basis(side, side.cross(toe), -toe)
	view._blade.transform = Transform3D(blade, start - blade * Vector3(0, 0.135, 0.09))


func _keep(title: String, frame: int) -> void:
	var folder: String = _out + "mocap_" + title
	DirAccess.make_dir_recursive_absolute(folder)
	_eye.current = true
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%03d.jpg" % [folder, frame], 0.93)
	RenderingServer.render_loop_enabled = false
