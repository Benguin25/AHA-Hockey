extends "res://tools/smash_look.gd"
## The other modes as they look in play: modes_1 to modes_4 for one of them, and the page to pick them from.
## Run: tools/draw.sh res://tools/modes_look.tscn 1|2|3|4 (GameSettings.Kind), or menu


func _play() -> void:
	AudioServer.set_bus_mute(0, true)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var which: String = args[0] if not args.is_empty() else "3"
	if which == "menu":
		_main.menu._show(Menu.Page.KINDS)
		_main.menu._kinds.open(GameSettings.Kind.POND)
		await _shoot("kinds")
		_main.settings.kind = GameSettings.Kind.POND
		_main.menu._show(Menu.Page.MATCH)
		_main.menu._match_list.open()
		await _shoot("kind_list")
		get_tree().quit()
		return
	_main.settings.kind = int(which) as GameSettings.Kind
	_main.settings.graphics = 1
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	var sim: MatchSim = _main.sim
	_idle.clear()
	_idle.resize(sim.skaters.size())
	RenderingServer.render_loop_enabled = false
	if which == "2":
		# Somebody sits here, so he is asked who goes.
		for i: int in _idle.size():
			if sim.skaters[i].team == _main.seat.team:
				_idle[i] = SkaterInput.new()
		while not (ShooterPick.is_open(sim) and sim.shootout.next_team() == _main.seat.team):
			_step()
		for i: int in 60:
			_step()
		await _shoot("modes_2_pick")
	for at: int in 4:
		for i: int in [40, 260, 200, 500][at]:
			_step()
		await _shoot("modes_%s_%d" % [which, at])
	get_tree().quit()


func _shoot(called: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i: int in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + called + ".png")
	RenderingServer.render_loop_enabled = false
	print(called)


func _step() -> void:
	_tick()
	_main._process(MatchSim.DT)
