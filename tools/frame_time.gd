extends Node
## How long one picture takes to draw, always from the same spots with the game frozen,
## so two versions can be compared.
## Run: godot --path . --windowed --resolution 1920x1080 res://tools/frame_time.tscn

const HOMES: Array[int] = [0, 9, 23]
const FRAMES: int = 240
## Where the puck is in each shot. The last one is up at the roof instead.
const PUCKS: Array[Vector2] = [Vector2(0, 0), Vector2(6, -22), Vector2(-9, 14)]

var _main: Main


func _ready() -> void:
	GameSettings.keep_file = true
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	await get_tree().process_frame
	AudioServer.set_bus_mute(0, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var port: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	var all := PackedFloat32Array()
	var cards := PackedFloat32Array()
	for home: int in HOMES:
		_main.settings.team = home
		_main.settings.foe = (home + 5) % League.size()
		_main.settings.away = false
		_main.process_mode = Node.PROCESS_MODE_INHERIT
		_main.start(false)
		for i: int in 60:
			await get_tree().process_frame
		_main.process_mode = Node.PROCESS_MODE_DISABLED
		_main.light.set_quality(2)
		for shot: int in PUCKS.size() + 1:
			if shot < PUCKS.size():
				_main.camera.setup(_main._camera_tuning, _main._attack_dir(), PUCKS[shot])
			else:
				_main.roof.show_board(true)
				_main.camera.look_at_from_position(Vector3(9, 2.0, 20), Vector3(0, 11, -14))
			for i: int in 40:
				await get_tree().process_frame
			var gpu: float = 0.0
			var began: int = Time.get_ticks_usec()
			for i: int in FRAMES:
				await get_tree().process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(port)
			var each: float = (Time.get_ticks_usec() - began) / 1000.0 / FRAMES
			all.append(each)
			cards.append(gpu / FRAMES)
			print("home %d shot %d: %.2f ms a frame, card %.2f ms, %d draw calls" % [home, shot, each, gpu / FRAMES,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		_main.roof.show_board(false)
	var sums := Vector2.ZERO
	for i: int in all.size():
		sums += Vector2(all[i], cards[i]) / all.size()
	print("ALL: %.2f ms a frame, card %.2f ms" % [sums.x, sums.y])
	get_tree().quit()
