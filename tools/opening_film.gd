extends Node
## The opening. As a clip with sound:
## godot --path . --fixed-fps 30 --write-movie out.avi --resolution 960x540 res://tools/opening_film.tscn
## or 16 pictures of it in screenshots/opening.png: tools/draw.sh res://tools/opening_film.tscn strip [team]

var _over: bool = false


func _ready() -> void:
	GameSettings.keep_file = true
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var strip: bool = "strip" in words
	RenderingServer.render_loop_enabled = false
	var main := (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(main)
	await get_tree().process_frame
	if words.size() > 1:
		main.settings.team = int(words[1])
		main._open_main_menu()
		await get_tree().process_frame
	main.light.set_quality(1)
	var seats: Array[Transform3D] = _seats(main.arena)
	main.play_opening()
	var gone: bool = _seats(main.arena) != seats
	main.opening.finished.connect(func() -> void: _over = true)
	RenderingServer.render_loop_enabled = not strip
	var who: String = words[1] if words.size() > 1 else ""
	var many: int = 0
	var longest: int = 0
	var sheet: Image = Image.create(480 * 4, 270 * 4, false, Image.FORMAT_RGB8)
	while not _over:
		await get_tree().process_frame
		if _over:
			break
		var began: int = Time.get_ticks_usec()
		main.opening._move_fans(0.0)
		longest = maxi(longest, Time.get_ticks_usec() - began)
		if strip and many < 16 and main.opening._clock >= Opening.END_AT * (many + 0.5) / 16.0:
			await _draw()
			var picture: Image = get_viewport().get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			picture.resize(480, 270)
			sheet.blit_rect(picture, Rect2i(0, 0, 480, 270), Vector2i(many % 4 * 480, many / 4 * 270))
			many += 1
	print("seats taken: %s, given back: %s" % [gone, _seats(main.arena) == seats])
	print("done, the fans took at most %d us a frame" % longest)
	if strip:
		await _draw()
		sheet.save_png(ProjectSettings.globalize_path("res://screenshots/opening%s.png" % who))
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/opening%s_after.png" % who))
	get_tree().quit()


func _seats(arena: ArenaView) -> Array[Transform3D]:
	var all: Array[Transform3D] = []
	for group: Array in arena._groups:
		for i: int in (group[3] as Array).size():
			all.append((group[0] as MultiMesh).get_instance_transform(i))
	return all


func _draw() -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
