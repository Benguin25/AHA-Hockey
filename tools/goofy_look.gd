extends "res://tools/juice_look.gd"
## Pictures of everything goofy, a few moments of each.
## Run: godot --path . --windowed --resolution 1280x720 res://tools/goofy_look.tscn -- ambulance mascots

const FRAME: float = 1.0 / 30.0


func _act(what: String, moments: Array[float], from_game: bool = false, way: int = 500) -> void:
	_clear_ice()
	var sim: MatchSim = _main.sim
	sim.skaters[0].pos = Vector2(-4.0, -9.0)
	sim.phase = MatchSim.Phase.DEAD
	sim.dead_timer = 30.0
	_main._remember()
	_main.officials.place(sim)
	_main._draw_play(sim, 1.0, 0.02)
	var e := SimEvent.new(SimEvent.GOOFY, sim.tick_count, Vector3(-4, 0, -9), 0, way, what, 0)
	_main._goofy.start(e, sim.skaters[0].pos, 0, _main._skater_views[0].face(), false, Vector2(3, -4))
	var all: Array[Image] = []
	var now: float = 0.0
	var spot := Vector3.ZERO
	for moment: float in moments:
		while now < moment:
			now += FRAME
			_main._goofy.work(now, _main._sim_tuning, _main._scene)
			_main._goofy.litter.move(FRAME)
			_main.arena.follow_play(sim, FRAME)
			if what == Goofy.FAN and now > 2.5 and _main._goofy._down_at < 0.0:
				_main._goofy.fan_down(_main._goofy.state_of(_main._goofy._men[0]).pos, Vector2(5, 3))
			for node: Node in _main._goofy.find_children("*", "GPUParticles3D", true, false):
				(node as GPUParticles3D).speed_scale = 4.0
			if what == Goofy.FIRE_TRUCK:
				RenderingServer.render_loop_enabled = true
				await RenderingServer.frame_post_draw
		for view: SkaterView in _main._skater_views:
			var at := Vector2(view.global_position.x, view.global_position.z)
			view.visible = not (_main._goofy.stands_in_for == 0 and view == _main._skater_views[0]) and at.distance_to(_main._goofy.clear_at) >= _main._goofy.clear_room
		_main.officials.visible = not _main._goofy.hides_officials
		if from_game:
			if what == Goofy.FAN:
				spot = _main._goofy._men[0].global_position
				all.append(await _snap(spot + Vector3(3.0, 1.6, 4.0), spot + Vector3.UP, 45.0))
			else:
				all.append(await _snap(Vector3(0, 5.0, 6.0), Vector3(-4, 0.5, -9), 55.0))
		elif what == Goofy.ZAMBONI and moment > 6.0:
			var truck: Truck = _main._goofy._truck
			all.append(await _snap(truck.global_transform * Vector3(4.0, 2.6, 4.0), truck.global_transform * Vector3(0, 1.4, 0), 45.0))
		else:
			all.append(await _snap(_main._goofy.eye, _main._goofy.look, _main._goofy.lens))
	_main._goofy.sweep()
	_sheet(all, 3, "goofy_" + what)


func _snap(eye: Vector3, look: Vector3, lens: float) -> Image:
	_eye.fov = lens
	_eye.look_at_from_position(eye, look)
	_eye.current = true
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	RenderingServer.render_loop_enabled = false
	return picture


func _ambulance() -> void:
	await _act(Goofy.AMBULANCE, [1.5, 3.6, 4.4, 5.2, 5.5, 7.4])


func _run_over() -> void:
	await _act(Goofy.RUN_OVER, [0.9, 1.1, 2.9, 4.6, 6.4, 7.35])


func _fire() -> void:
	await _act(Goofy.FIRE_TRUCK, [1.0, 2.6, 3.2, 3.6, 4.6, 6.5])


func _hats() -> void:
	await _act(Goofy.HATS, [1.2, 2.4, 4.8], true)


func _dogs() -> void:
	await _act(Goofy.HOT_DOGS, [1.8, 3.0, 3.6, 4.6, 6.0, 7.0])


func _trash() -> void:
	await _act(Goofy.TRASH, [1.0, 2.0, 5.0])


func _beating() -> void:
	await _act(Goofy.BEATING, [0.7, 1.4, 2.25, 3.0, 3.8, 5.8])


func _zamboni() -> void:
	await _act(Goofy.ZAMBONI, [1.2, 2.4, 3.6, 5.0, 6.4, 7.2])


func _fan() -> void:
	await _act(Goofy.FAN, [0.6, 1.4, 2.3, 2.8, 3.2, 5.0], true)


func _cannon() -> void:
	await _act(Goofy.CANNON, [0.8, 2.5, 2.75, 3.25, 3.6, 5.0])


func _mascots() -> void:
	await _act(Goofy.MASCOTS, [0.8, 2.0, 3.1, 5.2, 5.8, 7.0])


func _stands() -> void:
	await _act(Goofy.STANDS, [0.4, 0.9, 1.4, 2.6, 3.4, 5.0])


## The crowd after a goal, and its signs.
func _crowd() -> void:
	_main.arena.let_loose(1.0)
	_main.arena.roar(9.0)
	var all: Array[Image] = []
	for i: int in 3:
		for k: int in 20:
			_main.arena.follow_play(_main.sim, FRAME)
		all.append(await _snap([Vector3(2, 2.5, 4), Vector3(0, 6, 20), Vector3(-6, 2, -6)][i], [Vector3(16, 4.5, -4), Vector3(0, 3, -20), Vector3(-6, 4.5, -40)][i], 50.0))
	_sheet(all, 3, "crowd")


## Hit right out of his skates.
func _skates() -> void:
	_clear_ice()
	var sim: MatchSim = _main.sim
	var views: Array[SkaterView] = _main._skater_views
	var victim: SkaterState = sim.skaters[0]
	victim.pos = Vector2(-4, -9)
	victim.facing = 0.4
	_main._remember()
	_main._draw_play(sim, 1.0, 0.02)
	var e := SimEvent.new(SimEvent.HIT, sim.tick_count, Vector3(-4, 1, -9), 1, 0, "smash", 0)
	e.power = 9.0
	victim.vel = Vector2(6, 2)
	views[0].leave_skates(victim.pos, victim.facing, victim.vel)
	victim.down = true
	victim.stun_left = 3.0
	views[0].knocked(victim.vel, victim.facing, e, 2.5)
	var all: Array[Image] = []
	for i: int in 3:
		for k: int in [2, 8, 30][i]:
			victim.pos += victim.vel * FRAME * 0.5
			victim.vel *= 0.94
			_main._remember()
			_main._draw_play(sim, 1.0, FRAME)
		all.append(await _snap(Vector3(-2.5, 1.3, -5.0), Vector3(-3.4, 0.5, -9), 42.0))
	_sheet(all, 3, "skates")
