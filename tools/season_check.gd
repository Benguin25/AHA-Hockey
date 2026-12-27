extends Node
## Plays a season game in the real game, from the season screen and back to it, and says
## whether it counted. The clock is run down by hand. No window is needed:
## godot --headless --path . res://tools/season_check.tscn

var _main: Main
var _bad: int = 0


func _ready() -> void:
	GameSettings.keep_file = true
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	_play.call_deferred()


func _say(ok: bool, words: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", words])
	_bad += int(not ok)


func _play() -> void:
	await _wait(0.3)
	var menu: Menu = _main.menu
	menu.season = Season.begin(3, 10, 8)
	for number: int in 3:
		var game: Season.Game = menu.season.next_game()
		menu.open_season()
		menu._season._play.pressed.emit()
		await _wait(0.2)
		var home: int = _main._matchup.home
		_say(not menu.visible and menu.season_game, "game %d started" % (number + 1))
		_say(_main._matchup.clubs[home] == game.clubs.x and _main._matchup.clubs[1 - home] == game.clubs.y, "the right teams, the right building")
		_say(League.team(home).main_colour == League.club(game.clubs.x).main_colour, "the home team wears its own colours")
		if number == 1:
			# Left halfway: it does not count and is still there to play.
			menu.open_pause(Menu.Role.ALONE, _main.sim)
			_say(not menu._pause._buttons[PauseList.Item.NEW_GAME].visible, "no new game in the pause")
			menu.quit_to_menu.emit()
			await _wait(0.2)
			_say(not game.played() and not menu.season_game and menu.season.next_game() == game, "a game he left is still to play")
			continue
		_main._cut_to(CameraShots.Show.NONE)
		_main.sim.score.assign([4, 2] if number == 0 else [1, 3])
		_main.sim.phase = MatchSim.Phase.OVER
		_main._end_game()
		_say(game.played() and game.goals_of(3) == [4, 0, 1][number], "the score counted: %s" % game.score)
		_main._open_result()
		await _wait(0.2)
		_say(menu._result._again.text == "Season", "the final score leads back to the season")
		menu._result._again.pressed.emit()
		await _wait(0.2)
		_say(menu.visible and menu._page == Menu.Page.SEASON and not menu.season_game, "back on the season screen")
	menu.go_back()
	_say(menu._page == Menu.Page.MAIN, "Escape leads to the main menu")
	_main.start(false)
	_main.sim.score.assign([9, 0])
	_main._end_game()
	_say(menu.season.own_games().filter(func(g: Season.Game) -> bool: return g.played()).size() == 2, "a game outside the season does not count")
	print("%d wrong" % _bad)
	get_tree().quit(int(_bad > 0))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout
