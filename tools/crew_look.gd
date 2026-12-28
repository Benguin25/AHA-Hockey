extends "res://tools/smash_look.gd"
## A film strip of two men putting new glass in, from the game's own camera and from up close.
## Run it like smash_look. "-- turned" is how a friend in versus sees it.


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false)
	if "turned" in OS.get_cmdline_user_args():
		_main._open_match(_main._new_sim(_main.sim.config, _main.sim.levels, _main.sim.tuning, _main.sim.rink.seen_from_behind()), false, false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.light.set_quality(0)
	for node: Node in _main.arena.find_children("*", "MultiMeshInstance3D", true, false):
		(node as Node3D).visible = node is GlassShards
	_eye = Camera3D.new()
	add_child(_eye)
	_eye.fov = 30.0
	_main.hud.visible = false
	for s: SkaterState in _main.sim.skaters:
		_idle.append(SkaterInput.new())
	var sim: MatchSim = _main.sim
	var spots: Dictionary[String, Vector2] = {"side": Vector2(sim.rink.box_x(-0.5), -5.0), "end": Vector2(3.0, sim.rink.half_length() - 0.5)}
	for name: String in spots:
		if not OS.get_cmdline_user_args().is_empty() and "turned" not in OS.get_cmdline_user_args() and name not in OS.get_cmdline_user_args():
			continue
		for own: bool in ([true, false] as Array[bool]):
			await _film_crew(name + ("" if own else "_close"), spots[name], own)
	get_tree().quit()


func _film_crew(title: String, at: Vector2, own: bool) -> void:
	var sim: MatchSim = _main.sim
	_main.arena.mend_glass()
	_main._crew.stop()
	sim.phase = MatchSim.Phase.PLAY
	sim.events.clear()
	Smash._break_glass(sim, at, 9.0, 3)
	_main._tell_everyone(sim.events.duplicate())
	_main._replay.best = null
	sim.blow(0.05, Vector2.ZERO, "glass")
	var size := Vector2i(480, 400)
	var count: int = 16
	var strip: Image = Image.create(size.x * COLUMNS, size.y * 4, false, Image.FORMAT_RGB8)
	var ticks: int = int(sim.tuning.glass_fix_time * 60.0 / count)
	for i: int in count:
		RenderingServer.render_loop_enabled = false
		for k: int in ticks:
			_tick()
		if not own:
			var hole: Array[Vector3] = [_main._crew._hole, _main._crew._into]
			var along: Vector3 = hole[1].cross(Vector3.UP)
			_eye.look_at_from_position(hole[0] + hole[1] * 2.6 + along * 3.9 + Vector3.UP * 2.0, hole[0] + hole[1] * 0.5 + Vector3.UP * 1.25)
			_eye.current = true
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		var picture: Image = get_viewport().get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(size.y * 16 / 9, size.y)
		strip.blit_rect(picture, Rect2i(Vector2i((picture.get_width() - size.x) / 2, 0), size), Vector2i(i % COLUMNS * size.x, i / COLUMNS * size.y))
	_eye.current = false
	strip.save_png(_out + "crew_%s.png" % title)
	print(title)
