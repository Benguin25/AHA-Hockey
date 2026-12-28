extends "res://tools/smash_look.gd"
## The eight pictures of the main menu, taken in the real game while it plays.
## Run: godot --path . --windowed --resolution 1920x1080 res://tools/home_photos.tscn
## Add names after "--" to take only some. "-- try" (and names) lays many moments of each side by
## side in screenshots/home_<name>.jpg instead, to pick "at" from. "-- menu" takes a picture of the main menu itself.

const FOLDER := "res://assets/menu/"
const TALL := Vector2i(498, 808)
const NARROW := Vector2i(365, 810)
const CELL_HIGH: int = 400


var _flash: Array[SpotLight3D] = []


func _play() -> void:
	if "menu" in OS.get_cmdline_user_args():
		await get_tree().create_timer(1.5).timeout
		get_viewport().get_texture().get_image().save_jpg(_out + "home.jpg", 0.92)
		get_tree().quit()
		return
	_main.settings.refs = 0
	_main.settings.graphics = 2
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	AudioServer.set_bus_mute(0, true)
	_main.light.set_quality(2)
	_main.hud.visible = false
	_main._preview.visible = false
	_eye = Camera3D.new()
	add_child(_eye)
	for i: int in 2:
		var lamp := SpotLight3D.new()
		add_child(lamp)
		lamp.spot_range = 14.0
		lamp.spot_angle = 34.0
		lamp.light_energy = [5.0, 9.0][i]
		lamp.light_color = [Color(1.0, 0.95, 0.88), Color(0.66, 0.84, 1.0)][i]
		lamp.shadow_enabled = i == 0
		_flash.append(lamp)
	for s: SkaterState in _main.sim.skaters:
		_idle.append(SkaterInput.new())
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var trying: bool = "try" in only
	for shot: Dictionary in _shots():
		if only.is_empty() or only.size() == 1 and trying or shot["name"] in only:
			await _take(shot, trying)
	get_tree().quit()


## who: the man in the picture. eye: where the camera is from him, forward, up and to his left,
## and look the same for what it points at. do: what he presses, by tick. alone: no referees.
## only: no other players and no snow. Take "online" by itself, or a celebration from the shot before it stays.
func _shots() -> Array[Dictionary]:
	var sim: MatchSim = _main.sim
	var way: float = MatchSim.attack_dir(0)
	var line: float = sim.rink.goal_line_z() * way
	var hit := func(shot: Dictionary) -> Callable: return func() -> void:
		_place(PackedVector2Array([Vector2(0, 20), Vector2(4, 20), Vector2(8, 20), Vector2(-4, 20), Vector2(-8, 20), Vector2(-10, 20)]), PuckState.NOBODY)
		_set_up(shot)
	var goal := func() -> void:
		_place(PackedVector2Array([Vector2(3, 17 * way), Vector2(-5, 12 * way), Vector2(6, 8 * way), Vector2(-3, 20 * way), Vector2(2, 13 * way), Vector2(-1, 10 * way)]), PuckState.NOBODY)
		sim.skaters[0].vel = Vector2(-3, 4 * way)
		sim.events.clear()
		sim.puck.last_touch = 0
		sim.puck.pos = Vector3(0.3, 0.3, line + 0.4 * way)
		sim._score_goal(int(way))
		_main._tell_everyone(sim.events.duplicate())
	var rush := func() -> void:
		_place(PackedVector2Array([Vector2(1, -12 * way), Vector2(-8, -10 * way), Vector2(9, -9 * way), Vector2(2.6, -14.5 * way), Vector2(-2.0, -15 * way), Vector2(-9, -16 * way)]), 0)
	var carry := func(tick: int) -> void:
		for i: int in 5:
			_idle[i].move = Vector2(0.25 * sin(tick * 0.06) if i == 0 else 0.0, way)
			_idle[i].sprint = i > 2
		_idle[0].aim = Vector3(0, 0, line)
	return [
		{"name": "play", "size": Vector2i(1161, 1000), "set": rush, "do": carry, "who": 0, "eye": Vector3(4.3, 0.5, 0.3), "look": Vector3(0.2, 0.9, -0.75), "fov": 36.0, "try": range(52, 88, 3), "at": 61},
		{"name": "pro", "size": TALL, "set": goal, "who": 0, "eye": Vector3(3.6, 0.7, 0.8), "look": Vector3(0, 1.15, 0), "fov": 38.0, "try": range(76, 124, 4), "at": 100},
		{"name": "season", "size": TALL, "set": goal, "do": func(tick: int) -> void: _idle[0].celly = 1 if tick == 28 else 0, "who": 1, "only": true, "eye": Vector3(5.0, 0.7, -1.0), "look": Vector3(0, 1.05, -0.1), "fov": 36.0, "try": range(54, 78, 2), "at": 66},
		{"name": "online", "size": TALL, "set": func() -> void:
			_place(PackedVector2Array([Vector2(0, -12 * way), Vector2(-9, -16 * way), Vector2(9, -16 * way), Vector2(1.25, -12.2 * way), Vector2(-9, -20 * way), Vector2(9, -20 * way)]), PuckState.NOBODY), "do": carry, "who": 0, "eye": Vector3(5.0, 0.6, -0.3), "look": Vector3(0, 0.95, -0.45), "fov": 38.0, "try": range(30, 90, 5), "at": 35},
		{"name": "practice", "size": NARROW, "set": hit.call({"shot": true, "puck": Vector3(0.75, 5.0, -30.0), "from": Vector2(-2.0, 9.0)}), "base": Vector3(0, 0, -sim.rink.goal_line_z()), "eye": Vector3(-5.4, 0.8, -0.5), "look": Vector3(-0.8, 0.95, -0.05),
			"try": range(2, 26, 2), "at": 4},
		{"name": "tutorial", "size": NARROW, "set": rush, "do": func(tick: int) -> void:
			carry.call(tick)
			_idle[0].toe_drag = tick > 60 and tick < 66, "who": 0, "eye": Vector3(4.4, 0.8, 0.9), "look": Vector3(0.3, 0.85, -0.1), "try": range(82, 106, 2), "at": 88},
		{"name": "settings", "size": NARROW, "set": rush, "do": carry, "who": 0, "eye": Vector3(2.6, 0.16, -1.2), "look": Vector3(0.8, 0.27, -0.45), "fov": 32.0, "try": range(84, 120, 3), "at": 87},
		{"name": "players", "size": NARROW, "alone": true, "set": func() -> void:
			_place(PackedVector2Array([Vector2(0, -12 * way), Vector2(-1.0, -14 * way), Vector2(1.1, -15.5 * way), Vector2(-9, -20 * way), Vector2(9, -20 * way), Vector2(0, -24 * way)]), PuckState.NOBODY), "do": carry, "who": 0, "eye": Vector3(4.2, 1.0, 0.5), "look": Vector3(0, 1.05, 0), "fov": 36.0, "try": range(30, 90, 5), "at": 42},
	]


