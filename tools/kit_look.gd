extends Node
## A photograph of every team's home jersey next to its special one, into screenshots/kits.
## Run: godot --path . --windowed --resolution 640x360 res://tools/kit_look.tscn -- [team ...]
## "away" among the names shows the white jersey in place of the home one.


func _ready() -> void:
	var out: String = ProjectSettings.globalize_path("res://screenshots/kits/")
	DirAccess.make_dir_recursive_absolute(out)
	FileAccess.open(ProjectSettings.globalize_path("res://screenshots/.gdignore"), FileAccess.WRITE).close()
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var left: League.Wear = League.Wear.AWAY if "away" in words else League.Wear.HOME
	var slot := Control.new()
	slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(slot)
	var men := MenuMen.new()
	slot.add_child(men)
	men.build()
	men._port.size = Vector2i(640, 360)
	men._port.transparent_bg = false
	men.open(true)
	for which: int in League.size():
		var file: String = League.CLUBS[which].get_file().get_basename()
		if not words.is_empty() and words != PackedStringArray(["away"]) and file not in words:
			continue
		men.dress(0, which, left)
		men.dress(1, which, League.Wear.SPECIAL)
		# Names and numbers are drawn in a page of their own first.
		for i: int in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		men._port.get_texture().get_image().save_png(out + file + ".png")
	get_tree().quit()
