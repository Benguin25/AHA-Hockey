extends "res://tools/try_photos.gd"
## The pictures of the modes under PLAY (match, duel, shootout, pond) and of the main menu, all but
## Online and Tutorial, into assets/menu.
## Run: tools/draw.sh res://tools/cover_photos.tscn match duel ... (nothing is all of them). DRAFT=1 is small and quick.

const TALL := Vector2i(642, 1214)
const SMALL := Vector2i(556, 912)
const WIDE_ONE := Vector2i(1306, 1126)
const RED_LIGHT := Color(1.0, 0.42, 0.34)

## Both hands on the stick the way real arms can do it, for pictures from close by. The pose of
## play twists his forearms further than arms go, which nobody sees from the camera of a game.
## Blade x and z, top hand from the chest x, y, z, between the hands, elbows out, back forward and turned.
const LOW: Array[float] = [0.55, -1.04, -0.19, -0.65, -0.05, 0.46, 0.74, 0.05, 0.95, -0.28]

var _size: Vector2i = TALL


func _take_all() -> void:
	for title: String in ["match", "duel", "shootout", "play", "pro", "season", "roster", "practice", "settings", "pond"]:
		if _only.is_empty() or title in _only:
			_clear()
			_size = TALL if title in ["match", "duel", "shootout", "pond"] else WIDE_ONE if title == "play" else SMALL
			await call("cover_" + title)


func _take(title: String, from: Vector3, at: Vector3, fov: float, focus: float, blur: float = 0.08, roll: float = 0.0) -> void:
	_port.size = _size / 3 if OS.has_environment("DRAFT") else _size
	_eye.look_at_from_position(from, at)
	_eye.rotate_object_local(Vector3.BACK, deg_to_rad(roll))
	_eye.fov = fov
	_eye.near = 0.03
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = focus + 0.5
	lens.dof_blur_far_transition = focus * 0.9
	lens.dof_blur_amount = blur
	_eye.attributes = lens
	# Drawing is slow without a graphics card, so only what the fog and the shadows need.
	for f: int in (4 if OS.has_environment("DRAFT") else 8):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = _port.get_texture().get_image()
	if OS.has_environment("DRAFT"):
		picture.save_png(TO + "cover_" + title + ".png")
	else:
		picture.save_jpg(OUT + title + ".jpg", 0.9)
	print(title, " ", Time.get_ticks_msec())


func _hold_well(view: SkaterView, how: Array[float]) -> void:
	view._pose.tip = Vector3(how[0], 0, how[1])
	view._pose.grip = Vector3(how[2], how[3], how[4])
	view._pose.hands_apart = how[5]
	view._pose.chest = Vector3(how[8], how[9], 0)
	view._bend_body()
	view._bend_legs()
	view._dt = 10.0
	for i: int in 2:
		view._elbows = Vector2.ZERO
		view._rig.elbow_out = Vector2(how[6], how[7])
		view._bend_arms()
	view._fit_blade()


func cover_match() -> void:
	# Over one centre's shoulder at the other.
	_mood(0.10, 0.04, 0.012)
	_scene.faceoff = true
	_hold_well(_man(0, 1, Vector2(-1.1, 0), 90.0), LOW)
	_hold_well(_man(1, 3, Vector2(1.1, 0), -90.0), LOW)
	_scene.faceoff = false
	_spot(Vector3(0, 12, -3), Vector3(0, 0, 0), 30, COLD, 14)
	_spot(Vector3(6, 5, -5), Vector3(0.8, 1, 0), 26, COLD, 14)
	_spot(Vector3(-6, 4, -4), Vector3(-0.8, 1, 0), 22, COLD, 14)
	_spot(Vector3(-3, 2.6, 5), Vector3(0.8, 1.2, 0), 7, WARM, 12)
	await _take("match", Vector3(-1.45, 0.60, 2.7), Vector3(0.70, 0.86, 0.0), 38, 3.4)


