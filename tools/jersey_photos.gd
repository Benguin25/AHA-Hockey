extends "res://tools/capture.gd"
## Takes the small pictures of every team's three jerseys for team select, side by side in one
## file each: assets/menu/jerseys/. Run it again when a jersey changes:
## godot --path . --windowed res://tools/jersey_photos.tscn
## Name teams after "--" to do only those.

const BOX := Rect2i(40, 300, 620, 560)
const EACH := Vector2i(217, 196)


func _play() -> void:
	AudioServer.set_bus_mute(0, true)
	var folder: String = ProjectSettings.globalize_path(TeamSelect.JERSEYS)
	DirAccess.make_dir_recursive_absolute(folder)
	var men: MenuMen = _main.menu._men
	_main.menu._open_teams()
	men.set_process(false)
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for which: int in League.size():
		if not only.is_empty() and League.CLUBS[which].get_file().get_basename() not in only:
			continue
		var sheet: Image = Image.create(EACH.x * 3, EACH.y, false, Image.FORMAT_RGBA8)
		for wear: int in 3:
			men.dress(0, which, wear as League.Wear)
			for i: int in 3:
				await RenderingServer.frame_post_draw
			var picture: Image = men._port.get_texture().get_image().get_region(BOX)
			picture.convert(Image.FORMAT_RGBA8)
			picture.resize(EACH.x, EACH.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, EACH), Vector2i(EACH.x * wear, 0))
		sheet.save_webp(TeamSelect.jersey_picture(which), true, 0.9)
	print("%d teams" % League.size())
	get_tree().quit()
