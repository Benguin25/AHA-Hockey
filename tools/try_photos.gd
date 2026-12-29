extends "res://tools/player_photos.gd"
## Trial menu and lobby pictures, into screenshots/. Nothing in the game uses them.
## Run: tools/draw.sh res://tools/try_photos.tscn lineup (or low, faceoff)

const TO := "res://screenshots/"


## The ice shader has changed since; leave it as it is.
func _tame() -> void:
	_ice = ShaderMaterial.new()


func _shoot(title: String, from: Vector3, at: Vector3, fov: float, focus: float = 0.0, blur: float = 0.08, roll: float = 0.0) -> void:
	_port.size = Vector2i(1920, 1080)
	_eye.look_at_from_position(from, at)
	_eye.rotate_object_local(Vector3.BACK, deg_to_rad(roll))
	_eye.fov = fov
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = focus + 0.4
	lens.dof_blur_far_transition = focus * 0.9
	lens.dof_blur_amount = blur
	_eye.attributes = lens
	for f: int in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_port.get_texture().get_image().save_png(TO + "try_" + title + ".png")
	print(title, " ", Time.get_ticks_msec())


func _waits(club: int, man: int, at: Vector2, face: float, looks: int, idle_seed: int) -> void:
	var stand := Node3D.new()
	_holder.add_child(stand)
	stand.position = Vector3(at.x, 0, at.y)
	stand.rotation_degrees.y = 180.0 + face
	var view: SkaterView = SkaterView.stand_in(stand)
	view.build(League.club(club), man, looks)
	var idle := IdlePose.new(idle_seed)
	for i: int in 60 + idle_seed * 40:
		view.stand_idle(idle, false, 1.0 / 30.0)


func shot_lineup() -> void:
	_mood(0.10, 0.06, 0.010)
	var clubs: Array[int] = [0, 1, 5]
	for i: int in 4:
		var x: float = (i - 1.5) * 1.55
		if i < 3:
			_waits(clubs[i], i + 1, Vector2(x, 0.0), (1.5 - i) * -6.0, i + 1, i + 1)
			_spot(Vector3(x * 1.2, 3.2, 6.0), Vector3(x, 1.0, 0), 5.0, WARM, 11)
		_spot(Vector3(x, 8, -3.5), Vector3(x, 0.8, 0), 20 if i < 3 else 9, COLD, 8)
	await _shoot("lineup", Vector3(0, 1.15, 9.0), Vector3(0, 1.0, 0), 25, 9.0, 0.06)


func shot_low() -> void:
	# Coming right at you, lit from behind.
	_mood(0.12, 0.05, 0.014)
	_man(0, 1, Vector2(0.0, 0), 12.0, {"speed": 9.5, "sprint": true, "frames": 100})
	_man(1, 2, Vector2(1.9, -2.6), 0.0, {"speed": 9.0, "sprint": true, "frames": 88})
	_spot(Vector3(-4, 6, -8), Vector3(0, 0.9, 0), 40, COLD, 16)
	_spot(Vector3(5, 6, -8), Vector3(0.6, 0.9, 0), 30, COLD, 18)
	_spot(Vector3(-3, 2.6, 6), Vector3(0, 1.1, 0), 7, WARM, 14)
	await _shoot("low", Vector3(-0.7, 0.30, 3.9), Vector3(0.25, 0.95, 0), 36, 3.9, 0.10, -3)


func shot_faceoff() -> void:
	_mood(0.10, 0.04, 0.012)
	_man(0, 1, Vector2(-0.95, 0), 90.0)
	_man(1, 3, Vector2(0.95, 0), -90.0)
	_spot(Vector3(0, 12, -3), Vector3(0, 0, 0), 34, COLD, 14)
	_spot(Vector3(-6, 4, -5), Vector3(-0.8, 1, 0), 26, COLD, 14)
	_spot(Vector3(6, 4, -5), Vector3(0.8, 1, 0), 26, COLD, 14)
	_spot(Vector3(-1, 2.2, 6), Vector3(0, 1.0, 0), 6, WARM, 14)
	await _shoot("faceoff", Vector3(0.0, 0.22, 3.6), Vector3(0, 0.85, 0), 38, 3.6, 0.10)
