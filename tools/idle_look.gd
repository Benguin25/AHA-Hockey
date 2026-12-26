extends Node
## The men of the menus up close: a front view, one man large, and a strip of the
## idle movement over time. Run: godot --path . --windowed --resolution 1920x1080
## res://tools/idle_look.tscn -- [name] [club] [jersey]


func _ready() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = ProjectSettings.globalize_path("res://screenshots/") + (words[0] if words.size() > 0 else "idle")
	var club: int = int(words[1]) if words.size() > 1 else 0
	var wear: int = int(words[2]) if words.size() > 2 else 0
	var back := ColorRect.new()
	back.color = Color(0.10, 0.13, 0.18)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var men := MenuMen.new()
	back.add_child(men)
	men.build()
	men.dress(0, club, wear as League.Wear)
	men.dress(1, posmod(club + 1, League.size()), League.Wear.AWAY)
	men.open()
	await _wait(0.6)
	await _shoot(out + "_both.png")
	var eye: Camera3D = men._port.get_camera_3d()
	eye.fov = 26
	eye.look_at_from_position(Vector3(-1.41, 1.15, 4.7), Vector3(-1.78, 0.98, 0.2))
	await _wait(0.1)
	await _shoot(out + "_one.png")
	eye.fov = 11
	eye.look_at_from_position(Vector3(-1.35, 1.6, 4.0), Vector3(-1.78, 1.52, 0.2))
	await _wait(0.1)
	await _shoot(out + "_head.png")
	eye.fov = 26
	eye.look_at_from_position(Vector3(-3.6, 1.35, -3.9), Vector3(-1.78, 0.98, 0.2))
	await _wait(0.1)
	await _shoot(out + "_back.png")
	eye.look_at_from_position(Vector3(-1.35, 1.0, 4.9), Vector3(-1.78, 0.98, 0.2))
	var acts: Array[IdlePose.Act] = [IdlePose.Act.TAP, IdlePose.Act.BOTH_HANDS, IdlePose.Act.SHOULDERS]
	for i: int in 3:
		men._men[0].idle.start(acts[i])
		await _wait([0.2, 2.0, 0.6][i])
		await _shoot("%s_act%d.png" % [out, i])
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shoot(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
