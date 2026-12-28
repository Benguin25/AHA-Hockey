extends "res://tools/smash_look.gd"
## Film strips of ordinary falls from each side, of hits he stays up from, and of
## every sign the referee makes. Also two fighters in the box and the controls page.
## Run: godot --path . --windowed --resolution 800x450 res://tools/fall_look.tscn -- [falls] [jolts] [signs] [box] [page]


func _play() -> void:
	if "page" in OS.get_cmdline_user_args():
		await _wait(0.5)
		_main.menu._show(Menu.Page.CONTROLS)
		await _shot("controls")
		_main.menu.go_back()
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	AudioServer.set_bus_mute(0, true)
	_main.light.set_quality(0)
	for node: Node in _main.arena.find_children("*", "MultiMeshInstance3D", true, false):
		(node as Node3D).visible = false
	_main.hud.visible = false
	_eye = Camera3D.new()
	add_child(_eye)
	_eye.fov = 30.0
	for s: SkaterState in _main.sim.skaters:
		_idle.append(SkaterInput.new())
	var only: PackedStringArray = OS.get_cmdline_user_args()
	if "falls" in only:
		await _hits("falls", "down", [0.0, 0.2, PI, PI - 0.3, -PI * 0.5, PI * 0.5], 7)
	if "ahead" in only:
		await _hits("falls_ahead", "down", [0.0, 0.0, 0.0, 0.0], 7, SkaterView.FALLS_AHEAD)
	if "back" in only:
		await _hits("falls_back", "down", [PI, PI, PI, PI, PI, PI], 7, SkaterView.FALLS_BACK + [SkaterView.FLUNG])
	if "hurt" in only:
		await _hits("falls_hurt", "down", [0.0, PI], 14)
	if "jolts" in only:
		await _hits("jolts", "stagger", [0.0, PI, PI * 0.5], 4)
	if "signs" in only:
		await _signs()
	if "box" in only:
		await _box()
	get_tree().quit()


## One row for each way he is hit, against the way he faces.
func _hits(title: String, detail: String, ways: Array[float], gap: int, falls: Array = []) -> void:
	var sim: MatchSim = _main.sim
	var cell := Vector2i(270, 270)
	var strip: Image = Image.create(cell.x * 15, cell.y * ways.size(), false, Image.FORMAT_RGB8)
	for row: int in ways.size():
		var places := PackedVector2Array()
		for s: SkaterState in sim.skaters:
			places.append(Vector2(-6.0 + s.id * 2.4, 22.0))
		sim.arrange(places, PuckState.NOBODY)
		sim.clock = 200.0
		var him: SkaterState = sim.skaters[3]
		# Different spots, so that different falls come up.
		him.pos = Vector2(0.37 * row, -8)
		him.facing = PI * 0.5
		him.vel = Vector2(0, 5)
		_main._remember()
		for i: int in 12:
			_tick()
		var way: Vector2 = Vector2.from_angle(him.facing + ways[row])
		him.vel = way * 4.0
		him.down = detail == "down"
		him.stun_left = sim.tuning.down_time if him.down else 0.45
		him.hurt = title == "falls_hurt"
		_main._skater_views[3].always = falls[row] if row < falls.size() else []
		_main._tell_everyone([SimEvent.new(SimEvent.HIT, 0, Vector3(him.pos.x, 0, him.pos.y), 0, 9.0, detail, 0, 3)])
		for i: int in 15:
			for k: int in (1 if i == 0 else gap):
				_tick()
			var at := Vector3(him.pos.x, 0.75, him.pos.y)
			await _keep_cell(strip, at, at + Vector3(3.4, 1.0, 2.6), cell, Vector2i(i, row))
	strip.save_png(_out + title + ".png")
	print(title)


func _signs() -> void:
	var cell := Vector2i(270, 270)
	var calls: Array[String] = ["tripping", "hooking", "high_stick", "interference", "boarding", "charging", "cross_checking", "slashing", "offside", "icing"]
	var strip: Image = Image.create(cell.x * 10, cell.y * 4, false, Image.FORMAT_RGB8)
	_main.officials.visible = true
	for n: int in calls.size():
		_main.sim.phase = MatchSim.Phase.DEAD
		_main.sim.dead_timer = 60.0
		_main.officials.call_out(calls[n])
		for i: int in 4:
			for k: int in 38 if i == 0 else 9:
				_main.officials.step(_main.sim)
				_main.officials.show_state(1.0, _main.sim.tuning, MatchSim.DT, _main._scene)
			var spot: Vector2 = _main.officials._now[0].pos
			await _keep_cell(strip, Vector3(spot.x, 1.0, spot.y), Vector3(spot.x - 1.2, 1.5, spot.y + 4.2), cell, Vector2i(n, i))
	strip.save_png(_out + "signs.png")
	print("signs")


func _keep_cell(strip: Image, at: Vector3, from: Vector3, cell: Vector2i, where: Vector2i) -> void:
	_eye.look_at_from_position(from, at)
	_eye.current = true
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(cell.y * 16 / 9, cell.y)
	strip.blit_rect(picture, Rect2i(Vector2i((picture.get_width() - cell.x) / 2, 0), cell), where * cell)


## Two men who fought, once others have their spots on the ice.
func _box() -> void:
	var sim: MatchSim = _main.sim
	for id: int in [0, 3]:
		_main.box_men.sit(sim.skaters[id], id, 60.0)
		sim.skaters[id].man += sim.skaters.size()
	_main.box_men.step(sim)
	for i: int in 30:
		_main.box_men.show_state(MatchSim.DT)
	var at := Vector3(sim.rink.half_width(), 1.1, 0.0)
	var strip: Image = Image.create(1440, 540, false, Image.FORMAT_RGB8)
	_eye.fov = 45.0
	await _keep_cell(strip, at, at + Vector3(-7.0, 1.4, 0.0), Vector2i(960, 540), Vector2i.ZERO)
	strip.save_png(_out + "box.png")
	print("box")