func cover_duel() -> void:
	_mood(0.10, 0.045, 0.012)
	_man(1, 2, Vector2(0.55, -3.2), 8.0, {"speed": 9.0, "sprint": true, "frames": 97})
	_man(0, 1, Vector2(-0.55, 0.3), 180.0, {"speed": 0.0})
	_spot(Vector3(4, 8, -10), Vector3(0.4, 0.8, -3.0), 38, COLD, 14)
	_spot(Vector3(-5, 7, -7), Vector3(-0.4, 1.0, 0.2), 26, COLD, 14)
	_spot(Vector3(2.5, 2.4, 4), Vector3(0.6, 1.1, -3.0), 9, WARM, 12)
	await _take("duel", Vector3(-0.35, 0.55, 3.7), Vector3(0.0, 1.02, -1.5), 40, 5.0)


func cover_shootout() -> void:
	_mood(0.10, 0.04, 0.012)
	var end: float = -_main.sim.rink.goal_line_z()
	var goalie: GoalieView
	for view: GoalieView in _main._goalie_views:
		if view.global_position.z < 0.0 or goalie == null:
			goalie = view
	if goalie.get_parent() != self:
		goalie.reparent(self)
	goalie.visible = true
	for i: int in 30:
		goalie.show_state(1.0, Vector3(0.4, 0.0, end + 6.0), 1.0 / 60.0)
	end = signf(goalie.global_position.z) * absf(end)
	var out: float = -signf(end)
	_man(0, 0, Vector2(0.55 * out, end + out * 6.6), 180.0 if end < 0.0 else 0.0, {"speed": 6.0, "frames": 97})
	_spot(Vector3(5, 10, end + out * 2.0), Vector3(0, 0.8, end + out * 1.0), 30, COLD, 14)
	_spot(Vector3(-5, 8, end + out * 3.0), Vector3(0.5 * out, 1.0, end + out * 6.6), 30, COLD, 14)
	_spot(Vector3(2.0 * out, 3, end + out * 12.0), Vector3(0, 0.8, end + out * 1.0), 9, WARM, 10)
	await _take("shootout", Vector3(-0.35 * out, 0.45, end + out * 10.2), Vector3(0.42 * out, 1.0, end + out * 5.0), 38, 5.0, 0.05)


func cover_play() -> void:
	_mood(0.12, 0.05, 0.012)
	_man(0, 1, Vector2(0.15, 0), 12.0, {"speed": 9.5, "sprint": true, "frames": 100})
	_man(1, 2, Vector2(1.75, -2.4), 0.0, {"speed": 9.0, "sprint": true, "frames": 88})
	_man(1, 4, Vector2(-1.9, -4.4), 8.0, {"speed": 8.0, "frames": 60})
	_spot(Vector3(-4, 6, -8), Vector3(0, 0.9, 0), 38, COLD, 16)
	_spot(Vector3(5, 6, -8), Vector3(0.6, 0.9, 0), 28, RED_LIGHT, 18)
	_spot(Vector3(-3, 2.6, 6), Vector3(0, 1.1, 0), 9, WARM, 14)
	await _take("play", Vector3(-0.6, 0.30, 4.1), Vector3(0.22, 1.0, 0), 30, 4.1, 0.10, -3)


func cover_pro() -> void:
	# Your back, your name, and the whole building in front of you.
	_mood(0.12, 0.04, 0.010)
	_man(0, 1, Vector2(0, 0), 180.0)
	_spot(Vector3(3, 9, -9), Vector3(0, 1, 0), 40, COLD, 12)
	_spot(Vector3(-4, 9, -9), Vector3(0, 1, 0), 30, COLD, 12)
	_spot(Vector3(-2, 3.2, 5), Vector3(0, 1.3, 0), 5, WARM, 12)
	await _take("pro", Vector3(0.55, 0.75, 3.3), Vector3(0.05, 1.18, 0), 38, 3.3, 0.05)


