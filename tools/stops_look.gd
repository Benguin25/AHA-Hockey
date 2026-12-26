extends "res://tools/smash_look.gd"
## Film strips of a faceoff from the skate in to the drop, of two men putting new
## glass in, and of the question before a fight. Run it like smash_look, with
## "-- faceoff", "glass" or "fight" for only one of them.


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_eye = Camera3D.new()
	add_child(_eye)
	_eye.fov = 34.0
	_idle.clear()
	for s: SkaterState in _main.sim.skaters:
		_idle.append(SkaterInput.new())
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var sim: MatchSim = _main.sim
	if only.is_empty() or "faceoff" in only:
		for close: bool in [true, false]:
			for s: SkaterState in sim.skaters:
				s.pos = Vector2(-7.0 + s.id * 3.0, -8.0 - s.id * 2.0)
			sim._set_faceoff(sim.rink.nearest_dot(Vector2(7.0, -20.0)))
			_main._tell_everyone(sim.events.duplicate())
			await _film("faceoff_close" if close else "faceoff", 16, 9, Vector3(sim.faceoff_spot.x, 0.7, sim.faceoff_spot.y) if close else Vector3.INF, Vector3(-1.6, 1.5, 4.6))
	if only.is_empty() or "glass" in only:
		sim.phase = MatchSim.Phase.PLAY
		sim.events.clear()
		Smash._break_glass(sim, Vector2(sim.rink.half_width() - 0.5, -9.0), 9.0, 3)
		_main._tell_everyone(sim.events.duplicate())
		_main._replay.best = null
		sim.blow(0.6, Vector2.ZERO, "glass")
		await _film("glass_crew", 16, 14, Vector3.INF, Vector3.ZERO)
	if only.is_empty() or "fight" in only:
		sim._set_faceoff(Vector2.ZERO)
		sim.phase = MatchSim.Phase.PLAY
		sim.offer_tick = -1
		Fight.anger(sim, sim.skaters[0], sim.skaters[3])
		await _film("fight_offer", 4, 45, Vector3.INF, Vector3.ZERO)
	get_tree().quit()


## Pictures some ticks apart, through the game's own camera or one of ours.
func _film(title: String, count: int, gap: int, at: Vector3, from: Vector3) -> void:
	var size := Vector2i(640, 360)
	var strip: Image = Image.create(size.x * COLUMNS, size.y * ceili(float(count) / COLUMNS), false, Image.FORMAT_RGB8)
	_main.hud.visible = not at.is_finite()
	for i: int in count:
		RenderingServer.render_loop_enabled = false
		for k: int in gap:
			_tick()
		if at.is_finite():
			_eye.look_at_from_position(at + from, at)
			_eye.current = true
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		var picture: Image = get_viewport().get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(size.x, size.y)
		strip.blit_rect(picture, Rect2i(Vector2i.ZERO, size), Vector2i(i % COLUMNS * size.x, i / COLUMNS * size.y))
	if at.is_finite():
		_eye.current = false
		_main.camera.current = true
	strip.save_png(_out + title + ".png")
	print(title)
