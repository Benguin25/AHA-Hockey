extends "res://tools/capture.gd"
## Pictures of the tutorial's lessons, and of a faceoff, with a controller's buttons in the words.
## Run: godot --path . --windowed --resolution 1920x1080 res://tools/hint_look.tscn


func _play() -> void:
	AudioServer.set_bus_mute(0, true)
	Pad.make = Pad.Make.PLAYSTATION
	Pad.on = true
	_main.start_tutorial()
	for i: int in _main.lessons.plan.lessons.size():
		Pad.on = true
		_main.lessons._open(i)
		_main.lessons.name_keys()
		await get_tree().create_timer(0.35).timeout
		get_viewport().get_texture().get_image().save_jpg(_out + "hint_%02d.jpg" % i, 0.9)
	Pad.on = true
	_main.start(false)
	await get_tree().create_timer(4.0).timeout
	get_viewport().get_texture().get_image().save_jpg(_out + "hint_game.jpg", 0.9)
	get_tree().quit()
