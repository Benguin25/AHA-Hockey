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
	Online.only_this_pc = true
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


func _lines_of(creator: CreatorPage, title: String) -> void:
	var found: Array = _reach(func(way: Vector2i) -> void:
		if way.x == 0 or not creator._lines[creator.line].turn.is_valid():
			creator.steer(way), func() -> int: return creator.line, func(to: int) -> void: creator.line = to)
	_check(found.size() == creator._lines.size(), "%s: %d of %d" % [title, found.size(), creator._lines.size()])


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


## Skipping many games in Be a Pro carries on after every card, and shows them all at the end.
func _sim_through() -> void:
	for way: int in 3:
		var him := CreatedPlayer.new()
		him.name = "TESTY"
		_menu.career = ProCareer.begin(him, ProLines.Position.WING, 5 + way, 20, 5)
		_menu.career.sim_game()
		_menu.career.cards.clear()
		_menu.open_pro()
		var page: ProPage = _menu._pro
		page.count = page._left()
		var wanted: int = page.count
		page._skip_games()
		var cards: int = 0
		while not page._show.visible and cards < 200:
			cards += int(page._outcome == "")
			page._answer(way % 2)
		var played: int = page._played(_menu.career.season, _menu.career.club).size()
		_check(page._show._games.size() == wanted and page._run == null, "sim of %d games shows %d, %d played by his team, %d cards on the way" % [wanted, page._show._games.size(), played, cards])
		page._show.shut()


## That way from a button is one of these.
func _leads_to(ring: ButtonRing, from: Button, way: Vector2i, to: Array[Button], title: String) -> void:
	ring.go_to(from)
	ring.steer(way)
	_check(ring.at in to, "%s is %s" % [title, ring.at.accessibility_name if ring.at.accessibility_name != "" else ring.at.text])


## Nothing sideways leads to another row.
func _controls() -> void:
	# With a controller there is only Back.
	Pad.on = false
	_menu._open_controls()
	var page: ControlsPage = _menu._screens[Menu.Page.CONTROLS]
	var found: Array = _reach(page.steer, func() -> int: return page._at, page._point_at)
	_check(found.size() == page._spots.size(), "controls: %d of %d" % [found.size(), page._spots.size()])
	for i: int in page._spots.size():
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
			page._point_at(i)
			page.steer(way)
			var gap: Vector2 = page._spots[page._at].box.get_center() - page._spots[i].box.get_center()
			if absf(gap.y) > absf(gap.x):
				_check(false, "controls: sideways from %s goes to %s" % [page._spots[i].action, page._spots[page._at].action])
	_menu.go_back()
	Pad.on = true


