extends Node
## Starts a career in the real game, plays the tryout, the draft and two games, and says
## whether everything counted. No window is needed:
## godot --headless --path . res://tools/pro_check.tscn

var _main: Main
var _bad: int = 0
var _shows: int = 0


func _ready() -> void:
	GameSettings.keep_file = true
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	_play.call_deferred()


func _say(ok: bool, words: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", words])
	_bad += int(not ok)


func _read_cards(menu: Menu) -> void:
	# A skipped game is shown first.
	if menu._pro._show.visible:
		_shows += 1
		menu._pro._show._pushed_at = -1000
		menu._pro.accept()
		menu._pro._show._pushed_at = -1000
		menu._pro.accept()
		_say(not menu._pro._show.visible, "the show ends")
	var read: int = 0
	while menu._pro._is_over() and read < 30:
		menu._pro.accept()
		read += 1
	_say(not menu._pro._is_over(), "%d cards read" % read)


func _play() -> void:
	await _wait(0.3)
	var menu: Menu = _main.menu
	menu._open_new_pro()
	_say(menu._page == Menu.Page.NEW_PRO, "the start of a career")
	menu._pro_creator.line = ProCreator.START
	menu._pro_creator.accept()
	_say(menu._page == Menu.Page.PRO and menu.career != null and not menu.career.drafted, "a rookie nobody has drafted")
	for number: int in 3:
		menu.open_pro()
		menu._pro._play.pressed.emit()
		await _wait(0.2)
		var pro := _main.seat as ProSeat
		_say(not menu.visible and menu.pro_game and pro != null, "game %d started" % (number + 1))
		_say(_main.sim.shifts != null and _main.sim.skaters.size() == menu.career.size * 2, "with lines")
		_main._skip_shot()
		var changes: int = 0
		var was: bool = pro.out
		var skips: int = 0
		var stop: int = Time.get_ticks_msec() + 14000
		while Time.get_ticks_msec() < stop:
			await get_tree().physics_frame
			if pro.out != was:
				changes += 1
				was = pro.out
			if _main.shots.showing == CameraShots.Show.BENCH and not _main._skipping:
				skips += 1
				_press(&"ui_accept")
			elif pro.out and _main.sim.skaters[pro.skater].called and Engine.get_physics_frames() % 60 == 0:
				_press(&"call_puck")
		_say(skips > 0 and (changes > 0 or number != 1), "skipped ahead %d times, on or off %d times, %d s on the ice, clock %d" % [skips, changes, roundi(_main.night.ice), roundi(_main.sim.clock)])
		_main._skipping = false
		menu.open_pause(Menu.Role.ALONE, _main.sim)
		_say(not menu._pause._buttons[PauseList.Item.NEW_GAME].visible, "no new game in the pause")
		if number == 1:
			menu.quit_to_menu.emit()
			await _wait(0.2)
			_say(not menu.pro_game and _main.night == null and not menu.career.season.next_game().played(), "a game he left is still to play")
			continue
		menu.hide()
		_main._cut_to(CameraShots.Show.NONE)
		_main.sim.score.assign([4, 2])
		_main.sim.phase = MatchSim.Phase.OVER
		_main._end_game()
		_say(not menu.career.last.is_empty() and menu.career.drafted, "it counted, grade %s, %d points" % [ProNight.letter(menu.career.last["grade"], menu.career.tuning), menu.career.points])
		_main._open_result()
		await _wait(0.2)
		_say(menu._result._again.text == "Career", "the final score leads back to the career")
		menu._result._again.pressed.emit()
		await _wait(0.2)
		_say(menu.visible and menu._page == Menu.Page.PRO and not menu.pro_game, "back on the career screen")
		_read_cards(menu)
	menu.go_back()
	_say(menu._page == Menu.Page.MAIN, "Escape leads to the main menu")
	menu.open_pro()
	menu.career.points = 5
	menu._pro.refresh()
	menu._pro._buys[2].pressed.emit()
	_say(menu.career.points < 5, "points buy skill")
	menu._pro.count = menu._pro._left()
	menu._pro._sim.pressed.emit()
	_read_cards(menu)
	_say(menu.career.season.next_game() == null or menu.career.season.own_games().find(menu.career.season.next_game()) > 1, "games were skipped")
	var tries: int = 0
	while not menu.career.closed and tries < 40:
		menu._pro.count = maxi(menu._pro._left(), 1)
		menu._pro._sim.pressed.emit()
		_read_cards(menu)
		tries += 1
	_say(menu.career.closed and menu.career.history.size() == 1, "the season is over")
	_say(_shows > 0, "%d shows of skipped games" % _shows)
	menu._pro._play.pressed.emit()
	_read_cards(menu)
	_say(not menu.career.closed and menu.career.season.next_game() != null, "the next season began")
	print("%d wrong" % _bad)
	get_tree().quit(int(_bad > 0))


func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout
