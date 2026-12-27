extends "res://tools/smash_look.gd"
## Pictures of the show-off parts: the freeze on a hit, the puck's streak, moving
## jerseys, snow on the boards and the mirror in the ice.
## Run: godot --path . --windowed --resolution 1280x720 res://tools/juice_look.tscn -- trail freeze


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.light.set_quality(2)
	_eye = Camera3D.new()
	add_child(_eye)
	_eye.fov = 34.0
	_main.hud.visible = false
	for s: SkaterState in _main.sim.skaters:
		_idle.append(SkaterInput.new())
	while _main.shots.showing != CameraShots.Show.NONE:
		_main._skip_shot()
	for word: String in OS.get_cmdline_user_args():
		await call("_" + word)
		print("%s done, %d ms" % [word, Time.get_ticks_msec()])
	get_tree().quit()


## One picture, from the camera the game is using or from a spot of our own.
func _picture(eye := Vector3.INF, watch := Vector3.ZERO) -> Image:
	if eye.is_finite():
		_eye.look_at_from_position(eye, watch)
		_eye.current = true
	else:
		_main.camera.current = true
	RenderingServer.render_loop_enabled = true
	# The streak and the mirror look at the camera, so draw once more with this one.
	_main._draw_play(_main.sim, 1.0, 0.0)
	# The match itself is paused, and these paint once a frame.
	_main.rink_view.marks._process(0.0)
	_main.rink_view.snow._process(0.0)
	if is_instance_valid(_main.light.mirror):
		_main.light.mirror._process(0.0)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	RenderingServer.render_loop_enabled = false
	return picture


func _sheet(pictures: Array[Image], columns: int, file: String) -> void:
	var size: Vector2i = pictures[0].get_size()
	var sheet: Image = Image.create(size.x * columns, size.y * ceili(float(pictures.size()) / columns), false, Image.FORMAT_RGB8)
	for i: int in pictures.size():
		sheet.blit_rect(pictures[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % columns, i / columns) * size)
	sheet.resize(1920, 1920 * sheet.get_height() / sheet.get_width())
	sheet.save_png(_out + "juice_%s.png" % file)


## Everyone out of the way, the puck loose.
func _clear_ice() -> void:
	var places := PackedVector2Array()
	for s: SkaterState in _main.sim.skaters:
		places.append(Vector2(-6.0 + s.id * 2.4, 14.0))
		s.hurt = false
		s.place = SkaterState.Place.ICE
	_main.sim.count_players()
	_main.sim.arrange(places, PuckState.NOBODY)
	_main.sim.clock = 200.0
	_main._remember()


## A pass, a wrist shot, a slap shot and the hardest one, from the game's camera and from the ice.
func _trail() -> void:
	var all: Array[Image] = []
	for speed: float in [20.0, 28.0, 36.0, 42.0]:
		_clear_ice()
		_main.effects.clear_trail()
		_main.sim.puck.pos = Vector3(-3.0, 0.03, 2.0)
		_main.sim.puck.vel = Vector3(0.25, 0.06, -1.0).normalized() * speed
		for i: int in 14:
			_tick()
		_main.camera.follow(_main.sim.puck.pos, Vector3.ZERO, _main.sim.puck.flat_pos(), 5.0)
		all.append(await _picture())
		var at: Vector3 = _main.sim.puck.pos
		all.append(await _picture(at + Vector3(5.0, 1.2, 3.0), at + Vector3(-0.5, 0, 2.0)))
	_sheet(all, 2, "trail")


## A huge hit played by the real clock: how long the game stood still.
func _freeze() -> void:
	RenderingServer.render_loop_enabled = true
	# Two of each: the first one still has slow frames in it.
	for force: float in [14.0, 14.0, 9.5, 9.5]:
		_clear_ice()
		var sim: MatchSim = _main.sim
		sim.skaters[3].pos = Vector2(0, -6)
		sim.skaters[0].pos = Vector2(0.9, -6)
		sim.skaters[0].vel = Vector2(-7, 0)
		_main._remember()
		_main.process_mode = Node.PROCESS_MODE_INHERIT
		sim.events.clear()
		Contact._hit(sim, sim.skaters[0], sim.skaters[3], force)
		var kind: String = ""
		for e: SimEvent in sim.events:
			if e.type == SimEvent.HIT:
				kind = "%s, down %s" % [e.detail, e.flattened()]
		_main._tell_everyone(sim.events.duplicate())
		var began: int = Time.get_ticks_usec()
		var tick: int = sim.tick_count
		while Engine.time_scale < 0.5:
			await get_tree().process_frame
		print("force %.1f (%s): stood still %d ms, %d ticks went by" % [force, kind, (Time.get_ticks_usec() - began) / 1000, sim.tick_count - tick])
		await get_tree().create_timer(0.3).timeout
		print("  0.3 s later: %d ticks, speed %.2f" % [sim.tick_count - tick, Engine.time_scale])
		_main.process_mode = Node.PROCESS_MODE_DISABLED