func _walk() -> void:
	await _teams()
	await _backs()
	_controls()
	var boxes: MenuBoxes = _menu._boxes
	var found: Array = _reach(boxes.steer, func() -> Vector2i: return Vector2i(boxes._at, boxes._spot if boxes._at == MenuBoxes.Box.SPOT else 0), func(to: Vector2i) -> void:
		boxes._at = to.x as MenuBoxes.Box
		boxes._spot = to.y)
	var all: int = MenuBoxes.Box.size() - 1 + MenuBoxes.SPOTS
	_check(found.size() == all, "main menu: %d of %d" % [found.size(), all])
	_menu.open_main()
	boxes._point_at(MenuBoxes.Box.POND)
	await _press(JOY_BUTTON_A)
	_check(_menu.settings.kind == GameSettings.Kind.POND and _menu._page == Menu.Page.TEAMS, "Cross picks the pond")
	_menu.go_back()
	_check(_menu._page == Menu.Page.MAIN, "and back to the main menu")
	_menu.settings.kind = GameSettings.Kind.MATCH
	_ref()
	await _online()
	var cellies: CellyPage = _menu._cellies
	found = _reach(cellies.steer, func() -> int: return cellies.at, func(to: int) -> void: cellies.at = to)
	_check(found.size() == Celly.COUNT + 1, "cellies and Back: %d of %d" % [found.size(), Celly.COUNT + 1])
	_menu._result._ring.open(_menu._result._again)
	_ring("result", _menu._result._ring)
	_menu._open_players()
	var roster: RosterPage = _menu._roster
	found = _reach(func(way: Vector2i) -> void:
		if way.x == 0:
			roster.steer(way), func() -> int: return roster.line, func(to: int) -> void: roster.line = to)
	_check(found.size() == roster._cells.size() + roster._goalies.size(), "players: %d men" % found.size())
	var club: int = roster.which
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check(roster.which == League.next(club, 1) and roster.line == 0, "right is the next team")
	await _press(JOY_BUTTON_DPAD_LEFT)
	_check(roster.which == club, "left is the one before")
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	_check(roster.which == League.next(club, 1), "so is the shoulder button")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_DPAD_DOWN)
	_check(roster.line == 2 and roster.which == League.next(club, 1), "down is the next man")
	await _shot("players")
	await _press(JOY_BUTTON_Y)
	_check(_menu._page == Menu.Page.CREATOR, "Triangle makes a player")
	var creator: CreatorPage = _menu._creator
	for made: int in [0, 1, GameSettings.MOST_MADE]:
		_menu.settings.made.clear()
		for i: int in made:
			_menu.settings.made.append(CreatedPlayer.new())
		_menu.settings.starring = -1
		_menu._show(Menu.Page.CREATOR)
		creator.open()
		if made > 0:
			found = _reach(func(way: Vector2i) -> void:
				if way.x == 0:
					creator.steer(way), func() -> int: return creator.who, func(to: int) -> void: creator.who = to)
			_check(found.size() == made + int(made < GameSettings.MOST_MADE), "your players, %d made: %d in the list" % [made, found.size()])
			creator._open_him()
			_lines_of(creator, "a player")
		else:
			for i: int in CreatorPage.STEPS.size():
				_lines_of(creator, "step %d" % (i + 1))
				creator._next()
			_check(_menu.settings.made.size() == 1 and _menu.settings.starring == 0, "he is made and in the lineup")
			creator._begin()
			creator._next()
			creator._lines[4].button.pressed.emit()
			creator._lines[0].button.mouse_entered.emit()
			creator._lines[5].button.pressed.emit()
			creator._next()
			var men: Array[CreatedPlayer] = _menu.settings.made
			_check(men.size() == 2 and men[1].face == 4 and men[1].skills[Skills.Skater.CHECKING] == 87, "clicking picks a face and a style, passing over one does not")
			await _press(JOY_BUTTON_X)
			_check(_menu.settings.starring == -1, "Square takes him out of the lineup")
			await _press(JOY_BUTTON_X)
			_check(_menu.settings.starring == 1, "and puts him in")
			await _shot("your_players")
			await _press(JOY_BUTTON_Y)
			_check(creator.mode == CreatorPage.Mode.STEPS, "Triangle makes another")
			creator.go_back()
			creator.who = 0
			creator._open_him()
			creator._delete()
			_check(men.size() == 1 and _menu.settings.starring == 0, "the first is deleted and the other stays in the lineup")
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
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check(s.away, "to the right side with the arrows")
	await _shot("teams_swapped")
	await _press(JOY_BUTTON_A)
	_check(_menu._teams.who == 1 and _menu._page == Menu.Page.TEAMS, "locked in, then the CPU's team")
	_menu.go_back()
	await _press(JOY_BUTTON_DPAD_LEFT)
	_check(_menu._teams.picker.who_plays().is_empty(), "one push back is not playing")
	await _press(JOY_BUTTON_DPAD_LEFT)
	_check(not s.away and _menu._teams.who == 0, "and back to the left")
	_check(Pad.in_words(_menu._teams._left.text) == "Circle  Back" and Pad.in_words(_menu._teams._next.text) == "X  Lock in", "shows Circle and Cross")
	Pad.on = false
	_menu.name_keys()
	_check(_menu._teams._left_key.text == "Esc" and _menu._teams._left.text == "Back", "says Esc")
	Pad.on = true
	_menu.name_keys()


## Every screen shows a way back, and B takes it.
func _backs() -> void:
	_menu._open_teams()
	_menu._teams._left.pressed.emit()
	_check(_menu._page == Menu.Page.MAIN, "Back on the teams")
	_menu._open_teams()
	_menu._teams.finished.emit()
	_check(_menu._page == Menu.Page.MATCH, "match settings are open")
	await _shot("match")
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	_check(_menu._match_list.section == 1, "R1 goes to the next section")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check(_menu.settings.sitting_time == 40, "the penalty slider moves: %d" % _menu.settings.sitting_time)
	await _shot("match_rules")
	await _press(JOY_BUTTON_X)
	_check(_menu.settings.sitting_time == 35, "Square puts it back")
	for page: SettingsPage in [_menu._match_list, _menu._shared_list, _menu._season_rules, _menu._pro_rules, _menu._settings_list, _menu._new_season, _menu._new_ref]:
		for i: int in page._sections.size():
			page.go_to_section(i)
			page.line = 0
			var found: Array = _reach(func(way: Vector2i) -> void:
				if way.y != 0:
					page.steer(way), func() -> int: return page.line, func(to: int) -> void: page.line = to)
			var want: int = page._rows().filter(func(row: SettingsPage.Row) -> bool: return row.works()).size() + int(page._next != null) + int(page._settings != null)
			_check(found.size() == want, "%s: %d of %d" % [page._sections[i].words, found.size(), want])
		page.section = 0
	_menu._match_list.open(SettingsPage.PRESET)
	await _press(JOY_BUTTON_A)
	_check(_menu._match_list._box.visible, "Cross on the presets asks for a name")
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _shot("match_save")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	_check(_menu.settings.saved.size() == 1, "saved without a keyboard")
	await _shot("match_saved")
	await _press(JOY_BUTTON_B)
	_menu.go_back()
	_check(_menu._page == Menu.Page.TEAMS, "back from the match settings")


