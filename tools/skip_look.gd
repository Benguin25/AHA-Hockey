extends "res://tools/two_look.gd"
## Does a controller, whatever number it has, skip everything that says it can be skipped?
## Run: godot --headless --path . res://tools/skip_look.tscn


func _play() -> void:
	await _ticks(5)
	for device: int in [0, 1, 3]:
		for sharing: GameSettings.Sharing in [GameSettings.Sharing.OFF, GameSettings.Sharing.VERSUS]:
			_main.start(false, true, sharing)
			await _ticks(30)
			_check(_main.shots.showing == CameraShots.Show.INTRO and _main._skip_card.visible, "the intro is on, with its button")
			await _button(device, JOY_BUTTON_A)
			await _ticks(3)
			_check(not _main._skip_card.visible, "in play there is no button")
			_check(_main.shots.showing == CameraShots.Show.NONE, "controller %d skips the intro, sharing %d" % [device, sharing])
		_main.start(false)
		await _ticks(5)
		_main.sim.star = -1
		_main._goal_time = 0.0
		_main._cut_to(CameraShots.Show.GOAL)
		await _button(device, JOY_BUTTON_A)
		_check(_main.shots.showing == CameraShots.Show.GOAL, "a press left over from the play does not skip it")
		_main._goal_time = Main.GOAL_GUARD
		await _button(device, JOY_BUTTON_A)
		_check(_main.shots.showing != CameraShots.Show.GOAL, "controller %d skips the shot of a goal" % device)
		# A real goal, whose replay comes by itself.
		_main.start(false)
		await _ticks(30)
		var way: float = MatchSim.attack_dir(0)
		_face(PackedVector2Array([Vector2(0, 14 * way), Vector2(8, 2), Vector2(-9, 0), Vector2(3, -13 * way), Vector2(-8, 0), Vector2(9, 0)]), PuckState.NOBODY, false)
		await _ticks(60)
		_main.sim.puck.last_touch = 0
		_main.sim.puck.pos = Vector3(0.3, 0.3, way * (_main.sim.rink.goal_line_z() + 0.4))
		_main.sim._score_goal(int(way))
		_main._tell_everyone(_main.sim.events.duplicate())
		_main.sim.celly = 1
		for i: int in 1500:
			await _ticks(1)
			if _main._replay.showing:
				break
		_check(_main._replay.showing, "the replay is on")
		await _ticks(60)
		_check(_main._skip_card.visible, "with its button")
		await _button(device, JOY_BUTTON_A)
		_check(not _main._replay.showing, "controller %d skips the replay" % device)
	print("%d wrong" % _failed)
	get_tree().quit()
