extends "res://tools/smash_look.gd"
## Film strips of the replays as the player sees them: "goal" from a real AI game,
## "glass" from a staged hit. draw.sh res://tools/replay_look.tscn goal


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.light.set_quality(0)
	for node: Node in _main.arena.find_children("*", "MultiMeshInstance3D", true, false):
		(node as Node3D).visible = node is GlassShards
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for title: String in ["goal", "glass"]:
		if only.is_empty() or title in only:
			await _film(title)
	get_tree().quit()


func _film(title: String) -> void:
	var sim: MatchSim = _main.sim
	_idle.clear()
	_idle.resize(sim.skaters.size())
	if title == "glass":
		for i: int in _idle.size():
			_idle[i] = SkaterInput.new()
		var places := PackedVector2Array()
		for s: SkaterState in sim.skaters:
			places.append(Vector2(-6.0 + s.id * 2.4, 4.0))
		sim.arrange(places, PuckState.NOBODY)
		sim.tuning.over_chance = 1.0
		sim.tuning.glass_break_chance = 1.0
		var victim: SkaterState = sim.skaters[3]
		victim.pos = Vector2(sim.rink.half_width() - 3.0, -14.0)
		victim.vel = Vector2(3, -5)
		victim.facing = victim.vel.angle()
		sim.skaters[0].pos = victim.pos - Vector2(7, 2)
		sim.skaters[0].vel = Vector2(9, 1)
		for i: int in 32:
			_tick()
		Contact._hit(sim, sim.skaters[0], victim, 13.5)
		_main._tell_everyone(sim.events.duplicate())
	for i: int in 60 * 400:
		if _main._is_replay_due():
			break
		_tick()
	print("%s: %s, score %s" % [title, _main._replay.best.kind if _main._replay.best != null else &"nothing", sim.score])
	_main._start_replay()
	var strip: Image = Image.create(CELL.x * COLUMNS, CELL.y * 4, false, Image.FORMAT_RGB8)
	var gap: float = 0.32
	var i: int = 0
	var time: float = 0.0
	while _main._replay.showing:
		for k: int in int(gap * 60.0):
			if _main._replay.showing:
				_main._process(MatchSim.DT)
				time += MatchSim.DT
		if i < 16 and _main._replay.showing:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			var picture: Image = get_viewport().get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			picture.resize(CELL.x, CELL.x * 9 / 16)
			strip.blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), Vector2i(i % COLUMNS * CELL.x, i / COLUMNS * CELL.x * 9 / 16))
			RenderingServer.render_loop_enabled = false
		i += 1
	print("lasted %.1f s" % time)
	strip.save_png(_out + "replay_%s.png" % title)