## Three friends to invite, the codes, and the way in.
func _online() -> void:
	_menu.settings.player_name = "ZACH"
	var online := Online.new(load("res://tuning/net.tres") as NetTuning)
	online.changed.connect(func() -> void: _menu.show_online(online))
	_menu.host_opened.connect(online.open_host)
	_menu.online_closed.connect(func() -> void: online.close())
	_menu.show_online(online)
	_menu.open_main()
	for i: int in 3:
		var who := Friend.new(100 + i)
		who.name = ["BEN", "MIKE", "BIG TOMMY"][i]
		who.club = i * 5 + 1
		who.kept = true
		_menu._online.phone.book.friends.append(who)
	_menu.show_online(_menu._online)
	_menu._boxes._point_at_spot(1)
	await _press(JOY_BUTTON_A)
	_check(_menu._side.visible and online.host != null, "+ Invite opens the friends")
	var lobby: FriendsSide = _menu._side
	var found: Array = _reach(lobby.steer, func() -> int: return lobby._at, lobby._go_to)
	_check(found.size() == 5, "friends: %d of 5" % found.size())
	lobby._go_to(1)
	await _press(JOY_BUTTON_X)
	_check(online.phone.friends().size() == 3, "one press removes nobody")
	await _press(JOY_BUTTON_X)
	_check(online.phone.friends().size() == 2, "Square twice removes a friend")
	_menu.go_back()
	_check(_menu._page == Menu.Page.MAIN and not _menu._side.visible and online.host == null, "back from the friends, and nobody was called, so no lobby")
	for way: Online.Way in Online.Way.values():
		_menu._online.way = way
		_menu._online.target = _menu._online.phone.book.friends[0]
		_menu._join.refresh(_menu._online, false)
		_ring("way in %d" % way, _menu._join._ring)
	online.quit()
	_menu.go_back()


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
				if page._play.visible:
					_leads_to(page._ring, page._play, Vector2i.RIGHT, page._days + page._views, "season, right from Play")
	_menu._season.view = SeasonPage.View.CALENDAR
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	_check(_menu._season.view == SeasonPage.View.TABLE, "the shoulder buttons turn the season's pages")
	await _shot("season")


func _ref() -> void:
	_menu.ref_career = null
	_menu._show(Menu.Page.REF)
	_menu._ref_page.open(null)
	_ring("Be a Ref, no career", _menu._ref_page._ring)
	_menu.ref_career = RefCareer.begin(Whistle.Style.SKATE, true, 4)
	_menu.open_ref()
	_ring("Be a Ref", _menu._ref_page._ring)
	_menu._open_new_ref(false)
	_menu.go_back()
	_check(_menu._page == Menu.Page.REF, "back from a new ref game")
	_menu.go_back()
	_check(_menu._page == Menu.Page.MAIN, "and to the main menu")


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
		page.view = ProPage.View.SKILLS
		page.refresh()
		_ring("pro, points to spend", page._ring)
		_leads_to(page._ring, page._play, Vector2i.RIGHT, page._buys if page._buys.any(ButtonRing._can) else page._views, "pro, right from Play")
		_leads_to(page._ring, page._play, Vector2i.DOWN, [page._less, page._more, page._sim], "pro, down from Play")
		_leads_to(page._ring, page._sim, Vector2i.RIGHT, page._buys if page._buys.any(ButtonRing._can) else page._views, "pro, right from Sim")
		if page._buys.any(ButtonRing._can):
			_leads_to(page._ring, page._views[0], Vector2i.DOWN, page._buys, "pro, down from Skills")
		for buy: Button in page._buys:
			if ButtonRing._can(buy):
				_leads_to(page._ring, buy, Vector2i.LEFT, [page._play, page._sim], "pro, left from a skill")
		_menu.career.points = 0
		page.refresh()
		_leads_to(page._ring, page._play, Vector2i.RIGHT, page._views, "pro, right from Play with no points")
		_menu.career.sim_games(1)
	_sim_through()
	await _shot("pro")
