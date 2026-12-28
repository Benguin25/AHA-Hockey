extends Node
## Can a controller get to every button of every menu? Walks each screen with the arrows
## and presses the special buttons. Pictures go to screenshots/pad_menus if it can draw.
## Run: godot --headless --path . res://tools/pad_menus.tscn

const WAYS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const OUT := "res://screenshots/pad_menus/"

var _menu: Menu
var _failed: int = 0


func _ready() -> void:
	GameSettings.keep_file = true
	_menu = Menu.new()
	add_child(_menu)
	_menu.build(GameSettings.new())
	_menu.open_main()
	Pad.on = true
	Pad.make = Pad.Make.PLAYSTATION
	_menu.name_keys()
	_walk.call_deferred()


func _check(ok: bool, words: String) -> void:
	print("ok    " if ok else "FAIL  ", words)
	_failed += int(not ok)


func _press(which: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = which
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _shot(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + title + ".png")


## Every place the arrows lead to from here. here says where he is, go puts him somewhere.
func _reach(steer: Callable, here: Callable, go: Callable) -> Array:
	var found: Array = [here.call()]
	var i: int = 0
	while i < found.size():
		for way: Vector2i in WAYS:
			go.call(found[i])
			steer.call(way)
			if not here.call() in found:
				found.append(here.call())
		i += 1
	go.call(found[0])
	return found


func _ring(title: String, ring: ButtonRing) -> void:
	var found: Array = _reach(ring.steer, func() -> Button: return ring.at, ring.go_to)
	var missed := PackedStringArray()
	var could: int = 0
	for button: Button in ring._all:
		if ButtonRing._can(button):
			could += 1
			if not button in found:
				missed.append(button.text if button.text != "" else button.accessibility_name)
	_check(missed.is_empty(), "%s: %d buttons %s" % [title, could, ", ".join(missed)])


func _walk() -> void:
	await _teams()
	await _backs()
	var boxes: MenuBoxes = _menu._boxes
	var found: Array = _reach(boxes.steer, func() -> int: return boxes._at, func(to: int) -> void: boxes._at = to as MenuBoxes.Box)
	_check(found.size() == MenuBoxes.Box.size(), "main menu: %d of %d" % [found.size(), MenuBoxes.Box.size()])
	var online: OnlineBoxes = _menu._online_boxes
	found = _reach(online.steer, func() -> int: return online._at, func(to: int) -> void: online._at = to as OnlineBoxes.Spot)
	_check(found.size() == OnlineBoxes.Spot.size(), "online: %d of %d" % [found.size(), OnlineBoxes.Spot.size()])
	for page: InvitePage in [_menu._host, _menu._join]:
		for inside: bool in [false, true]:
			page.say("a", "b", "Copy", true, "Other", "", inside)
			page.open()
			_ring("invite, friend in: %s" % inside, page._ring)
	_paste()
	var cellies: CellyPage = _menu._cellies
	found = _reach(cellies.steer, func() -> int: return cellies.at, func(to: int) -> void: cellies.at = to)
	_check(found.size() == Celly.COUNT + 1, "cellies and Back: %d of %d" % [found.size(), Celly.COUNT + 1])
	_menu._result._ring.open(_menu._result._again)
	_ring("result", _menu._result._ring)
	var creator: CreatorPage = _menu._creator
	for made: int in [0, 1, GameSettings.MOST_MADE]:
		for star: bool in [false, true]:
			if star and made == 0:
				continue
			_menu.settings.made.clear()
			for i: int in made:
				_menu.settings.made.append(CreatedPlayer.new())
			_menu.settings.starring = 0 if star else -1
			_menu._show(Menu.Page.CREATOR)
			creator.line = 0
			creator.open()
			# Turning the first line changes who he is, so only up and down there.
			found = _reach(func(way: Vector2i) -> void:
				if creator.line >= creator._values.size() or way.y != 0:
					creator.steer(way), func() -> int: return creator.line, func(to: int) -> void: creator.line = to)
			var want: int = (creator._values.size() + 1 if star else 1) + int(made < GameSettings.MOST_MADE) + 1
			_check(found.size() == want, "creator, %d made, one picked %s: %d of %d" % [made, star, found.size(), want])
	_menu.settings.made.clear()
	_menu.settings.starring = -1
	await _season()
	await _pro()
	print("%d wrong" % _failed)
	get_tree().quit(int(_failed > 0))


func _teams() -> void:
	_menu._open_teams()
	await _shot("teams")
	var s: GameSettings = _menu.settings
	for who: int in 2:
		_menu._teams.who = who
		_check(not _menu._teams.picking, "the teams are open, team %d" % who)
		await _press(JOY_BUTTON_X)
		_check(_menu._teams.picking, "X picks sides again, team %d" % who)
		await _press(JOY_BUTTON_DPAD_RIGHT if who == 0 else JOY_BUTTON_DPAD_LEFT)
		await _press(JOY_BUTTON_DPAD_RIGHT if who == 0 else JOY_BUTTON_DPAD_LEFT)
		await _press(JOY_BUTTON_A)
		_check(not _menu._teams.picking and s.away == (who == 0), "side %d with the arrows" % who)
		if who == 0:
			await _shot("teams_swapped")
	_check(_menu._teams._side_key.text == "Square" and _menu._teams._left_key.text == "Circle", "says Square and Circle")
	Pad.on = false
	_menu.name_keys()
	_check(_menu._teams._side_key.text == "Tab" and _menu._teams._left_key.text == "Esc", "says Tab and Esc")
	Pad.on = true
	_menu.name_keys()


## Every screen shows a way back, and B takes it.
func _backs() -> void:
	_menu._open_teams()
	_menu._teams._left.pressed.emit()
	_check(_menu._page == Menu.Page.TEAMS and _menu._teams.picking, "Back on the teams goes to the sides")
	_menu._teams._left.pressed.emit()
	_check(_menu._page == Menu.Page.MAIN, "Back on the sides")
	_menu._open_teams()
	_menu._teams.finished.emit()
	_check(_menu._page == Menu.Page.MATCH, "match settings are open")
	await _shot("match")
	for list: MenuList in [_menu._match_list, _menu._shared_list, _menu._new_season]:
		_check(list._back_key != null and list._back_key.text == "Circle", "a list that goes on has a Back button")
	await _press(JOY_BUTTON_B)
	_menu.go_back()
	_check(_menu._page == Menu.Page.TEAMS, "back from the match settings")


func _paste() -> void:
	var page: InvitePage = _menu._join
	page.ask("Join", "", "Other", "")
	page._box.text = "not an invite"
	page._name_main()
	_check(page._main.text == "Join", "a new invite can be tried")
	page._tried = page._box.text
	page._name_main()
	_check(page._main.text == "Paste", "after a bad invite he can paste another")
	page._box.text = ""


func _season() -> void:
	for played: int in [0, 8, 20]:
		_menu.season = Season.begin(3, 20, 4)
		if played > 0:
			_menu.season.sim_games(played)
		_menu.open_season()
		var page: SeasonPage = _menu._season
		for view: int in page._views.size():
			if page._views[view].visible:
				page._views[view].pressed.emit()
				_ring("season, %d played, view %d" % [played, view], page._ring)
	await _shot("season")


func _pro() -> void:
	_menu.career = ProCareer.begin(CreatedPlayer.new(), 0, 3, 20, 4)
	for games: int in 4:
		_menu.open_pro()
		var page: ProPage = _menu._pro
		for guard: int in 20:
			if not page._is_over():
				break
			_ring("pro, a card, %d games" % games, page._over_ring)
			page._over_ring.accept()
		for view: int in page._views.size():
			if page._views[view].visible:
				page._views[view].pressed.emit()
				_ring("pro, %d games, view %d" % [games, view], page._ring)
		_menu.career.points += 10
		page.refresh()
		_ring("pro, points to spend", page._ring)
		_menu.career.sim_games(1)
	await _shot("pro")
