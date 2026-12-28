extends "res://tools/capture.gd"
## Pictures of the referees, a penalty, the box, a power play, a penalty shot,
## the shootout and 5 on 5 in the real game.
## Run: godot --path . --windowed --resolution 1920x1080 res://tools/rules_look.tscn


func _play() -> void:
	# Never change what the player picked.
	var kept: Array[int] = _main.settings.rules()
	await _wait(0.5)
	await _press("PLAY", _main.menu)
	await _shot("20_teams")
	await _press("RULES", _main.menu)
	await _shot("20_rules")
	_main.menu.go_back()
	_main.settings.refs = 100
	for five: int in 2:
		var name: String = ["21_three", "22_five"][five]
		_main.settings.players = five
		_main.start(false)
		await _wait(1.0)
		await _shot(name + "_faceoff")
		await _look_at(_main.officials._now[1].pos, Vector2(1.5, 4.2), name + "_linesman")
		_until(func() -> bool: return _main.sim.phase == MatchSim.Phase.PLAY and _main.sim.clock < 225.0)
		_main.sim.ref.foul(_main.sim, "hooking", _main.sim.skaters[4 + five * 2], _main.sim.skaters[0], false)
		# Held here so the arm can be seen before the whistle goes.
		_main.process_mode = Node.PROCESS_MODE_DISABLED
		_main.sim.ref.delayed.append(Penalty.new(4 + five * 2, 1, "hooking", 36.0, false))
		for frame: int in 40:
			_main.officials.step(_main.sim)
			_main.officials.show_state(1.0, _main.sim.tuning, 1.0 / 60.0, _main._scene)
			await get_tree().process_frame
		_main.hud._show_advantage(_main.sim)
		await _shot(name + "_arm_up")
		await _look_at(_main.officials._now[0].pos, Vector2(-3.8, 1.5), name + "_referee")
		_main.sim.ref.delayed.pop_back()
		_main.process_mode = Node.PROCESS_MODE_INHERIT
		_main.sim.blow(2.8, _main.sim.rink.nearest_dot(Vector2(5, -20)), "penalty")
		_main._tell_everyone(_main.sim.events)
		await _wait(0.8)
		await _shot(name + "_penalty")
		await _wait(3.0)
		await _shot(name + "_power_play")
		await _look_at(Referee.box_spot(_main.sim, 1), Vector2(-4.5, 1.0), name + "_box")
		_main.sim.puck.pos = _main.sim.on_ice(Vector2(1, -23))
		await _wait(0.2)
		await _shot(name + "_zone")
	_main.sim._start_solo(0, false)
	_main._tell_everyone(_main.sim.events)
	await _wait(0.6)
	await _shot("23_penalty_shot")
	_main.sim.solo = null
	_main.sim.period = 4
	_main.sim._period_over = true
	_main.sim._next_try()
	_main.sim.shootout.tries = [PackedInt32Array([1, 0]), PackedInt32Array([0, 1])]
	_main._tell_everyone(_main.sim.events)
	await _wait(0.9)
	await _shot("23_shootout")
	_main.settings.players = kept[0]
	_main.settings.refs = kept[1]
	get_tree().quit()


func _until(done: Callable) -> void:
	var none: Array[SkaterInput] = []
	none.resize(_main.sim.skaters.size())
	for i: int in 20000:
		if done.call():
			return
		_main._step(none)


func _look_at(at: Vector2, from: Vector2, title: String) -> void:
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 34.0
	eye.look_at_from_position(Vector3(at.x + from.x, 1.8, at.y + from.y), Vector3(at.x, 0.95, at.y))
	eye.current = true
	_main.hud.visible = false
	await _wait(0.05)
	await _shot(title)
	_main.hud.visible = true
	_main.camera.current = true
	eye.queue_free()
