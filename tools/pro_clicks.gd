extends Node
## Sets up a career with nothing but real mouse clicks on the real screen, name first,
## and says whether every button did its own job. No window is needed:
## godot --headless --path . res://tools/pro_clicks.tscn

var _main: Main
var _bad: int = 0


func _ready() -> void:
	GameSettings.keep_file = true
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	_run.call_deferred()


func _say(ok: bool, words: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", words])
	_bad += int(not ok)


func _run() -> void:
	await get_tree().create_timer(0.5).timeout
	var menu: Menu = _main.menu
	var page: ProCreator = menu._pro_creator
	menu.open_main()
	menu.career = null
	menu._open_new_pro()
	await _click(page._name)
	_say(page._name.has_focus(), "the name can be typed in")
	var number: int = page._him.number
	await _click(_named(page, "Number next"))
	_say(page._him.number != number and page.line == 1, "Number changes the number")
	await _click(page._tabs[ProCreator.Section.STYLE])
	await _click(_named(page, "Play style next"))
	_say(page._style == 1, "Play style changes the style")
	await _click(page._tabs[ProCreator.Section.CAREER])
	var size: int = page._size
	var length: int = page._length
	await _click(_named(page, "Season next"))
	_say(page._length != length and page._size == size, "Season changes the season, not the players")
	await _click(_named(page, "How you start next"))
	_say(_named(page, "Third choice next").is_visible_in_tree(), "three teams can be named")
	await _click(_named(page, "First choice next"))
	await _click(_named(page, "Second choice next"))
	_say(page._wishes[0] != page._wishes[1] and page._wishes[1] >= 0, "two different ones")
	await _click(_named(page, "Players next"))
	_say(page._size != size, "Players changes the players")
	size = page._size
	page.back_pressed.emit()
	_say(menu._page == Menu.Page.MAIN and page._size == size, "Back goes to the main menu and changes nothing")
	menu._open_new_pro()
	await _click(page._start)
	_say(menu._page == Menu.Page.PRO and menu.career != null and menu.career.size == size and menu.career.wishes.size() == 2, "Start begins the career")
	if menu._page == Menu.Page.PRO:
		await _click(menu._pro._play)
		await get_tree().create_timer(0.5).timeout
		_say(not menu.visible and menu.pro_game, "and its button starts the tryout")
	print("ALL GOOD" if _bad == 0 else "%d BAD" % _bad)
	get_tree().quit(int(_bad > 0))


func _named(page: Control, words: String) -> Control:
	for button: Node in page.find_children("*", "Button", true, false):
		if (button as Button).tooltip_text == words or (button as Button).accessibility_name == words:
			return button as Control
	push_error("no button called " + words)
	return page


func _click(what: Control) -> void:
	var at: Vector2 = what.get_global_transform_with_canvas() * (what.size * 0.5)
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	get_viewport().push_input(move, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = down
		press.position = at
		press.global_position = at
		get_viewport().push_input(press, true)
		await get_tree().process_frame
