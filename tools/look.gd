extends Node
## Quick look at the game: plays AI hockey at full speed until the puck is where
## we want it, then lets the real game draw it and saves pictures.
## Run: godot --path . --windowed --resolution 1920x1080 res://tools/look.tscn -- <name> [shots] [end]
## end is -1 (the net we attack) or 1 (our own).

var _main: Main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var title: String = words[0] if words.size() > 0 else "look"
	var shots: int = int(words[1]) if words.size() > 1 else 3
	var end: float = float(words[2]) if words.size() > 2 else -1.0
	var out: String = ProjectSettings.globalize_path("res://screenshots/")
	DirAccess.make_dir_recursive_absolute(out)
	FileAccess.open(out + ".gdignore", FileAccess.WRITE).close()
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	await get_tree().process_frame
	_main.start(false)
	_main.sounds.process_mode = Node.PROCESS_MODE_DISABLED
	AudioServer.set_bus_mute(0, true)
	var none: Array[SkaterInput] = []
	none.resize(_main.sim.skaters.size())
	for i: int in shots:
		for tick: int in 20000:
			_main.sim.tick(none)
			_main.seat.follow_play(_main.sim)
			var puck: Vector3 = _main.sim.puck.pos
			if tick > 240 and _main.sim.phase == MatchSim.Phase.PLAY and puck.z * end > 18.0 + 2.0 * (i % 3) and _main.sim.puck.carrier >= 0:
				break
		_main.camera.setup(_main._camera_tuning, _main._attack_dir(), _main.sim.puck.flat_pos())
		for frame: int in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s%s_%d.png" % [out, title, i])
		# Close-ups of the goalie and the skater on the puck, with the game frozen.
		get_tree().paused = true
		var goalie: GoalieState = _main.sim.goalies[1 if end < 0.0 else 0]
		var skater: SkaterState = _main.sim.skaters[maxi(_main.sim.puck.carrier, 0)]
		await _close(goalie.pos, goalie.forward().rotated(0.5) * 3.6, "%s%s_%d_goalie.png" % [out, title, i])
		await _close(skater.pos, skater.facing_dir().rotated(0.7) * 4.2, "%s%s_%d_skater.png" % [out, title, i])
		get_tree().paused = false
	_main.camera.current = true
	# How fast it draws with nothing holding it back.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var started: int = Time.get_ticks_usec()
	var gpu: float = 0.0
	for frame: int in 120:
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	print("fps %.0f, gpu %.1f ms, triangles %.2f M, draw calls %d" % [120.0e6 / (Time.get_ticks_usec() - started), gpu / 120.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


func _close(at: Vector2, from: Vector2, file: String) -> void:
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 34.0
	eye.look_at_from_position(Vector3(at.x + from.x, 1.9, at.y + from.y), Vector3(at.x, 0.85, at.y))
	eye.current = true
	_main.hud.visible = false
	for frame: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
	_main.hud.visible = true
	_main.camera.current = true
	eye.queue_free()
