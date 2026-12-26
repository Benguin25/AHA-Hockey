extends Node
## A line-up of the six men on the ice, their faces up close, and a goalie, to
## check the models. Run: godot --path . --windowed --resolution 1920x1080 res://tools/people_look.tscn -- [name]

var _main: Main
var _eye: Camera3D
var _out: String


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var title: String = words[0] if words.size() > 0 else "people"
	_out = ProjectSettings.globalize_path("res://screenshots/") + title
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	await get_tree().process_frame
	_main.start(false)
	AudioServer.set_bus_mute(0, true)
	_eye = Camera3D.new()
	add_child(_eye)
	var sim: MatchSim = _main.sim
	sim._set_faceoff(Vector2.ZERO)
	sim.phase = MatchSim.Phase.PLAY
	sim.puck.pos = Vector3(0, 0.02, 12)
	for s: SkaterState in sim.skaters:
		s.pos = Vector2(-3.0 + s.id * 1.2, 4.0)
		s.vel = Vector2.ZERO
		s.facing = (PI * 0.5) + (0.5 if s.id % 2 == 0 else -0.3)
	_main._remember()
	_main._remember()
	for frame: int in 30:
		await get_tree().process_frame
		_main.process_mode = Node.PROCESS_MODE_DISABLED if frame == 20 else _main.process_mode
	_main.hud.visible = false
	await _shoot(Vector3(0, 1.5, 10.5), Vector3(0, 0.92, 4.0), 36.0, "_line")
	for i: int in sim.skaters.size():
		var rig: PlayerRig = _main._skater_views[i]._rig
		var bone: int = rig.skeleton.find_bone("head")
		var head: Transform3D = rig.skeleton.global_transform * rig.skeleton.get_bone_global_pose(bone)
		var at: Vector3 = head * Vector3(0.0, 0.06, -0.06)
		await _shoot(at + head.basis * Vector3(0.28, 0.03, -0.80), at, 26.0, "_face_%d" % i)
	await _shoot(Vector3(1.0, 1.7, 1.2), Vector3(0.6, 1.1, 4.0), 34.0, "_back")
	var goalie: GoalieState = sim.goalies[0]
	var from: Vector2 = goalie.pos + goalie.forward().rotated(0.4) * 3.2
	await _shoot(Vector3(from.x, 1.5, from.y), Vector3(goalie.pos.x, 0.85, goalie.pos.y), 34.0, "_goalie")
	get_tree().quit()


func _shoot(from: Vector3, at: Vector3, wide: float, title: String) -> void:
	_eye.fov = wide
	_eye.look_at_from_position(from, at)
	_eye.current = true
	for frame: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + title + ".png")
