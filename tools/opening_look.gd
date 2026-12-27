extends Node
## A film strip of the opening, into screenshots/opening.png.
## Run: godot --path . --fixed-fps 60 --windowed --resolution 960x540 res://tools/opening_look.tscn
## With --headless it only checks that the opening ends, and that a key or a click skips it.
## Add "-- crowd" to see the stands too, which is very slow without a graphics card.

const COLUMNS: int = 4
const CELL := Vector2i(480, 270)
const TIMES: Array[float] = [0.25, 0.7, 1.05, 1.25, 1.35, 1.6, 1.9, 2.2, 2.5, 2.6, 2.75, 3.6]


func _ready() -> void:
	GameSettings.keep_file = true
	# Drawing is only switched on for the pictures. This needs --fixed-fps.
	RenderingServer.render_loop_enabled = false
	var main := (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(main)
	await get_tree().process_frame
	main.light.set_quality(1)
	if "crowd" not in OS.get_cmdline_user_args():
		for node: Node in main.arena.find_children("*", "MultiMeshInstance3D", true, false):
			(node as Node3D).visible = node is GlassShards
	main.play_opening()
	var strip: Image = Image.create(CELL.x * COLUMNS, CELL.y * ceili(float(TIMES.size()) / COLUMNS), false, Image.FORMAT_RGB8)
	for i: int in TIMES.size() if DisplayServer.get_name() != "headless" else 0:
		while main.opening != null and main.opening._clock < TIMES[i]:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		var picture: Image = get_viewport().get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(CELL.x, CELL.y)
		strip.blit_rect(picture, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % COLUMNS * CELL.x, i / COLUMNS * CELL.y))
		strip.save_png(ProjectSettings.globalize_path("res://screenshots/opening.png"))
	while main.opening != null:
		await get_tree().process_frame
	print("menu is back: %s" % main.menu.visible)
	# And again, skipped with a key and then with a click.
	for press: InputEvent in [InputEventKey.new(), InputEventMouseButton.new()]:
		main.play_opening()
		for i: int in 40:
			await get_tree().process_frame
		if press is InputEventKey:
			(press as InputEventKey).keycode = KEY_ESCAPE
		else:
			(press as InputEventMouseButton).button_index = MOUSE_BUTTON_LEFT
		press.set("pressed", true)
		Input.parse_input_event(press)
		for i: int in 3:
			await get_tree().process_frame
		print("%s skips it: %s, menu is back: %s" % [press.get_class(), main.opening == null, main.menu.visible])
	get_tree().quit()
