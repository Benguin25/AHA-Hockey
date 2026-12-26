extends "res://tools/smash_look.gd"
## Film strip of a fight as the player sees it: the question, the walk up, the
## punches and the end, or with "end" only the knockout. draw.sh res://tools/fight_look.tscn [end]


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.light.set_quality(0)
	for node: Node in _main.arena.find_children("*", "MultiMeshInstance3D", true, false):
		(node as Node3D).visible = false
	var sim: MatchSim = _main.sim
	var ai: AiTuning = sim.ai.duplicate() as AiTuning
	ai.fight_will = 1.0
	sim.ai = ai
	_main._cut_to(CameraShots.Show.NONE)
	_idle.clear()
	_idle.resize(sim.skaters.size())
	while sim.phase != MatchSim.Phase.PLAY:
		_tick()
	sim.tuning.fight_offer_chance = 1.0
	Fight.anger(sim, sim.skaters[0], sim.skaters[3])
	sim.blow(1.5, Vector2.ZERO)
	_main.seat.follow_play(sim)
	_main._tell_everyone(sim.events.duplicate())
	var strip: Image = Image.create(CELL.x * COLUMNS, CELL.x * 9 / 16 * 6, false, Image.FORMAT_RGB8)
	var made: int = 0
	var ticks: int = 0
	var next: int = 20
	var last: String = ""
	var only_end: bool = "end" in OS.get_cmdline_user_args()
	while made < 24 and ticks < 60 * 60 and sim.phase != MatchSim.Phase.FACEOFF:
		_tick()
		_main._process(MatchSim.DT)
		ticks += 1
		if only_end and sim.phase != MatchSim.Phase.DEAD or (only_end and sim.fight != null):
			continue
		var word: String = ""
		if sim.fight != null and sim.fight.stage == Fight.Stage.FIGHT:
			for m: Fight.Man in sim.fight.men:
				if m.landed and m.act != Fight.Act.NONE and m.clock < 0.27 or m.held_left > 0.9:
					word = "%d %d" % [m.id, m.act]
		if ticks >= next or (sim.fight == null and next > ticks + 16) or (word != "" and word != last and made < 14):
			next = ticks + (55 if sim.phase != MatchSim.Phase.DEAD or sim.fight != null else 16)
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			var picture: Image = get_viewport().get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			if made == 8:
				picture.save_png(_out + "fight_big.png")
			picture.resize(CELL.x, CELL.x * 9 / 16)
			strip.blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), Vector2i(made % COLUMNS * CELL.x, made / COLUMNS * CELL.x * 9 / 16))
			RenderingServer.render_loop_enabled = false
			made += 1
		last = word
	print("ended after %.1f s, phase %d" % [ticks / 60.0, sim.phase])
	strip.save_png(_out + "fight.png")
	get_tree().quit()
