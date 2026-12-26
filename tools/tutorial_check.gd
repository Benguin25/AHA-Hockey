extends "res://tools/capture.gd"
## Plays the tutorial in the real game with fake keys and mouse, and saves
## pictures to screenshots/. Run: godot --path . --windowed --resolution 1920x1080 res://tools/tutorial_check.tscn

var _passed: Array[String] = []


func _play() -> void:
	await _wait(0.5)
	await _shot("30_menu")
	await _press("TUTORIAL", _main.menu)
	await _wait(0.3)
	var t: Tutorial = _main.lessons
	t.lesson_done.connect(func() -> void: _passed.append(t.lesson().title))
	for i: int in t.plan.lessons.size():
		await _wait(0.5)
		await _shot("31_%02d_%s" % [i + 1, t.lesson().goal])
		if t.lesson().goal == &"one_timer":
			_point_at_mate()
			await _wait(0.1)
			await _tap_mouse(MOUSE_BUTTON_RIGHT)
			await _wait(1.2)
			await _shot("32_too_late")
			_tap(KEY_R)
			await _wait(0.4)
		await _do(t.lesson().goal)
		_hold([])
		await _wait(0.25)
		# Saving a picture is slow, so only some endings get one.
		if i in [4, 8, 14]:
			await _shot("33_%02d_done" % (i + 1))
		# Half are skipped with the key, half move on by themselves.
		if i % 2 == 0:
			_tap(KEY_TAB)
		for k: int in 300:
			if t.at > i:
				break
			await get_tree().physics_frame
		if t.at != i + 1:
			print("STUCK on lesson %d" % (i + 1))
	await _wait(0.3)
	await _shot("34_goodbye")
	await _wait(2.5)
	await _shot("35_menu_again")
	print("done by hand: %d of %d %s" % [_passed.size(), t.plan.lessons.size(), _passed])
	print("back at the menu: %s" % (_main.lessons == null and _main.menu.visible))
	get_tree().quit()


func _tap_mouse(button: MouseButton) -> void:
	_click(true, button)
	await _wait(0.06)
	_click(false, button)


func _do(goal: StringName) -> void:
	var sim: MatchSim = _main.sim
	match goal:
		&"skate":
			_hold([KEY_W, KEY_SHIFT])
			await _wait(1.0)
		&"pass":
			_point_at_mate()
			await _wait(0.1)
			await _tap_mouse(MOUSE_BUTTON_RIGHT)
			await _wait(0.8)
		&"shot", &"slap":
			_aim_at_net(Vector2(0.6, 0.7))
			await _wait(0.1)
			_click(true)
			await _wait(0.06 if goal == &"shot" else 0.8)
			_click(false)
		&"one_timer":
			_point_at_mate()
			await _wait(0.1)
			await _tap_mouse(MOUSE_BUTTON_RIGHT)
			# Moving the mouse before the pass has left would send it to the net.
			await _wait(0.05)
			_aim_at_net(Vector2(-0.6, 0.5))
			_click(true)
			await _wait(0.8)
			_click(false)
		&"one_touch":
			_point_at_mate()
			await _wait(0.1)
			await _tap_mouse(MOUSE_BUTTON_RIGHT)
			await _wait(0.15)
			await _tap_mouse(MOUSE_BUTTON_RIGHT)
			await _wait(0.8)
		&"saucer":
			_point(_main.camera.unproject_position(Vector3(sim.skaters[1].pos.x, 0, sim.skaters[1].pos.y)))
			await _wait(0.2)
			_tap(KEY_E)
			await _wait(1.5)
		&"backwards":
			_hold([KEY_CTRL, KEY_S])
			await _wait(2.0)
		&"deke", &"toe_drag", &"spin":
			_hold([KEY_W])
			for i: int in 200:
				if sim.skaters[0].pos.distance_to(sim.centre_of(1).pos) < 4.0:
					break
				await get_tree().physics_frame
			_tap({&"deke": KEY_SPACE, &"toe_drag": KEY_Q, &"spin": KEY_C}[goal])
		&"protect":
			_hold([KEY_F])
			await _wait(1.5)
		&"faceoff":
			for i: int in 300:
				if sim.faceoff_timer < -0.1:
					break
				await get_tree().physics_frame
			await _tap_mouse(MOUSE_BUTTON_LEFT)
		&"switch":
			await _tap_mouse(MOUSE_BUTTON_RIGHT)
		_:
			for i: int in 1500:
				if _main.lessons.praise:
					break
				var foe: SkaterState = sim.centre_of(1)
				var to: Vector2 = foe.pos - sim.skaters[_main.seat.skater].pos
				var keys: Array[Key] = []
				if absf(to.x) > 0.5:
					keys.append(KEY_D if to.x > 0.0 else KEY_A)
				if absf(to.y) > 0.5:
					keys.append(KEY_S if to.y > 0.0 else KEY_W)
				_hold(keys)
				_point(_main.camera.unproject_position(Vector3(foe.pos.x, 0, foe.pos.y)))
				if to.length() < 2.0 and i % 10 == 0:
					if goal == &"check":
						_click(true)
						_click(false)
					else:
						_tap(KEY_SPACE if goal == &"poke" else KEY_E)
				await get_tree().physics_frame
