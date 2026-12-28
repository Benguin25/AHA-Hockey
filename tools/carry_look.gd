extends "res://tools/smash_look.gd"
## Film strips of a knockout and of men who are taken off the ice.
## Run it like smash_look, with "-- knockout", "stretcher", "dropped", "walk" or "stumble" for only one.

const SIZE := Vector2i(480, 400)


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.light.set_quality(0)
	for node: Node in _main.arena.find_children("*", "MultiMeshInstance3D", true, false):
		(node as Node3D).visible = node is GlassShards
	for s: SkaterState in _main.sim.skaters:
		_idle.append(SkaterInput.new())
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var sim: MatchSim = _main.sim
	if only.is_empty() or "knockout" in only:
		_place(Vector2(2, -6))
		sim.fight = Fight.new(0, 3)
		sim.fight._square_off(sim)
		for i: int in 100:
			_tick()
		sim.fight.men[1].health = 0.01
		_idle[0].shoot = true
		for i: int in 40:
			_tick()
			if sim.fight == null:
				break
		await _film("knockout", 16, 9)
	for name: String in ["stretcher", "dropped", "walk", "stumble"]:
		if not only.is_empty() and name not in only:
			continue
		_place(Vector2(9, 12))
		var man: SkaterState = sim.skaters[3]
		man.hurt = true
		man.down = true
		sim.tuning.injury_stretcher = 1.0 if name in ["stretcher", "dropped"] else 0.0
		sim.tuning.carry_drop_chance = 1.0 if name in ["dropped", "stumble"] else 0.0
		sim.tuning.carry_thumb_chance = 1.0
		sim.events.clear()
		sim.blow(0.05, Vector2.ZERO, "injury")
		_main._tell_everyone(sim.events.duplicate())
		await _film("carry_" + name, 20, 18)
	get_tree().quit()


func _place(at: Vector2) -> void:
	var sim: MatchSim = _main.sim
	sim._set_faceoff(Vector2.ZERO)
	_main._tell_everyone(sim.events.duplicate())
	sim.arrange(PackedVector2Array([at - Vector2(1, 0), Vector2(6, 9), Vector2(0, 2), at, Vector2(3, 6), Vector2(1, -4)]), PuckState.NOBODY)
	sim.phase = MatchSim.Phase.PLAY
	sim.events.clear()
	_main._remember()
	_main._replay.best = null


func _film(title: String, count: int, gap: int) -> void:
	var strip: Image = Image.create(SIZE.x * COLUMNS, SIZE.y * ceili(float(count) / COLUMNS), false, Image.FORMAT_RGB8)
	for i: int in count:
		RenderingServer.render_loop_enabled = false
		for k: int in (1 if i == 0 else gap):
			_tick()
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		var picture: Image = get_viewport().get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(SIZE.y * 16 / 9, SIZE.y)
		strip.blit_rect(picture, Rect2i(Vector2i((picture.get_width() - SIZE.x) / 2, 0), SIZE), Vector2i(i % COLUMNS * SIZE.x, i / COLUMNS * SIZE.y))
	strip.save_png(_out + title + ".png")
	print(title)
