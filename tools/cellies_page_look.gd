extends "res://tools/two_look.gd"
## The page where you pick your four cellies: pictures, and whether every way to pick works.
## Run: godot --path . --windowed --resolution 1280x720 res://tools/cellies_page_look.tscn


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _play() -> void:
	RenderingServer.render_loop_enabled = true
	await _ticks(5)
	var s: GameSettings = _main.settings
	s.cellies.assign([1, 2, 3, 4])
	var page: CellyPage = _main.menu._cellies
	_main.menu._show(Menu.Page.CELLIES)
	page.open()
	await get_tree().create_timer(1.5).timeout
	await _picture("cellies_0")
	RenderingServer.render_loop_enabled = true
	await _key(KEY_DOWN)
	await _key(KEY_RIGHT)
	_check(page.at == 5, "the arrows walk the grid: %d" % page.at)
	await _key(KEY_2)
	_check(s.cellies == ([1, 6, 3, 4] as Array[int]), "2 puts it on 2: %s" % [s.cellies])
	await _key(KEY_ENTER)
	await _key(KEY_LEFT)
	_check(page.placing and page.slot_at == 0, "Enter, then the arrows pick a key")
	await get_tree().create_timer(0.6).timeout
	await _picture("cellies_1")
	RenderingServer.render_loop_enabled = true
	await _key(KEY_ENTER)
	_check(s.cellies == ([6, 1, 3, 4] as Array[int]), "one that had a key trades: %s" % [s.cellies])
	await _button(0, JOY_BUTTON_DPAD_RIGHT)
	_check(Pad.on and page.at == 6, "the D-pad walks: %d" % page.at)
	Pad.make = Pad.Make.PLAYSTATION
	await _button(0, JOY_BUTTON_A)
	_check(page.placing, "Cross picks it")
	await get_tree().create_timer(0.6).timeout
	await _picture("cellies_2")
	RenderingServer.render_loop_enabled = true
	await _button(0, JOY_BUTTON_B)
	_check(not page.placing and _main.menu._page == Menu.Page.CELLIES, "Circle goes back to the grid")
	await _button(0, JOY_BUTTON_A)
	await _button(0, JOY_BUTTON_DPAD_DOWN)
	_check(s.cellies == ([6, 1, 7, 4] as Array[int]) and not page.placing, "down puts it on down: %s" % [s.cellies])
	await _button(0, JOY_BUTTON_B)
	_check(_main.menu._page == Menu.Page.SETTINGS, "and then back to the settings")
	print("%d wrong" % _failed)
	get_tree().quit()
