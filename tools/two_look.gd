extends Node
## Two people at one PC in the real game, with two made-up controllers: against each other and
## together. Says what went wrong, and saves pictures.
## Run: godot --path . --windowed --resolution 1280x720 res://tools/two_look.tscn

var _main: Main
var _failed: int = 0


func _ready() -> void:
	GameSettings.keep_file = true
	RenderingServer.render_loop_enabled = false
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	_main.light.set_quality(0)
	AudioServer.set_bus_mute(0, true)
	_play.call_deferred()


func _check(ok: bool, words: String) -> void:
	print("ok    " if ok else "FAIL  ", words)
	_failed += int(not ok)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _axis(device: int, which: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = which
	e.axis_value = value
	Input.parse_input_event(e)


func _button(device: int, which: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = device
		e.button_index = which
		e.pressed = down
		Input.parse_input_event(e)
		await _ticks(2)


func _picture(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://screenshots/two_%s.png" % title)
	RenderingServer.render_loop_enabled = false


func _open_up(sharing: GameSettings.Sharing, first: int) -> void:
	_main.settings.sharing = sharing
	_main.start(false, false, sharing)
	_main._keys.only = first
	_main._second_keys.only = 1
	_main.seat.gone = false
	_main._second.seat.gone = false
	_main._name_for_two()
	_main._tell_who = true


func _face(at: PackedVector2Array, who: int) -> void:
	_main.sim._set_faceoff(Vector2.ZERO)
	_main.sim.phase = MatchSim.Phase.PLAY
	_main.sim.arrange(at, who)
	_main.seat.skater = 0
	_main._second.seat.skater = 3 if _main._second.seat.team == 1 else 1
	_main._remember()


func _play() -> void:
	await _ticks(5)
	_main.menu._open_teams()
	_main.settings.sharing = GameSettings.Sharing.VERSUS
	_main.menu._teams.refresh()
	await _picture("teams")
	_main.menu._show(Menu.Page.MATCH)
	_main.menu._match_list.open(0)
	await _ticks(20)
	await _picture("settings")
	_open_up(GameSettings.Sharing.VERSUS, 0)
	var sim: MatchSim = _main.sim
	await _ticks(100)
	await _picture("faceoff")
	var way: float = MatchSim.attack_dir(0)
	for turned: bool in [false, true]:
		if turned:
			sim.period = 2
			_main._turn_view()
		_check(_main._attack_dir() == (-way if turned else way), "the picture is turned: %s" % turned)
		for scorer: int in 2:
			var end: float = way if scorer == 0 else -way
			var spots := PackedVector2Array([Vector2(3, 13 * end), Vector2(-8, 11 * end), Vector2(9, 9 * end), Vector2(-4, 6 * end), Vector2(8, 2 * end), Vector2(-9, 0)])
			if scorer == 1:
				spots = PackedVector2Array([Vector2(-4, 6 * end), Vector2(8, 2 * end), Vector2(-9, 0), Vector2(3, 13 * end), Vector2(-8, 11 * end), Vector2(9, 9 * end)])
			_face(spots, scorer * 3)
			var x: float = sim.skaters[scorer * 3].pos.x
			var other: float = sim.skaters[3 - scorer * 3].pos.x
			_axis(scorer, JOY_AXIS_LEFT_X, 1.0)
			_axis(scorer, JOY_AXIS_RIGHT_Y, 1.0)
			_axis(1 - scorer, JOY_AXIS_LEFT_X, -1.0)
			await _ticks(22)
			_check((sim.skaters[scorer * 3].pos.x - x) * -_main._attack_dir() > 0.2, "%d: right on the stick is right on the screen" % scorer)
			_check((sim.skaters[3 - scorer * 3].pos.x - other) * -_main._attack_dir() < -0.2, "%d: and the other one goes left" % scorer)
			_check(sim.skaters[scorer * 3].windup > 0.2, "%d winds up" % scorer)
			var mark: Vector3 = (_main._you if scorer == 0 else _main._second).net_point(_main._attack_dir())
			_check(mark.x * -_main._attack_dir() > 0.3 and signf(mark.z) == end, "%d aims at the right corner of the right net" % scorer)
			await _picture("shot_%d%s" % [scorer, "_turned" if turned else ""])
			_axis(scorer, JOY_AXIS_RIGHT_Y, -1.0)
			var shot: bool = false
			for i: int in 20:
				await _ticks(1)
				for e: SimEvent in sim.events:
					shot = shot or e.type == SimEvent.SHOT and e.skater == scorer * 3
			_check(shot, "%d shoots" % scorer)
			for device: int in 2:
				for axis: JoyAxis in [JOY_AXIS_RIGHT_Y, JOY_AXIS_LEFT_X]:
					_axis(device, axis, 0.0)
			await _ticks(3)
	await _button(1, JOY_BUTTON_START)
	_check(_main.menu.visible, "the second one can pause")
	await _button(1, JOY_BUTTON_B)
	_check(not _main.menu.visible, "and go on")
	# A goal for the second one asks him.
	_face(PackedVector2Array([Vector2(-4, 6), Vector2(8, 2), Vector2(-9, 0), Vector2(3, -13), Vector2(-8, 11), Vector2(9, 9)]), PuckState.NOBODY)
	sim.puck.last_touch = 3
	sim.puck.pos = Vector3(0.3, 0.3, -way * (sim.rink.goal_line_z() + 0.4))
	sim._score_goal(int(-way))
	_main._tell_everyone(sim.events.duplicate())
	_check(_main.hud.asks_celly() and sim.star == 3, "he is asked for a celly")
	await _ticks(8)
	await _picture("celly")
	await _button(0, JOY_BUTTON_DPAD_UP)
	_check(sim.celly == 0, "the first one cannot pick it")
	await _button(1, JOY_BUTTON_DPAD_UP)
	await _ticks(2)
	_check(sim.celly == _main.settings.cellies[1], "the second one can: %d" % sim.celly)
	_open_up(GameSettings.Sharing.COOP, LocalInput.KEYS)
	sim = _main.sim
	await _ticks(20)
	_face(PackedVector2Array([Vector2(3, 0), Vector2(-8, 6 * way), Vector2(9, 9 * way), Vector2(0, 18 * way), Vector2(9, 16 * way), Vector2(-9, 15 * way)]), 1)
	_axis(1, JOY_AXIS_LEFT_X, 1.0)
	await _ticks(12)
	await _picture("coop")
	_axis(1, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _ticks(4)
	_axis(1, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _ticks(6)
	_check(_main.seat.skater != _main._second.seat.skater, "still two men")
	_axis(1, JOY_AXIS_LEFT_X, 0.0)
	# His controller goes. A real one that is plugged in would take its place.
	_main._second_keys.only = 7
	_main._on_pads_changed()
	print("Real controllers: %s" % [Main._pads()])
	_check(_main._second.seat.gone == Main._pads().is_empty() and _main.menu.visible == Main._pads().is_empty(), "without a controller it pauses, and the computer has his man")
	_main._resume()
	await _ticks(10)
	await _picture("lost")
	_main.start(false)
	_check(_main._second == null and _main._keys.only == LocalInput.ANY and not _main.hud._second_marker.visible, "a game alone is as before")
	await _ticks(10)
	await _picture("alone")
	# A helmet through a replay, as Main does it.
	var view: SkaterView = _main._skater_views[3]
	view._lose_helmet(Vector3(3, 2, 1))
	await _ticks(90)
	var spot: Vector3 = view._helmet.global_position
	view.set_helmet_aside()
	_main._clear_views()
	_check(not view.is_bare(), "in the replay he still has his helmet")
	_main._clear_views()
	view.bring_helmet_back()
	_check(view.is_bare() and view._helmet.visible and view._helmet.global_position.distance_to(spot) < 0.15, "after it the helmet lies where it was")
	await _ticks(10)
	await _picture("helmet")
	_main.sim._set_faceoff(Vector2.ZERO)
	_main._tell_everyone(_main.sim.events.duplicate())
	_check(not view.is_bare(), "at the faceoff it is on his head")
	print("%d wrong" % _failed)
	get_tree().quit()
