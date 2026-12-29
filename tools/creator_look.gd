extends "res://tools/smash_look.gd"
## The page with your own players: every step of making one, the list, and one who is open.
## Run: tools/draw.sh res://tools/creator_look.tscn, with "list" for only the last two, or with "faces" to take the little pictures
## of the faces again (assets/menu/face_N.jpg).


func _play() -> void:
	RenderingServer.render_loop_enabled = false
	AudioServer.set_bus_mute(0, true)
	var page: CreatorPage = _main.menu._creator
	var settings: GameSettings = _main.menu.settings
	settings.made.clear()
	settings.starring = -1
	_main.menu._show(Menu.Page.CREATOR)
	page.open()
	if "faces" in OS.get_cmdline_user_args():
		for part: Node in page.get_children():
			(part as CanvasItem).visible = part == page._photo or part == page._slot
		for face: int in PlayerRig.TONES.size():
			page._new.face = face
			page.refresh()
			var whole: Image = await _take()
			var one: Image = whole.get_region(Rect2i(1530, 312, 180, 180))
			one.save_jpg("res://assets/menu/face_%d.jpg" % face, 0.92)
			print("ok    face ", face)
		get_tree().quit()
		return
	if "list" in OS.get_cmdline_user_args():
		page._new.name = "Ben"
		settings.made.append(page._new)
		settings.starring = 0
		await _last_two(page, settings)
		return
	page._new.name = "Ben"
	page._new.number = 97
	for i: int in CreatorPage.STEPS.size():
		if i == 1:
			page._go_to(1)
		elif i == 2:
			page._go_to(1)
		await _shoot("creator_step_%d" % (i + 1))
		page._next()
	await _last_two(page, settings)


func _last_two(page: CreatorPage, settings: GameSettings) -> void:
	for one: Array in [["Zach", 13, 4], ["Moose", 44, 2]]:
		var other := CreatedPlayer.new()
		other.name = one[0]
		other.number = one[1]
		other.face = one[2]
		settings.made.append(other)
	page.open()
	await _shoot("creator_list")
	page.accept()
	page.steer(Vector2i.DOWN)
	page.steer(Vector2i.DOWN)
	await _shoot("creator_edit")
	get_tree().quit()


func _take() -> Image:
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	return picture


func _shoot(title: String) -> void:
	(await _take()).save_png(_out + title + ".png")
	print("ok    ", title)
