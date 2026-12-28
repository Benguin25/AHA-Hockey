extends "res://tools/capture.gd"
## Film strips of the moves with the puck, played with real keys in the real
## game. Run: godot --path . --windowed --resolution 1920x1080 res://tools/moves_look.tscn

const CELL := Vector2i(480, 400)
const FRAMES: int = 8


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await super._ready()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE


func _play() -> void:
	await _wait(0.4)
	await _press("PRACTICE", _main.menu)
	await _wait(0.3)
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 30.0
	for set_up: Array in [["deke", KEY_SPACE, 3], ["toe_drag", KEY_Q, 4], ["spin", KEY_C, 5], ["one_hand", KEY_X, 4], ["backwards", KEY_CTRL, 8]]:
		_main.camera.current = true
		await _wait(0.1)
		# Every one starts from the same spot, or he runs out of ice.
		_main.sim.skaters[_main.seat.skater].pos = Vector2(0.0, 4.0 * -MatchSim.attack_dir(0))
		_tap(KEY_R)
		_point(Vector2(960, 200))
		var back: bool = set_up[0] == "backwards"
		var keys: Array[Key] = [KEY_W]
		if back:
			keys = [KEY_CTRL, KEY_S]
		_hold(keys)
		await _wait(0.8)
		eye.current = true
		_main.hud.visible = false
		if not back:
			_hold([KEY_W, KEY_D])
			_tap(set_up[1])
		var strip: Image = Image.create(CELL.x * 4, CELL.y * 2, false, Image.FORMAT_RGB8)
		for i: int in FRAMES:
			for k: int in int(set_up[2]):
				await get_tree().physics_frame
			get_tree().paused = true
			var s: SkaterState = _main.sim.skaters[_main.seat.skater]
			eye.look_at_from_position(Vector3(s.pos.x + 1.5, 2.6, s.pos.y - 5.5), Vector3(s.pos.x, 0.7, s.pos.y))
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var shot: Image = get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			shot.resize(CELL.y * 16 / 9, CELL.y)
			strip.blit_rect(shot, Rect2i(Vector2i((shot.get_width() - CELL.x) / 2, 0), CELL), Vector2i(i % 4 * CELL.x, i / 4 * CELL.y))
			get_tree().paused = false
		strip.save_png(_out + "move_%s.png" % set_up[0])
		var s: SkaterState = _main.sim.skaters[_main.seat.skater]
		print("%s: carrier %d, backwards %s, %.1f m/s" % [set_up[0], _main.sim.puck.carrier, s.backskating, s.vel.length()])
		_main.hud.visible = true
		_hold([])
		await _wait(0.3)
	get_tree().quit()
