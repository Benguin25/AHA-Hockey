extends Node
## Plays the real game through fake key presses and mouse moves, and saves
## screenshots to screenshots/. Run it with tools/screenshots.ps1.

var _main: Main
var _out: String = ""
var _keys: Array[Key] = []
var _cursor := Vector2.ZERO
## How often the puck and our skater were on screen during play.
var _frames: int = 0
var _puck_seen: int = 0
var _me_seen: int = 0
var _slowest: float = 0.0
var _loudest: float = -200.0


func _ready() -> void:
	# His own keys and settings stay as they are, and the usual keys work here.
	GameSettings.keep_file = true
	_out = ProjectSettings.globalize_path("res://screenshots/")
	DirAccess.make_dir_recursive_absolute(_out)
	# Keeps Godot from importing the pictures into the project.
	FileAccess.open(_out + ".gdignore", FileAccess.WRITE).close()
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	# A real cursor drifting over the window must not disturb the script.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play.call_deferred()


func _process(delta: float) -> void:
	if _main == null or _main.menu.visible or _main.sim.phase != MatchSim.Phase.PLAY or _main.sim.config.periods == 0:
		return
	_frames += 1
	_loudest = maxf(_loudest, AudioServer.get_bus_peak_volume_left_db(0, 0))
	var view: Rect2 = get_viewport().get_visible_rect()
	var me: Vector2 = _main.sim.skaters[_main.seat.skater].pos
	_puck_seen += int(view.has_point(_main.camera.unproject_position(_main.sim.puck.pos)))
	_me_seen += int(view.has_point(_main.camera.unproject_position(Vector3(me.x, 0.8, me.y))))
	_slowest = maxf(_slowest, delta)


## Says where each one-timer was heading when it left the stick.
func _physics_process(_delta: float) -> void:
	if _main == null or _main.sim == null or _main.menu.visible:
		return
	for e: SimEvent in _main.sim.events:
		if e.type == SimEvent.SHOT and e.detail == "one_timer" and _main.sim.skaters[e.skater].team == 0:
			var rink: RinkSpec = _main.sim.rink
			var at: Vector3 = rink.crossing(_main.sim.puck.pos, _main.sim.puck.vel, -1.0, _main.sim.tuning.gravity)
			var net: Vector2 = _main.camera.unproject_position(Vector3(0, 0, -rink.goal_line_z()))
			print("one-timer: cursor %+.0f px from the middle of the net, aimed at %s, crosses the line at %s, on net %s" % [
				_main._keys.cursor.x - net.x, _main._net_point(), at, rink.in_net_mouth(at)])


func _play() -> void:
	# The window sends its own mouse event on opening, so point after that.
	await _wait(0.5)
	await _shot("00_menu")
	await _press("Settings", _main.menu)
	await _shot("00_menu_settings")
	_tap(KEY_ESCAPE)
	await _wait(0.1)
	await _press("PLAY", _main.menu)
	await _shot("00_menu_teams")
	await _press("Next", _main.menu)
	await _shot("00_menu_match")
	for i: int in 3:
		_tap(KEY_ESCAPE)
		await _wait(0.1)
	await _press("Settings", _main.menu)
	await _press("Controls", _main.menu)
	await _shot("00_menu_controls")
	for i: int in 2:
		_tap(KEY_ESCAPE)
		await _wait(0.1)
	await _press("Practice", _main.menu)
	await _wait(0.2)
	await _practice()
	_tap(KEY_ESCAPE)
	await _wait(0.1)
	await _shot("07_paused")
	await _press("NEW GAME", _main.menu)
	for i: int in 3:
		await _wait([1.2, 2.4, 2.2][i])
		await _shot("07_intro_%d" % i)
	_click(true)
	_click(false)
	await _wait(0.1)
	await _game()
	await _tuning_panel()
	print("fps %d, slowest frame %.0f ms (screenshots included), puck on screen %.1f%%, me on screen %.1f%%, loudest sound %.1f dB" % [
		Engine.get_frames_per_second(), _slowest * 1000.0, 100.0 * _puck_seen / _frames, 100.0 * _me_seen / _frames, _loudest])
	get_tree().quit()


## Skate in with two teammates, pass, one-timer, then a shot of our own.
func _practice() -> void:
	_point(Vector2(960, 300))
	_tap(KEY_R)
	_hold([KEY_W])
	await _wait(1.0)
	await _shot("01_practice")
	await _until_past(-12.0)
	for i: int in 3:
		_hold([])
		await _wait(0.5)
		_point_at_mate()
		await _wait(0.1)
		await _shot("02_pass_aim_%d" % i)
		_point_at_mate()
		_click(true, MOUSE_BUTTON_RIGHT)
		await _wait(0.1)
		_click(false, MOUSE_BUTTON_RIGHT)
		await _wait(0.03)
		# The last one leaves the cursor on the passer's target: it must still go on net.
		if i < 2:
			_aim_at_net(Vector2(-0.6 if i == 0 else 0.6, 0.8))
		_click(true)
		await _wait(0.15)
		await _shot("03_one_timer_ready_%d" % i)
		await _wait(0.45)
		await _shot("04_one_timer_hit_%d" % i)
		_click(false)
		await _wait(2.5)
		_tap(KEY_R)
		await _wait(0.3)
	_hold([KEY_W])
	_tap(KEY_R)
	await _wait(0.4)
	_tap(KEY_SPACE)
	await _wait(0.2)
	await _shot("05_deke")
	_hold([])
	_aim_at_net(Vector2(0.6, 0.9))
	_click(true)
	await _wait(0.05)
	_click(false)
	await _wait(0.2)
	await _shot("06_shot")
	await _wait(0.4)
	await _shot("07_after_shot")


