extends Node
## Films one of the ideas for the opening. Run through movie mode:
## godot --path . --fixed-fps 30 --write-movie out.avi --resolution 960x540 res://tools/opening_film.tscn -- 1|2|3 [strip]


func _ready() -> void:
	GameSettings.keep_file = true
	var strip: bool = "strip" in OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var main := (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(main)
	await get_tree().process_frame
	main.light.set_quality(1)
	main.menu.visible = false
	var mock := OpeningMock.new()
	mock.which = int(OS.get_cmdline_user_args()[0])
	mock.main = main
	main.opening = mock
	main.add_child(mock)
	mock.build(main.sim)
	main.officials.visible = false
	main._put_on_stage(main.sim)
	RenderingServer.render_loop_enabled = not strip
	print("film from %d" % Engine.get_process_frames())
	var many: int = 0
	var sheet: Image = Image.create(480 * 4, 270 * 4, false, Image.FORMAT_RGB8)
	while not mock.ended:
		await get_tree().process_frame
		if strip and many < 16 and mock._clock >= mock.end_at * (many + 0.5) / 16.0:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			var picture: Image = get_viewport().get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			picture.resize(480, 270)
			sheet.blit_rect(picture, Rect2i(0, 0, 480, 270), Vector2i(many % 4 * 480, many / 4 * 270))
			many += 1
			print("picture %d at %d ms" % [many, Time.get_ticks_msec()])
	print("film to %d" % Engine.get_process_frames())
	if strip:
		sheet.save_png(ProjectSettings.globalize_path("res://screenshots/opening_mock_%d.png" % mock.which))
	get_tree().quit()
