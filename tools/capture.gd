extends Node
## Plays the real game through fake key presses and mouse moves, and saves
## screenshots to screenshots/. Run it with tools/screenshots.ps1.

var _main: Main
var _out: String = ""
var _keys: Array[Key] = []
var _cursor := Vector2.ZERO


func _ready() -> void:
	_out = ProjectSettings.globalize_path("res://screenshots/")
	DirAccess.make_dir_recursive_absolute(_out)
	# Keeps Godot from importing the pictures into the project.
	FileAccess.open(_out + ".gdignore", FileAccess.WRITE).close()
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	# A real cursor drifting over the window must not disturb the script.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play.call_deferred()


func _play() -> void:
	# The window sends its own mouse event on opening, so point after that.
	await _wait(0.5)
	_point(Vector2(960, 300))
	await _wait(0.2)
	await _shot("01_start")

	_hold([KEY_W])
	await _wait(1.0)
	await _shot("02_carrying")
	_hold([KEY_W, KEY_SHIFT, KEY_D])
	await _wait(0.5)
	await _shot("03_turning")
	_hold([KEY_W, KEY_A])
	await _until_past(-14.0)

	# Wrist shot, top left.
	_aim_at_net(Vector2(-0.6, 0.9))
	await _wait(0.1)
	await _shot("04_aiming")
	_aim_at_net(Vector2(-0.6, 0.9))
	_click(true)
	await _wait(0.05)
	_aim_at_net(Vector2(-0.6, 0.9))
	_click(false)
	await _wait(0.25)
	await _shot("05_wrist_shot")
	await _wait(0.5)
	await _shot("06_after_shot")
	_hold([])
	await _wait(3.2)

	# Slap shot, from a few strides back.
	_hold([KEY_S])
	while _main.sim.skaters[0].pos.y < -12.0:
		await get_tree().physics_frame
	_hold([KEY_W])
	await _wait(0.5)
	_hold([])
	_tap(KEY_R)
	_aim_at_net(Vector2(0.5, 0.3))
	await _wait(0.2)
	_aim_at_net(Vector2(0.5, 0.3))
	_click(true)
	await _wait(0.7)
	await _shot("07_slap_windup")
	_aim_at_net(Vector2(0.5, 0.3))
	_click(false)
	await _wait(0.6)
	await _shot("08_after_slap")

	await _wait(2.0)
	print("fps while playing: %d" % Engine.get_frames_per_second())
	# Back to our own end, into the corner boards.
	_hold([KEY_S, KEY_SHIFT])
	await _wait(3.0)
	_tap(KEY_R)
	await _shot("09_heading_back")
	_hold([KEY_S])
	await _wait(4.0)
	await _shot("10_own_end")
	_hold([])

	_tap(KEY_F1)
	await _wait(0.4)
	await _shot("11_tuning_panel")
	await _drag_first_slider()
	await _shot("12_slider_moved")
	# Undo puts the saved values back, so this Save changes no numbers.
	await _press("Undo unsaved changes")
	print("cruise_speed after undo: %f" % _main.sim.tuning.cruise_speed)
	await _press("Save to file")
	await _shot("13_saved")
	print("score %s, goals %d, shots %d, fps %d" % [_main.sim.score, _main.hud.goals, _main.hud.shots,
		Engine.get_frames_per_second()])
	get_tree().quit()


func _drag_first_slider() -> void:
	var slider := _main.panel.find_child("cruise_speed", true, false) as HSlider
	var box: Rect2 = slider.get_global_rect()
	var before: float = _main.sim.tuning.cruise_speed
	_point(box.position + Vector2(box.size.x * 0.8, box.size.y * 0.5))
	_click(true)
	await _wait(0.1)
	_click(false)
	await _wait(0.1)
	print("cruise_speed slider: %f -> %f" % [before, _main.sim.tuning.cruise_speed])


func _press(text: String) -> void:
	for node: Node in _main.panel.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == text:
			_point(button.get_global_rect().get_center())
			_click(true)
			await _wait(0.05)
			_click(false)
			await _wait(0.1)


func _until_past(z: float) -> void:
	for i: int in 600:
		if _main.sim.skaters[0].pos.y < z:
			return
		await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + file + ".png")
	var s: SkaterState = _main.sim.skaters[0]
	print("%s: skater %s %.1f m/s, puck %s carrier %d, score %s" % [
		file, s.pos, s.vel.length(), _main.sim.puck.pos, _main.sim.puck.carrier, _main.sim.score])


func _hold(keys: Array[Key]) -> void:
	for key: Key in _keys:
		if key not in keys:
			_key(key, false)
	for key: Key in keys:
		if key not in _keys:
			_key(key, true)
	_keys = keys


func _tap(key: Key) -> void:
	_key(key, true)
	_key(key, false)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _click(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = _cursor
	event.global_position = _cursor
	Input.parse_input_event(event)


## Moves the fake cursor to a point given in 1920x1080 view coordinates.
func _point(at: Vector2) -> void:
	_cursor = get_viewport().get_screen_transform() * at
	var event := InputEventMouseMotion.new()
	event.position = _cursor
	event.global_position = _cursor
	Input.parse_input_event(event)


## Points where a person would to hit this spot on the net, given the assist.
func _aim_at_net(spot: Vector2) -> void:
	var assist: float = (load("res://tuning/camera.tres") as CameraTuning).net_aim_assist
	_point(_main.camera.unproject_position(
		Vector3(spot.x * assist, spot.y * assist, -_main.sim.rink.goal_line_z())))