## One man skates, turns hard, stops, and is hit. Bottom rows: the same with stiff cloth.
func _cloth() -> void:
	var all: Array[Image] = []
	var sim: MatchSim = _main.sim
	var man: SkaterState = sim.skaters[0]
	for stiff: bool in [false, true]:
		_clear_ice()
		man.pos = Vector2(-3, 10)
		man.vel = Vector2(0, -7)
		man.facing = man.vel.angle()
		_main._remember()
		for i: int in 8:
			var input := SkaterInput.new()
			input.move = Vector2(0, -1) if i < 3 else Vector2(1, 0) if i < 5 else Vector2.ZERO
			input.sprint = true
			_idle[0] = input
			for k: int in 14:
				if i == 6 and k == 13:
					sim.skaters[1].pos = man.pos + Vector2(0, 0.95)
					sim.skaters[1].vel = Vector2(0, -7)
					Contact._hit(sim, sim.skaters[1], man, 12.0)
				_tick()
			if stiff:
				_main._skater_views[0]._rig.paint.set_shader_parameter("sway", Vector3.ZERO)
				_main._skater_views[0]._rig.paint.set_shader_parameter("flap", 0.0)
			else:
				print("%d: %.1f m/s, hangs %s" % [i, man.vel.length(), _main._skater_views[0]._rig._cloth.still_off()])
			var at := Vector3(man.pos.x, 0.95, man.pos.y)
			var picture: Image = await _picture(at + Vector3(3.4, 0.5, 1.6), at)
			all.append(picture.get_region(Rect2i(picture.get_width() / 2 - 300, 0, 600, picture.get_height())))
	_idle[0] = SkaterInput.new()
	_sheet(all, 4, "cloth")


## Hard stops at the end boards: after one, after a dozen, from close up and from the game's camera.
func _snow() -> void:
	var all: Array[Image] = []
	var far: float = _main.sim.rink.half_length()
	var spot := Vector3(4.0, 0.9, -far)
	var man: SkaterState = _main.sim.skaters[0]
	for i: int in 12:
		_clear_ice()
		man.pos = Vector2(2.6 + (i * 7 % 5) * 0.7, -far + 4.2)
		man.vel = Vector2(0.0, -8.5)
		man.facing = man.vel.angle()
		man.stopping = true
		_main._remember()
		var stop := SkaterInput.new()
		stop.move = Vector2(0, 1)
		_idle[0] = stop
		for k: int in 40:
			_tick()
			if i == 11 and k == 14:
				all.append(await _picture(spot + Vector3(-3.0, 1.4, 5.0), spot))
		if i == 0 or i == 11:
			all.append(await _picture(spot + Vector3(-1.5, 0.9, 3.8), spot))
	_idle[0] = SkaterInput.new()
	_main.camera.follow(spot, Vector3.ZERO, Vector2(spot.x, spot.z), 5.0)
	all.append(await _picture())
	_sheet(all, 2, "snow")


## The ice as a mirror: from the game's camera, low by the net, and on the ice. Left without it.
func _mirror() -> void:
	var all: Array[Image] = []
	_clear_ice()
	var places := PackedVector2Array([Vector2(-2, -20), Vector2(3, -17), Vector2(5, -23), Vector2(-4, -24), Vector2(1, -22), Vector2(-6, -16)])
	_main.sim.arrange(places, 0)
	_main._remember()
	for k: int in 20:
		_tick()
	_main.camera.follow(Vector3(0, 0, -20), Vector3.ZERO, Vector2(0, -20), 5.0)
	for eye: Array in [[Vector3.INF, Vector3.ZERO], [Vector3(-7, 1.6, -12), Vector3(1, 0.4, -24)], [Vector3(6, 0.9, -15), Vector3(-1, 0.5, -21)]]:
		for on: bool in [false, true]:
			_main.light.mirror.turn_on(on)
			all.append(await _picture(eye[0], eye[1]))
	_sheet(all, 2, "mirror")


## How long a frame takes the graphics card, with and without the mirror.
func _speed() -> void:
	RenderingServer.render_loop_enabled = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_main.camera.current = true
	_main.process_mode = Node.PROCESS_MODE_INHERIT
	for level: int in [2, 1, 0]:
		_main.light.set_quality(level)
		for on: bool in [false, true, false, true]:
			_main.light.mirror.turn_on(on)
			for i: int in 40:
				await get_tree().process_frame
			var began: int = Time.get_ticks_usec()
			for i: int in 250:
				await get_tree().process_frame
			print("graphics %d, mirror %s: %.2f ms a frame" % [level, on, (Time.get_ticks_usec() - began) / 250000.0])
	_main.process_mode = Node.PROCESS_MODE_DISABLED
