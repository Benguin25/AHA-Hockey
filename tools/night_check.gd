extends "res://tools/online_check.gd"
## Real copies of the game without a window play a whole tournament, or a few days of a season, with
## each other. Every game is cut short. Args: role mode(own|shared|season) ping - folder way people. See night_check.sh.

var _log: String = ""


func _shot(_title: String) -> void:
	await get_tree().process_frame


func _say(words: String) -> void:
	if words != _log:
		_log = words
		print("%s: %5.1f s  %s" % [_args[0], Time.get_ticks_msec() / 1000.0, words])


func _run() -> void:
	var menu: Menu = _main.menu
	var ticket: String = _folder + "/invite.txt"
	_main.online.player_name = NAMES[_args[0]]
	if _args[0] == "host":
		menu.shares = Menu.Shares.SEASON if _args[1] == "season" else Menu.Shares.CUP
		menu.host_now()
		FileAccess.open(ticket, FileAccess.WRITE).store_string(_main.online.phone.code)
		await _until(func() -> bool: return _main.online.host.people.size() == _people() and _main.online.host.others().all(func(who: Person) -> bool: return who.name != ""))
		for who: Person in _main.online.host.others():
			print("host: %s is in" % who.name)
		menu._lobby.go_pressed.emit()
		if menu._page != Menu.Page.PICK and menu._page != Menu.Page.NIGHT:
			_say("sets it up on page %s" % Menu.Page.keys()[menu._page])
			menu._cup_plan.teams_in = 4
			menu._cup_plan.needed = 1
			menu._all_own = _args[1] == "own"
			(menu._screens[menu._page] as SettingsPage).finished.emit()
	else:
		_main.online.looking = true
		while not FileAccess.file_exists(ticket) or FileAccess.get_file_as_string(ticket) == "":
			await get_tree().process_frame
		menu.paste(FileAccess.get_file_as_string(ticket))
	if _args[1] == "own":
		await _until(func() -> bool: return menu._page == Menu.Page.PICK)
		_say("picks a team")
		if _args[0] == "host":
			await _until(menu._pick.can_go)
		else:
			menu._pick.change(1)
			await get_tree().create_timer(0.6).timeout
		menu._pick.accept()
	await _until(func() -> bool: return menu._page == Menu.Page.NIGHT)
	var games: int = 0
	while true:
		await get_tree().create_timer(0.15).timeout
		if _main.online.line() == null:
			_say("LOST THE OTHERS: %s, way %s" % [_main.online.status, _main.online.way])
			break
		if menu.visible and menu._page == Menu.Page.RESULT:
			_say("result %s, line to the others: %s" % [_main.sim.score, _main.online.line() != null])
			menu._result.again_pressed.emit()
			games += 1
		elif menu.visible and menu._page == Menu.Page.NIGHT and _main._demo:
			var page: NightPage = menu._night
			if page.season.is_over() or page.season.next_day() > 0 and page.season.games[0].day == 0 and _args[1] == "season" and games >= 2:
				break
			_say("day %d, the %s: %s. %s" % [page.season.next_day(), League.club(page.season.club).nickname, NightPage.Does.keys()[page._does], page._status()])
			if page._does in [NightPage.Does.PLAY, NightPage.Does.START, NightPage.Does.WATCH, NightPage.Does.READY]:
				page._press_play()
			elif page._sim.visible and page.night.own:
				page.count = 0
				page._skip_games()
				page.end_show()
		elif not _main._demo and _main.sim.phase != MatchSim.Phase.OVER:
			_main._skip_shot()
			if _main.online.join == null and (not _main.online.connected() or _main.online.link().playing()) and _main.sim.tick_count > 200 and _main.sim.period < 3:
				_say("game %s in %s against %s, online %s, watching %s" % [_main._title(), League.team(0).nickname, League.team(1).nickname, _main.online.connected(), _main._watching])
				_main.sim.period = 3
				_main.sim.clock = 0.4
				_main.sim.score.assign([2, 1] if _args[0] != "friend" else [1, 3])
				_main.sim.phase = MatchSim.Phase.PLAY
		elif not _main._demo:
			_main._skip_shot()
	if _main.online.line() != null:
		var season: Season = _main.online.line().night.season
		print("%s: DONE after %d games. %s" % [_args[0], games, "The %s won it" % League.club(season.champion()).nickname if season.is_over() else "Day %d, %s" % [season.next_day(), season.table()[0].record()]])
	await get_tree().create_timer(3.0).timeout
	get_tree().quit()
