extends "res://tools/two_look.gd"
## Is there a cup after a final that was played or simmed, in a season and in a career, does the
## button skip through it, and does it end up on the right page?
## Run: godot --headless --path . res://tools/cup_check.tscn


func _play() -> void:
	await _ticks(5)
	await _played_season()
	await _simmed_season()
	await _simmed_career()
	print("%d wrong" % _failed)
	get_tree().quit()


## One win away from the cup.
func _final_for(club: int) -> Season:
	for seed_value: int in 400:
		var one := Season.begin(club, 10, seed_value)
		while one.next_game() != null:
			var own: Season.Series = one.own_series()
			if own != null and own.round == one.rounds() - 1:
				var before: int = own.wins.x if own.clubs.x == club else own.wins.y
				if before == one.tuning.series_wins - 1:
					return one
			one.sim_day()
	return null


func _played_season() -> void:
	_main.menu.season = _final_for(3)
	_check(_main.menu.season != null, "a final to play")
	_main.start_season_game()
	await _ticks(20)
	await _button(0, JOY_BUTTON_A)
	_main.sim.score = [5, 1]
	_main.stats.men[Vector2i(0, 1)] = {"goal": 3}
	_main.sim.phase = MatchSim.Phase.OVER
	_main._end_game()
	_check(_main._cup_due, "the cup is waiting")
	_main._go_to_result()
	if _main._replay.showing:
		await _ticks(40)
		await _button(0, JOY_BUTTON_A)
	_check(_main._ice_show is StarsShow, "the stars come first")
	_check(not _main._players.visible and _main._stars.visible, "alone on the ice")
	await _ticks(40)
	_check(_main._skip_card.visible, "with the button")
	await _button(0, JOY_BUTTON_A)
	await _ticks(3)
	await _see_cup()
	_check(_main.menu.visible and _main.menu._page == Menu.Page.RESULT, "then the result")
	_check(_main._players.visible and not _main._cup_due, "and everybody is back")


## Through it with the button: to the photo first, and then out.
func _see_cup() -> void:
	var show := _main._ice_show as CupShow
	_check(show != null and show.part == CupShow.Part.LIFT and not _main.menu.visible, "the cup")
	if show == null:
		return
	await _ticks(40)
	await _button(0, JOY_BUTTON_A)
	await _ticks(5)
	_check(show.part == CupShow.Part.PHOTO, "a press goes to the photo")
	await _ticks(70)
	await _button(0, JOY_BUTTON_A)
	await _ticks(5)
	_check(_main._ice_show == null, "and the next one out of it")


func _simmed_season() -> void:
	_main._open_main_menu()
	for seed_value: int in 400:
		var one := Season.begin(5, 10, seed_value)
		one.sim_all()
		if one.champion() == 5:
			_main.menu.season = one
			break
	_main.menu.open_season()
	_main.menu._season._cup_due = true
	_main.menu._season._show.finished.emit()
	await _ticks(3)
	await _see_cup()
	_check(_main.menu.visible and _main.menu._page == Menu.Page.SEASON, "back at the season")
	_main.menu._season._show.finished.emit()
	_check(_main._ice_show == null, "only once")


func _simmed_career() -> void:
	_main._open_main_menu()
	var him := CreatedPlayer.new()
	him.name = "TESTER"
	for seed_value: int in 400:
		var one: ProCareer = ProCareer.begin(him, 0, 5, 10, seed_value)
		while not one.cards.is_empty():
			one.answer(0)
		one.sim_games(1)
		while not one.cards.is_empty():
			one.answer(0)
		if one.season == null:
			continue
		for i: int in 60:
			if one.closed:
				break
			one.sim_games(1)
			while not one.cards.is_empty() and not one.closed:
				one.answer(0)
		if one.is_champion():
			_main.menu.career = one
			break
	_check(_main.menu.career != null and _main.menu.career.is_champion(), "a career with a cup")
	print("      ", _main.menu.career.photo_words())
	_main.menu.open_pro()
	_main.menu._pro._cup_due = true
	_main.menu._pro._show.finished.emit()
	await _ticks(3)
	await _see_cup()
	_check(_main.menu.visible and _main.menu._page == Menu.Page.PRO, "back at the career")
	_check(not _main.menu.career.cards.is_empty(), "with the news of the season still to read")
