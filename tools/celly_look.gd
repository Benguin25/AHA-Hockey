extends "res://tools/smash_look.gd"
## Film strips of a goal and each celebration, through the game's own goal camera.
## Run: godot --path . --windowed --resolution 1280x720 res://tools/celly_look.tscn -- [1] to [12] [hug] [bench] [lose]


var _together: int = 0


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	AudioServer.set_bus_mute(0, true)
	_main.light.set_quality(0)
	_eye = Camera3D.new()
	add_child(_eye)
	for s: SkaterState in _main.sim.skaters:
		_idle.append(SkaterInput.new())
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for kind: int in range(1, Celly.COUNT + 1):
		if only.is_empty() or str(kind) in only:
			await _celly(kind, false)
	for i: int in 2:
		if only.is_empty() or ["hug", "bench"][i] in only:
			_together = i + 1
			await _celly(1, false)
			_together = 0
	if only.is_empty() or "lose" in only:
		await _celly(1, true)
	get_tree().quit()


func _celly(kind: int, losers: bool) -> void:
	var sim: MatchSim = _main.sim
	sim.arrange(PackedVector2Array([Vector2(3, -17), Vector2(-5, -12), Vector2(6, -8), Vector2(-3, -20), Vector2(2, -13), Vector2(-1, -10)]), PuckState.NOBODY)
	sim.skaters[0].vel = Vector2(-3, -4)
	sim.events.clear()
	_main._remember()
	sim.puck.last_touch = 0
	sim.puck.pos = Vector3(0.3, 0.3, -sim.rink.goal_line_z() - 0.4)
	sim._score_goal(-1)
	_main._tell_everyone(sim.events.duplicate())
	var strip: Image = Image.create(CELL.x * COLUMNS, CELL.x * 9 / 16 * 5, false, Image.FORMAT_RGB8)
	for i: int in 20:
		RenderingServer.render_loop_enabled = false
		for k: int in 14 if _together == 0 else 28 if _together == 2 else 20:
			_idle[0].celly = kind if i == 2 else 0
			_tick()
			if _together > 0 and sim.celly != 0 and sim.together != _together:
				sim.together = _together
				sim.dead_timer = sim.tuning.celly_show + Celly.together_time(sim, _together)
		if losers:
			var him: SkaterState = sim.skaters[3 + i / 7]
			_eye.look_at_from_position(Vector3(him.pos.x, 1.5, him.pos.y) + Vector3(him.facing_dir().x, 0.0, him.facing_dir().y) * 4.0, Vector3(him.pos.x, 0.95, him.pos.y))
			_eye.fov = 34.0
			_eye.current = true
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		var picture: Image = get_viewport().get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		if _together > 0 and i in ([9, 11, 13] if _together == 1 else [11, 13, 15]):
			picture.save_png(_out + "team_%d_%d.png" % [_together, i])
		if i == 2 and not losers:
			picture.save_png(_out + "celly_big.png")
		picture.resize(CELL.x, CELL.x * 9 / 16)
		strip.blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), Vector2i(i % COLUMNS * CELL.x, i / COLUMNS * CELL.x * 9 / 16))
	RenderingServer.render_loop_enabled = false
	_eye.current = false
	strip.save_png(_out + ("celly_lose.png" if losers else "celly_%s.png" % ["hug", "bench"][_together - 1] if _together > 0 else "celly_%d.png" % kind))
	print("celly %d, phase %d, celly %d" % [kind, sim.phase, sim.celly])
