extends "res://tools/smash_look.gd"
## Be a Ref as it looks: the pages, and a game in which he calls something.
## Run: tools/draw.sh res://tools/ref_look.tscn pages | skate | ask


func _play() -> void:
	AudioServer.set_bus_mute(0, true)
	var which: String = OS.get_cmdline_user_args()[0]
	var menu: Menu = _main.menu
	_main.settings.graphics = 1
	if which == "pages":
		GameSettings.keep_file = true
		menu._show(Menu.Page.REF)
		menu._ref_page.open(null)
		await _shoot("ref_none")
		menu._open_new_ref(false)
		await _shoot("ref_new")
		menu.ref_career = RefCareer.begin(Whistle.Style.SKATE, true, 4)
		for percent: int in [80, 90, 30, 75, 95, 60, 71, 88, 20]:
			var done := RefCareer.Done.new()
			done.clubs = menu.ref_career.job().clubs
			done.score = Vector2i(3, 2)
			done.percent = percent
			done.calls = Vector3i(percent / 10, 2, 1)
			menu.ref_career.finish(done)
		menu.open_ref()
		await _shoot("ref_career")
		get_tree().quit()
		return
	menu.ref_job.style = Whistle.Style.ASK if which == "ask" else Whistle.Style.SKATE
	menu.ref_job.clubs = Vector2i(32, 33)
	_main.start_ref_game()
	_main._skip_shot()
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	RenderingServer.render_loop_enabled = false
	var sim: MatchSim = _main.sim
	while sim.phase != MatchSim.Phase.PLAY:
		_go()
	if OS.get_cmdline_user_args().has("down"):
		sim.whistle._fall(sim, sim.active[1], Vector2(6.0, 0.0), "hit")
		_main._tell_everyone(sim.events)
		for at: int in 4:
			for i: int in [18, 20, 30, 35][at]:
				_go()
			await _shoot("ref_skate_4_down_%d" % at)
		get_tree().quit()
		return
	for i: int in 240:
		_go()
	await _shoot("ref_%s_1_play" % which)
	var guard: int = 0
	if OS.get_cmdline_user_args().has("many"):
		# Question after question: are the cards up every time?
		var asked: int = 0
		var bare: int = 0
		var long: int = 0
		while guard < 9000 and sim.phase != MatchSim.Phase.OVER:
			guard += 1
			_pick = 1 if long == 25 else 0
			_go()
			if not sim.whistle.asking:
				long = 0
				continue
			long += 1
			if long == 20:
				asked += 1
				if not _main.hud.asks_call or not _main.hud._celly.visible:
					bare += 1
					print("no cards: phase %d, clock %.1f, replay %s, menu %s, cards %s, banner %s" % [sim.phase, sim.clock, _main._replay.showing, _main.menu.visible, _main.hud.asks_call, _main.hud._banner.visible])
		print("%d questions, %d without cards" % [asked, bare])
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("end"):
		await _finish(which)
		return
	if which == "ask":
		while not sim.whistle.asking and guard < 20000:
			guard += 1
			_go()
	else:
		_blow = true
		_go()
		_blow = false
	for i: int in 20:
		_go()
	if OS.get_cmdline_user_args().has("photo"):
		# The picture on the Play screen: him, with his arm up.
		_main.hud.visible = false
		var view: OfficialView = _main.officials._views[0]
		var look: Vector3 = view.global_basis * Vector3.FORWARD
		if look.dot(Vector3(sim.whistle.body.facing_dir().x, 0.0, sim.whistle.body.facing_dir().y)) < 0.0:
			look = -look
		var eye := Camera3D.new()
		add_child(eye)
		eye.fov = 30.0
		eye.global_position = view.global_position + look * 4.6 + look.cross(Vector3.UP) * 1.6 + Vector3.UP * 1.25
		eye.look_at(view.global_position + Vector3.UP * 1.45)
		eye.make_current()
		await _shoot("ref_photo")
		get_tree().quit()
		return
	print("asking %s, cards %s, replay %s, phase %d, after %d ticks" % [sim.whistle.asking, _main.hud.asks_call, _main._replay.showing, sim.phase, guard])
	await _shoot("ref_%s_2_asked" % which)
	_pick = 1
	for i: int in 5:
		_go()
	_pick = 0
	for i: int in 110:
		_go()
	await _shoot("ref_%s_3_told" % which)
	if which == "skate":
		while sim.phase != MatchSim.Phase.PLAY:
			guard += 1
			_go()
		print("play again after %d ticks" % guard)
		sim.whistle._fall(sim, sim.active[1], Vector2(6.0, 0.0), "hit")
		_main._tell_everyone(sim.events)
		for i: int in 40:
			_go()
		await _shoot("ref_skate_4_down")
	await _finish(which)


func _finish(which: String) -> void:
	var sim: MatchSim = _main.sim
	var guard: int = 0
	sim.period = 3
	sim.score.assign([2, 1])
	sim.clock = 0.01
	sim.phase = MatchSim.Phase.PLAY
	while _main._until_result == 0.0 and guard < 40000:
		guard += 1
		_go()
	_main._open_result()
	await _shoot("ref_%s_5_result" % which)
	get_tree().quit()


var _blow: bool = false
var _pick: int = 0


func _go() -> void:
	var calls := RefInput.new()
	calls.whistle = _blow
	calls.choice = _pick
	var body: SkaterState = _main.sim.whistle.body
	if body != null:
		calls.skate.move = ((_main.sim.puck.flat_pos() + Vector2(7.0, 5.0) - body.pos) * 0.3).limit_length(1.0)
	_main._remember()
	var none: Array[SkaterInput] = []
	none.resize(_main.sim.skaters.size())
	if _main.sim.puck.carrier >= 0:
		_main.seat.skater = _main.sim.puck.carrier
	_main._step(none, calls)
	# The freeze of a big hit is in real time, and here ticks go faster than that.
	_main._thaw_at = mini(_main._thaw_at, 1)
	_main._process(MatchSim.DT)


func _shoot(called: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	for i: int in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + called + ".png")
	RenderingServer.render_loop_enabled = false
	print(called)
