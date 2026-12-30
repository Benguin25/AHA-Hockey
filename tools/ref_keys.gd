extends "res://tools/capture.gd"
## Real key presses in a ref game: does he skate where you push, does the whistle blow, does the card count,
## and does the game end where it should? Run: godot --headless --fixed-fps 60 --path . res://tools/ref_keys.tscn


func _ready() -> void:
	GameSettings.keep_file = true
	super._ready()


func _play() -> void:
	AudioServer.set_bus_mute(0, true)
	var menu: Menu = _main.menu
	menu.ref_career = RefCareer.begin(Whistle.Style.SKATE, true, 5)
	menu.open_ref()
	menu._ref_page.accept()
	await _ticks(2)
	print("in a ref game: ", menu.ref_game, ", menu hidden: ", not menu.visible)
	var sim: MatchSim = _main.sim
	while sim.phase != MatchSim.Phase.PLAY:
		await _ticks(5)
		if _main.shots.showing != CameraShots.Show.NONE:
			_main._skip_shot()
	var from: Vector2 = sim.whistle.body.pos
	var look := Vector2.from_angle(_main.camera.ahead())
	_hit(KEY_W, true)
	await _ticks(50)
	_hit(KEY_W, false)
	var went: Vector2 = sim.whistle.body.pos - from
	print("W: %.1f m, %.0f degrees off the camera" % [went.length(), rad_to_deg(absf(look.angle_to(went)))])
	while sim.phase != MatchSim.Phase.PLAY or not sim.whistle.can_blow(sim):
		await _ticks(5)
	_mouse(true)
	await _ticks(3)
	_mouse(false)
	print("asked: ", sim.whistle.asking, ", cards: ", _main.hud.asks_call)
	await _ticks(20)
	_hit(KEY_4, true)
	await _ticks(3)
	_hit(KEY_4, false)
	await _ticks(3)
	print("answered: ", not sim.whistle.asking, ", right %d wrong %d" % [sim.whistle.right, sim.whistle.wrong])
	Engine.time_scale = 1.0
	sim.period = 3
	sim.score.assign([2, 1])
	while menu._page != Menu.Page.RESULT or not menu.visible:
		sim.clock = minf(sim.clock, 0.05)
		if _main.shots.showing != CameraShots.Show.NONE:
			_main._skip_shot()
		await _ticks(10)
	print("result: ", menu.ref_career.games.size(), " game done, ", menu.ref_career.games[0].percent, " %")
	menu._result.accept()
	await _ticks(5)
	print("back on the ref page: ", menu._page == Menu.Page.REF, ", ref game over: ", not menu.ref_game)
	menu.settings.team = 0
	_main.start(false)
	await _ticks(5)
	print("an ordinary game has no whistle: ", _main.sim.whistle == null, ", hud: ", not _main.hud.refs, ", seat: ", not _main.seat.gone)
	get_tree().quit()


func _ticks(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame


func _hit(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.physical_keycode = key
	e.pressed = down
	Input.parse_input_event(e)


func _mouse(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	Input.parse_input_event(e)
