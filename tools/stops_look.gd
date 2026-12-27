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
		await _film("glass_crew", 16, 24, Vector3.INF, Vector3.ZERO)
	if only.is_empty() or "fight" in only:
		sim._set_faceoff(Vector2.ZERO)
		sim.phase = MatchSim.Phase.PLAY
		sim.offer_tick = -1
		Fight.anger(sim, sim.skaters[0], sim.skaters[3])
		await _film("fight_offer", 4, 45, Vector3.INF, Vector3.ZERO)
	if only.is_empty() or "hold" in only:
		_scatter(sim)
		GoalieHold.start(sim, sim.goalies[0])
		_main._tell_everyone(sim.events.duplicate())
		_main.seat.skater = 0
		await _film("goalie_hold", 8, 14, Vector3.INF, Vector3.ZERO)
		_idle[0].aim = Vector3(sim.skaters[1].pos.x, 0.0, sim.skaters[1].pos.y)
		_idle[0].pass_puck = true
		_tick()
		await _film("goalie_pass", 1, 8, Vector3.INF, Vector3.ZERO)
		_idle[0].pass_puck = false
		for close: Vector3 in [Vector3(2.4, 1.5, -2.6)]:
			await _film("goalie_pass_close", 8, 3, Vector3(sim.goalies[0].pos.x, 0.8, sim.goalies[0].pos.y), close)
		# The same again up close: holding it, winding up, and covering it.
		_scatter(sim)
		GoalieHold.start(sim, sim.goalies[0])
		_main._tell_everyone(sim.events.duplicate())
		var by_him := Vector3(sim.goalies[0].pos.x, 0.7, sim.goalies[0].pos.y)
		await _film("goalie_hold_close", 4, 12, by_him, Vector3(1.4, 1.0, -2.4))
		_idle[0].pass_puck = true
		await _film("goalie_wind_close", 4, 4, by_him, Vector3(1.4, 1.0, -2.4))
		_idle[0].pass_puck = false
		_scatter(sim)
		GoalieHold.start(sim, sim.goalies[0])
		for i: int in 10:
			_tick()
		sim.cover(sim.goalies[0])
		await _film("goalie_cover_close", 8, 6, by_him, Vector3(1.4, 1.0, -2.4))
	if only.is_empty() or "penalty" in only:
		_scatter(sim)
		sim.skaters[3].pos = sim.skaters[0].pos + Vector2(0.9, -0.3)
		sim._give_puck(sim.skaters[0])
		for i: int in 70:
			_tick()
		sim.config.ref_strictness = 1.0
		sim.events.clear()
		sim.ref.foul(sim, "hooking", sim.skaters[3], sim.skaters[0], true)
		_main._tell_everyone(sim.events.duplicate())
		for i: int in 40:
			_tick()
		sim.events.clear()
		sim.blow(sim.tuning.penalty_pause, Vector2(6.7, 20.0), "penalty")
		_main._tell_everyone(sim.events.duplicate())
		while not _main._is_replay_due() and sim.phase == MatchSim.Phase.DEAD:
			_tick()
		_main._start_replay()
		await _film("penalty_replay", 8, 28, Vector3.INF, Vector3.ZERO)
	get_tree().quit()


func _scatter(sim: MatchSim) -> void:
	sim.arrange(PackedVector2Array([Vector2(-6, 14), Vector2(6, 9), Vector2(0, 2), Vector2(-3, 17), Vector2(3, 6), Vector2(1, -4)]), PuckState.NOBODY)
	sim.events.clear()
	_main._remember()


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