## A faceoff, then a stretch of real play where we chase, check, pass and shoot.
func _game() -> void:
	_hold([])
	await _wait(0.4)
	await _shot("08_faceoff")
	while _main.sim.phase == MatchSim.Phase.FACEOFF:
		if _main.sim.faceoff_timer < -0.05:
			_click(true)
			_click(false)
		await get_tree().physics_frame
	await _shot("09_after_draw")
	for i: int in 60:
		var sim: MatchSim = _main.sim
		var me: SkaterState = sim.skaters[_main.seat.skater]
		var mine: bool = sim.puck.carrier == me.id
		var to: Vector2 = (Vector2(0, -20) if mine else sim.puck.flat_pos()) - me.pos
		var keys: Array[Key] = []
		if absf(to.x) > 1.0:
			keys.append(KEY_D if to.x > 0.0 else KEY_A)
		if absf(to.y) > 1.0:
			keys.append(KEY_S if to.y > 0.0 else KEY_W)
		_hold(keys)
		if mine and me.pos.y < -14.0:
			_aim_at_net(Vector2(0.6, 0.8))
			_click(true)
			await _wait(0.05)
			_click(false)
		elif mine and i % 4 == 0:
			_point_at_mate()
			_click(true, MOUSE_BUTTON_RIGHT)
			await _wait(0.05)
			_click(false, MOUSE_BUTTON_RIGHT)
		elif not mine and to.length() < 3.5:
			_tap(KEY_SPACE if i % 2 == 0 else KEY_E)
			_click(true)
			_click(false)
		await _wait(0.4)
		if i % 6 == 0:
			await _shot("1%d_game" % (i / 6))
	_hold([])


func _point_at_mate() -> void:
	var best: SkaterState = null
	for s: SkaterState in _main.sim.skaters:
		if s.id != _main.seat.skater and s.team == 0 and (best == null or s.pos.y < best.pos.y):
			best = s
	_point(_main.camera.unproject_position(Vector3(best.pos.x, 0, best.pos.y)))


func _tuning_panel() -> void:
	_tap(KEY_F1)
	await _wait(0.4)
	await _drag_first_slider()
	await _shot("20_tuning_panel")
	# Undo puts the saved values back, so this Save changes no numbers.
	await _press("Undo unsaved changes")
	print("cruise_speed after undo: %f" % _main.sim.tuning.cruise_speed)
	await _press("Save to file")
	_tap(KEY_F1)
	print("team 0 stats: shots %s passes %s/%s hits %s" % [_main.stats.shots, _main.stats.passes_done,
		_main.stats.passes, _main.stats.hits])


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


func _press(text: String, parent: Node = _main.panel) -> void:
	var found: bool = false
	for node: Node in parent.find_children("*", "Button", true, false):
		var button := node as Button
		if text.to_lower() in [button.text.to_lower(), button.accessibility_name.to_lower()] and button.is_visible_in_tree():
			found = true
			_point(button.get_global_rect().get_center())
			# A hand never moves and clicks in the same frame.
			await _wait(0.05)
			_click(true)
			await _wait(0.05)
			_click(false)
			await _wait(0.1)
	if not found:
		printerr("NO BUTTON CALLED " + text)


func _until_past(z: float) -> void:
	for i: int in 600:
		if _main.sim.skaters[_main.seat.skater].pos.y < z:
			return
		await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + file + ".png")
	var s: SkaterState = _main.sim.skaters[_main.seat.skater]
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


func _click(pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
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
	var t: CameraTuning = load("res://tuning/camera.tres") as CameraTuning
	var rink: RinkSpec = _main.sim.rink
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var part := Vector2(spot.x / (rink.net_width * 0.5 - t.shot_inset), 1.0 - 2.0 * spot.y / (rink.net_height - t.shot_inset))
	part = part.clampf(-1.0, 1.0)
	part = Vector2(signf(part.x) * pow(absf(part.x), 1.0 / t.shot_corners), signf(part.y) * pow(absf(part.y), 1.0 / t.shot_corners))
	var net: Rect2 = Aiming.net_on_screen(_main.camera, screen, -1.0, rink, t)
	_point(net.get_center() + part * net.size * 0.5 * t.shot_reach)