func _place(spots: PackedVector2Array, carrier: int) -> void:
	var sim: MatchSim = _main.sim
	for s: SkaterState in sim.skaters:
		s.hurt = false
		s.place = SkaterState.Place.ICE
	sim.count_players()
	sim.arrange(spots, carrier)
	sim.clock = 200.0
	sim.phase = MatchSim.Phase.PLAY
	for i: int in _idle.size():
		_idle[i] = SkaterInput.new()


func _take(shot: Dictionary, trying: bool) -> void:
	var sim: MatchSim = _main.sim
	(shot["set"] as Callable).call()
	_main._remember()
	var size: Vector2i = shot["size"]
	var moments: Array = shot["try"] if trying else [shot["at"]]
	var cell := Vector2i(CELL_HIGH * size.x / size.y, CELL_HIGH)
	var columns: int = 6
	var sheet: Image = Image.create(cell.x * columns, cell.y * ceili(float(moments.size()) / columns), false, Image.FORMAT_RGB8)
	var done: int = 0
	for i: int in moments.size():
		RenderingServer.render_loop_enabled = false
		while done < moments[i]:
			if shot.has("do"):
				(shot["do"] as Callable).call(done)
			_tick()
			done += 1
		_aim(shot)
		_main.officials.visible = not shot.get("alone", false)
		_main.effects.visible = not shot.get("only", false)
		_main.hud.visible = false
		_main._preview.visible = false
		_main._draw_ring.visible = false
		_main._stick_ring.visible = false
		for view: SkaterView in _main._skater_views:
			view.show_marks(false, false)
			view.visible = not shot.get("only", false) or view == _main._skater_views[shot["who"]]
		RenderingServer.render_loop_enabled = true
		for k: int in 3:
			await RenderingServer.frame_post_draw
		var picture: Image = get_viewport().get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		var wide: int = mini(picture.get_height() * size.x / size.y, picture.get_width())
		picture = picture.get_region(Rect2i((picture.get_width() - wide) / 2, 0, wide, picture.get_height()))
		if trying:
			picture.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, cell), Vector2i(i % columns * cell.x, i / columns * cell.y))
		else:
			picture.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
			picture.save_jpg(ProjectSettings.globalize_path(FOLDER + "home_%s.jpg" % shot["name"]), 0.92)
	if trying:
		sheet.save_jpg(_out + "home_%s.jpg" % shot["name"], 0.9)
	print(shot["name"])


func _aim(shot: Dictionary) -> void:
	var base := Vector3.ZERO
	var forward := Vector3(0, 0, -1)
	if shot.has("who"):
		var s: SkaterState = _main.sim.skaters[shot["who"]]
		base = Vector3(s.pos.x, 0.0, s.pos.y)
		if not shot.get("fixed", false):
			forward = Vector3(s.facing_dir().x, 0.0, s.facing_dir().y)
	base += shot.get("base", Vector3.ZERO) as Vector3
	var left: Vector3 = Vector3.UP.cross(forward)
	var spot := func(v: Vector3) -> Vector3: return base + forward * v.x + Vector3.UP * v.y + left * v.z
	var from: Vector3 = spot.call(shot["eye"])
	var to: Vector3 = spot.call(shot["look"])
	_eye.look_at_from_position(from, to)
	_eye.fov = shot.get("fov", 34.0)
	var lens := CameraAttributesPractical.new()
	var far: float = from.distance_to(to)
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = far + 1.0
	lens.dof_blur_far_transition = far * 1.5
	lens.dof_blur_amount = 0.07
	_eye.attributes = lens
	# A lamp over the photographer's shoulder, and one from behind for the edges.
	for i: int in 2:
		var side: Vector3 = (to - from).cross(Vector3.UP).normalized()
		_flash[i].look_at_from_position(from + side * 2.0 + Vector3.UP * 2.6 if i == 0 else to + (to - from).normalized() * 3.0 - side * 2.5 + Vector3.UP * 3.0, to)
	_eye.current = true
