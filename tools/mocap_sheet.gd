extends Node
## Every captured movement on our player, sixteen moments of each, in screenshots/clip_*.png.
## Run: godot --path . --windowed --resolution 1280x720 res://tools/mocap_sheet.tscn -- [names]


func _ready() -> void:
	var out: String = ProjectSettings.globalize_path("res://screenshots/")
	var stage := Node3D.new()
	add_child(stage)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	stage.add_child(light)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.55, 0.6, 0.66)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.7
	stage.add_child(world)
	var ground := PlaneMesh.new()
	ground.size = Vector2(3, 3)
	Materials.add(stage, ground, Materials.flat(Color(0.8, 0.85, 0.9), 0.8))
	var rig := PlayerRig.new(stage, "res://assets/models/skater.glb", SkaterView.team_data(0), 0, 0)
	var eye := Camera3D.new()
	add_child(eye)
	eye.current = true
	eye.fov = 40.0
	eye.look_at_from_position(Vector3(2.0, 1.7, -3.6), Vector3(0, 0.95, 0))
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for file: String in DirAccess.get_files_at(Mocap.FOLDER):
		var title: String = file.get_basename()
		if not only.is_empty() and title not in only:
			continue
		var move: Mocap = Mocap.take(title)
		var sheet := Image.create(1280, 1440, false, Image.FORMAT_RGB8)
		for i: int in 16:
			rig.play_clip(move, move.length() * i / 15.0)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var shot: Image = get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			shot = shot.get_region(Rect2i((shot.get_width() - shot.get_height() * 8 / 9) / 2, 0, shot.get_height() * 8 / 9, shot.get_height()))
			shot.resize(320, 360)
			sheet.blit_rect(shot, Rect2i(0, 0, 320, 360), Vector2i(i % 4 * 320, i / 4 * 360))
		sheet.save_png(out + "clip_" + title + ".png")
		print("%s %.2f" % [title, move.length()])
	get_tree().quit()
