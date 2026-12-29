class_name KitPrint
extends RefCounted
## Prints a player's name and number onto a picture for the back of his jersey.

const SIZE: int = 512
const LETTER: int = 128

static var _done: Dictionary[String, Texture2D] = {}


## Puts the print on the material as soon as it has been drawn (a frame or two).
static func put_on(material: ShaderMaterial, host: Node, team: TeamData, index: int) -> void:
	var who: String = team.player_names[index % team.player_names.size()]
	var number: int = team.player_numbers[index % team.player_numbers.size()]
	material.set_shader_parameter("letter_there", 1.0 if team.letters.has(index) else 0.0)
	if team.letters.has(index):
		_put_letter(material, host, team, index)
	var key: String = "%s %d %s %s %s" % [who, number, team.short_name, team.print_colour, team.print_edge]
	material.set_meta(&"print", key)
	if not _done.has(key):
		if DisplayServer.get_name() == "headless":
			return
		_done[key] = await _draw(host, team, who, number)
	# He may have been given another name while this one was being drawn.
	if material.get_meta(&"print") == key:
		material.set_shader_parameter("back_print", _done[key])


## The captain's C, or an A.
static func _put_letter(material: ShaderMaterial, host: Node, team: TeamData, index: int) -> void:
	var key: String = "letter %s %s %s" % [team.letters[index], team.print_colour, team.print_edge]
	if not _done.has(key):
		if DisplayServer.get_name() == "headless":
			return
		var page: SubViewport = _page(host, LETTER)
		_text(page, team.letters[index], "res://assets/fonts/SairaCondensed-ExtraBold.ttf", 118, Rect2(0, -28, LETTER, LETTER + 56), team, 14)
		_done[key] = await _take(page)
	material.set_shader_parameter("letter_print", _done[key])


static func _draw(host: Node, team: TeamData, who: String, number: int) -> Texture2D:
	var page: SubViewport = _page(host, SIZE)
	_text(page, who, "res://assets/fonts/BarlowCondensed-Bold.ttf", 82, Rect2(0, 6, SIZE, 100), team, 0)
	_text(page, str(number), "res://assets/fonts/SairaCondensed-ExtraBold.ttf", 372, Rect2(0, 72, SIZE, 420), team, 20)
	return await _take(page)


static func _page(host: Node, size: int) -> SubViewport:
	var page := SubViewport.new()
	page.size = Vector2i(size, size)
	page.transparent_bg = true
	page.disable_3d = true
	page.render_target_update_mode = SubViewport.UPDATE_ONCE
	# Deferred: the first players are made while the window is still being set up.
	host.get_tree().root.add_child.call_deferred(page)
	return page


static func _take(page: SubViewport) -> Texture2D:
	await page.ready
	await RenderingServer.frame_post_draw
	var picture: Image = page.get_texture().get_image()
	page.queue_free()
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


static func _text(page: SubViewport, text: String, font: String, size: int, box: Rect2, team: TeamData, edge: int) -> void:
	var label := Label.new()
	label.text = text
	label.position = box.position
	label.size = box.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", load(font) as Font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", team.print_colour)
	label.add_theme_color_override("font_outline_color", team.print_edge)
	label.add_theme_constant_override("outline_size", edge)
	page.add_child(label)