func cover_season() -> void:
	_mood(0.10, 0.05, 0.012)
	for i: int in 5:
		var x: float = i * 0.95
		_scene.faceoff = true
		_hold_well(_man(0, i, Vector2(x, -i * 1.15), -12.0, {"id": [1, 4, 2, 3, 0][i], "left": false}), LOW)
		_scene.faceoff = false
		_spot(Vector3(x + 1, 9, -5 - i * 1.15), Vector3(x, 1, -i * 1.15), 15, COLD, 8)
	_spot(Vector3(-4, 3, 6), Vector3(0.6, 1.2, -0.5), 7, WARM, 16)
	await _take("season", Vector3(-1.35, 0.95, 3.0), Vector3(0.62, 0.86, -0.8), 38, 3.4, 0.05)


func cover_roster() -> void:
	_mood(0.10, 0.05, 0.012)
	var clubs: Array[int] = [0, 1, 5]
	for i: int in 3:
		var x: float = (i - 1) * 0.92
		_waits(clubs[i], i + 1, Vector2(x, -0.5 if i != 1 else 0.0), (1 - i) * -12.0, i + 1, i + 1)
		_spot(Vector3(x * 1.4, 7, -5), Vector3(x, 1.1, 0), 20, COLD, 10)
	_spot(Vector3(-1.5, 2.8, 6), Vector3(0, 1.2, 0), 7, WARM, 14)
	await _take("roster", Vector3(0, 1.0, 4.6), Vector3(0, 1.06, 0), 32, 4.6, 0.06)


func cover_practice() -> void:
	_mood(0.10, 0.045, 0.012)
	_man(1, 1, Vector2(0, 0), 62.0, {"windup": 0.95, "speed": 1.0})
	_spot(Vector3(-4, 7, -6), Vector3(0, 0.9, 0), 34, COLD, 13)
	_spot(Vector3(5, 6, -5), Vector3(0, 0.9, 0), 24, RED_LIGHT, 13)
	_spot(Vector3(1.5, 2.6, 5), Vector3(0, 1.0, 0), 8, WARM, 13)
	await _take("practice", Vector3(0.5, 0.28, 4.3), Vector3(0.05, 1.0, 0), 33, 4.3, 0.08, 3)


func cover_settings() -> void:
	# His gloves on the stick.
	_mood(0.10, 0.05, 0.012)
	_scene.faceoff = true
	_hold_well(_man(0, 4, Vector2(0, 0), -35.0), LOW)
	_scene.faceoff = false
	_spot(Vector3(-3, 5, -4), Vector3(0, 1.1, 0), 26, COLD, 14)
	_spot(Vector3(3, 4, -3), Vector3(0, 1.1, 0), 16, COLD, 14)
	_spot(Vector3(1.6, 2.2, 4), Vector3(0, 1.1, 0), 6, WARM, 14)
	await _take("settings", Vector3(-0.55, 0.85, 2.4), Vector3(0.0, 0.92, 0.3), 38, 2.2, 0.08)


func cover_pond() -> void:
	_main.settings.kind = GameSettings.Kind.POND
	_main.process_mode = Node.PROCESS_MODE_INHERIT
	_main.start(false)
	for i: int in 5:
		await get_tree().process_frame
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.hud.visible = false
	_main._players.visible = false
	_main.officials.visible = false
	_scene.rink = _main.sim.rink
	_env.volumetric_fog_enabled = false
	_env.adjustment_contrast = 1.12
	_env.glow_intensity = 0.7
	for i: int in 3:
		_main.light._lamps[i].light_energy = [0.42, 0.16, 0.16][i]
	_env.ambient_light_energy = 0.34
	var z: float = -_main.sim.rink.half_length() + 9.0
	_man(1, 1, Vector2(0.35, z), 14.0, {"speed": 8.0, "sprint": true, "frames": 97})
	_man(0, 2, Vector2(-1.3, z - 3.2), 5.0, {"speed": 7.0, "frames": 80})
	_spot(Vector3(-6, 5, z - 5), Vector3(0.2, 1, z), 12, Color(1.0, 0.72, 0.4), 16)
	_spot(Vector3(4, 3, z + 5), Vector3(0.3, 1.1, z), 3.5, WARM, 14)
	await _take("pond", Vector3(-0.35, 0.40, z + 4.3), Vector3(0.24, 1.22, z), 40, 4.3, 0.03, -2)
