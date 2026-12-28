extends Node
## Pictures of the teams' rinks from the camera of a real game, in sheets of eight,
## in screenshots/rinks. Name teams after "--" to do only those, one large picture each,
## with the roof and the crowd too.
## Run: godot --path . --windowed --resolution 1920x1080 res://tools/rink_look.tscn

const OUT := "res://screenshots/rinks/"
const SMALL := Vector2i(960, 540)

var _main: Main


func _ready() -> void:
	GameSettings.keep_file = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	await get_tree().process_frame
	AudioServer.set_bus_mute(0, true)
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var sheet: Image = null
	var count: int = 0
	for which: int in League.size():
		var file: String = League.CLUBS[which].get_file().get_basename()
		if not only.is_empty() and file not in only:
			continue
		_main.settings.team = which
		_main.settings.foe = (which + 7) % League.size()
		_main.settings.away = false
		_main.process_mode = Node.PROCESS_MODE_INHERIT
		_main.start(false)
		for i: int in 8:
			await get_tree().process_frame
		_main.process_mode = Node.PROCESS_MODE_DISABLED
		_main.light.set_quality(2)
		_main.hud.visible = false
		_main.camera.setup(_main._camera_tuning, _main._attack_dir(), Vector2(0, 0))
		var play: Image = await _picture()
		if not only.is_empty():
			play.save_png(OUT + file + "_play.png")
			_main.camera.look_at_from_position(Vector3(9, 2.2, 22), Vector3(-1, 8.5, -14))
			(await _picture()).save_png(OUT + file + "_roof.png")
			_main.camera.look_at_from_position(Vector3(2, 3.0, 8), Vector3(12, 1.6, -9))
			(await _picture()).save_png(OUT + file + "_boards.png")
			continue
		if sheet == null:
			sheet = Image.create_empty(SMALL.x * 2, SMALL.y * 4, false, Image.FORMAT_RGB8)
		play.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_LANCZOS)
		play.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(play, Rect2i(Vector2i.ZERO, SMALL), Vector2i(count % 2 * SMALL.x, count / 2 * SMALL.y))
		count += 1
		if count == 8 or which == League.size() - 1:
			sheet.save_jpg(OUT + "sheet_%d.jpg" % (which / 8), 0.9)
			sheet = null
			count = 0
	get_tree().quit()


func _picture() -> Image:
	for i: int in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()
