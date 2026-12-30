extends "res://tools/smash_look.gd"
## Plays the computer against itself through a period end, the replay room, the three stars
## and the result, and checks and draws each. Run: tools/draw.sh res://tools/rest_look.tscn

var _wrong: int = 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "WRONG ") + what)
	_wrong += int(not ok)


func _picture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		# Only the walk through it.
		return
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://screenshots/rest/%s.png" % name)
	RenderingServer.render_loop_enabled = false


func _run(ticks: int, until: Callable = Callable()) -> void:
	for i: int in ticks:
		# A hit stops the picture for a moment of real time, and this is much faster than that.
		_main._thaw_at = 0
		_main._physics_process(MatchSim.DT)
		_main._process(MatchSim.DT)
		if until.is_valid() and until.call():
			return


func _push(button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	press.pressed = true
	_main._room._press(button, KEY_NONE)


func _play() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots/rest")
	# Sizes of a real screen from here on, or the words do not fit.
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main._cut_to(CameraShots.Show.NONE)
	_main.seat.gone = true
	var sim: MatchSim = _main.sim
	sim.clock = 230.0 if "long" in OS.get_cmdline_user_args() else 45.0
	_run(1700)
	# Somebody has something to say.
	_main.hud.chirp.on_event(SimEvent.new(SimEvent.HIT, 5, sim.puck.pos, sim.puck.carrier if sim.puck.carrier >= 0 else 1, 12.0, "smash", 0, 4))
	_run(55)
	await _picture("0_chirp")
	if "hit" in OS.get_cmdline_user_args():
		# Only the replay of the hardest hit, with one that never happened.
		_run(60 * 30, func() -> bool: return sim.phase == MatchSim.Phase.PLAY and sim.solo == null)
		_run(5)
		var by: int = maxi(sim.puck.carrier, 0)
		_main._replay.record(sim, [SimEvent.new(SimEvent.HIT, sim.tick_count, Vector3(sim.skaters[by].pos.x, 0, sim.skaters[by].pos.y), by, 15.0, "smash", sim.skaters[by].team, 5 if by < 3 else 0)] as Array[SimEvent])
		_run(120)
		_main._begin_rest()
		_check(_main._hit_on and not _main.menu.visible, "the hit comes first")
		for i: int in 3:
			_run(50)
			await _picture("5_hit_%d" % i)
		_run(60 * 20, func() -> bool: return _main.menu.visible)
		_check(_main._resting and not _main._hit_on and _main.menu.visible, "and then the page")
		await _picture("5_hit_page")
		_main.menu.next_period.emit()
		_check(not _main._resting and not _main._replay.showing, "and then play")
		get_tree().quit()
		return
	# In the middle of play first: everybody has to come back as he was.
	var where: Array[Vector2] = []
	for s: SkaterState in sim.skaters:
		where.append(s.pos)
	_main.menu.open_pause(Menu.Role.ALONE, sim, true)
	_check(_main.menu._pause._buttons[PauseList.Item.REPLAY].visible, "the pause has a replay")
	await _picture("0_pause")
	_main.menu.replay_opened.emit()
	var room: ReplayRoom = _main._room
	_check(room.visible and not _main.menu.visible, "the room is open")
	var tick: int = sim.tick_count
	_run(150)
	_check(sim.tick_count == tick, "the game waits")
	_check(room.at > 100, "it plays: %.0f" % room.at)
	await _picture("1_high")
	room.follow(1)
	for fast: int in range(room.speed, ReplayRoom.SPEEDS.size()):
		room.speed = fast
		room.at = 0.0
		room.going = true
		room.advance(0.5)
		_check(is_equal_approx(room.at, ReplayRoom.SPEEDS[fast] * 30.0), "at %sx it goes on by %.0f ticks in half a second" % [ReplayRoom.SPEEDS[fast], room.at])
	room.speed = 1
	_run(60)
	await _picture("2_follow")
	room.view = ReplayRoom.View.FREE
	room.fly(Vector2(0, 0), Vector2(0.4, 0.1), 0.02)
	_run(10)
	await _picture("3_free")
	var before: float = room.at
	room.going = false
	_push(JOY_BUTTON_DPAD_LEFT)
	_run(1)
	_check(is_equal_approx(floorf(before) - 1.0, room.at), "one moment back")
	var seen: ReplayRoom.View = room.view
	_push(JOY_BUTTON_X)
	_check(room.view != seen and room._all.visible, "Square is another camera")
	_push(JOY_BUTTON_Y)
	_check(not room._all.visible, "Triangle hides the words")
	room.left.emit()
	_check(not room.visible and _main.menu.visible, "back at the pause")
	_check(not _main._crew.visible and not _main._stretcher.visible, "nobody is left on the ice")
	_main.menu.resumed.emit()
	var same: bool = true
	for s: SkaterState in sim.skaters:
		same = same and s.pos == where[s.id]
	_check(same, "nobody moved")
	_run(3)
	await _picture("4_back")
	_run(60 * 500, func() -> bool: return _main._resting)
	if _main._hit_on:
		print("      the hit of the period, hard ", _main._replay._hit_power)
		_run(110)
		await _picture("5_hit")
		_run(60 * 20, func() -> bool: return _main.menu.visible)
	_check(_main._resting and _main.menu.visible, "the period page came up")
	await _picture("5_period")
	tick = sim.tick_count
	_run(120)
	_check(sim.tick_count == tick and sim.period == 1, "nothing goes on without him")
	_main.menu.next_period.emit()
	_check(not _main._resting and not _main.menu.visible, "and off it goes")
	_run(300, func() -> bool: return sim.phase == MatchSim.Phase.FACEOFF)
	_check(sim.period == 2 and sim.phase == MatchSim.Phase.FACEOFF, "the second period")
	# The end of the game.
	sim.period = 3
	sim.score = [3, 2]
	sim.clock = 30.0
	_run(60 * 70, func() -> bool: return _main._stars_on)
	_check(_main._stars_on, "the three stars")
	_run(70)
	await _picture("6_stars")
	_run(60 * 45, func() -> bool: return _main._ice_show != null)
	_check(_main._ice_show is StarsShow, "they come out one by one")
	_run(60 * 45, func() -> bool: return _main.menu.visible)
	_check(_main.menu._page == Menu.Page.RESULT, "and then the result")
	# Once more, and away from it during the clip. Not every game has one.
	if _main._replay.top != null:
		_main.menu.visible = false
		_main._begin_stars()
		_run(60)
		_check(_main._replay.showing and _main._skip_card.visible, "the clip again, with the button")
		var press := InputEventJoypadButton.new()
		press.button_index = JOY_BUTTON_A
		press.pressed = true
		_main._unhandled_input(press)
		_run(2)
		_check(not _main._replay.showing and _main._ice_show == null and _main.menu.visible and _main.menu._page == Menu.Page.RESULT, "one press skips the clip and the stars")
	await _picture("7_result")
	print("%d wrong" % _wrong)
	get_tree().quit()
