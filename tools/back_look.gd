extends Node
## Draws the page of somebody whose connection broke and who is on his way back in.
## Run: tools/draw.sh res://tools/back_look.tscn


func _ready() -> void:
	GameSettings.keep_file = true
	Online.only_this_pc = true
	var main := (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	main.menu.open_main()
	main.menu.open_join()
	var way := Invite.new()
	way.addresses = ["127.0.0.1"]
	way.port = 9
	way.code = 5
	main.online.open_join(way.to_text())
	main.online.target.name = "ZACH"
	main.online.join = main.online._new_join(LoopTransport.pair()[0])
	main.online.join.myself.ticket = 7
	main.online.go_back("The connection to the host was lost.")
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://screenshots/back.png")
	print("returning %s: %s" % [main.online.returning(), main.online.status])
	main.menu._join.back_pressed.emit()
	print("stopped: returning %s, link %s" % [main.online.returning(), main.online.link()])
	get_tree().quit()
