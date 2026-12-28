extends "res://tools/smash_look.gd"
## Pictures of the slider page, the greyed out row and picking a celebration.
## Run: godot --path . --windowed --resolution 1280x720 res://tools/night_look.tscn


func _play() -> void:
	_main.settings.refs = 50
	_main.menu._open_teams()
	_main.menu._show(Menu.Page.MATCH)
	_main.menu._open_sliders()
	_main.menu._slider_list.steer(Vector2i.DOWN)
	_main.menu._slider_list.steer(Vector2i.DOWN)
	_main.menu._slider_list.steer(Vector2i.RIGHT)
	await _wait(0.6)
	await _shot("night_sliders")
	_main.menu._show(Menu.Page.SHARED)
	_main.menu._shared_list.open(0)
	await _wait(0.6)
	await _shot("night_shared")
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	for s: SkaterState in _main.sim.skaters:
		_idle.append(SkaterInput.new())
	var sim: MatchSim = _main.sim
	sim.arrange(PackedVector2Array([Vector2(3, -17), Vector2(-5, -12), Vector2(6, -8), Vector2(-3, -20), Vector2(2, -13), Vector2(-1, -10)]), PuckState.NOBODY)
	sim.skaters[0].vel = Vector2(-3, -4)
	sim.events.clear()
	_main._remember()
	sim.puck.last_touch = 0
	sim.puck.pos = Vector3(0.3, 0.3, -sim.rink.goal_line_z() - 0.4)
	sim._score_goal(-1)
	_main._tell_everyone(sim.events.duplicate())
	for i: int in 3:
		RenderingServer.render_loop_enabled = false
		for k: int in 60:
			_tick()
		RenderingServer.render_loop_enabled = true
		await _shot("night_celly_%d" % i)
	get_tree().quit()
