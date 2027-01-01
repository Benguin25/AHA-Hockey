extends TestCase
## The calendar, the table, the playoffs and the saved file of a season.

const KEPT := "user://test_season.cfg"
const MILD: int = 3


func test_everybody_plays_the_same_number_of_games() -> void:
	var tuning: SeasonTuning = load("res://tuning/season.tres") as SeasonTuning
	for length: int in tuning.lengths:
		var season: Season = Season.begin(MILD, length, 5)
		var played: Array[int] = []
		var home: Array[int] = []
		played.resize(League.size())
		home.resize(League.size())
		var busy: Dictionary[Vector2i, bool] = {}
		for game: Season.Game in season.games:
			home[game.clubs.x] += 1
			for side: int in 2:
				var key := Vector2i(game.day, game.clubs[side])
				check(not busy.has(key), "a team plays twice on day %d" % game.day)
				busy[key] = true
				played[game.clubs[side]] += 1
		for i: int in season.teams:
			check(played[i] == length, "%d games instead of %d" % [played[i], length])
			check(absi(home[i] * 2 - length) <= 6, "%d of %d games at home" % [home[i], length])
		if length < season.teams.size():
			var met: Dictionary[int, bool] = {}
			for game: Season.Game in season.own_games():
				met[game.other(MILD)] = true
			check(met.size() == length, "the same team twice in a short season")


func test_table_adds_up() -> void:
	var season: Season = Season.begin(MILD, 20, 7)
	season.sim_games(20)
	var wins: int = 0
	var losses: int = 0
	var scored: int = 0
	var let_in: int = 0
	var before: int = 1000
	for line: Season.Line in season.table():
		check(line.games() == 20, "%d games in the table" % line.games())
		check(line.points == line.wins * 2 + line.late_losses, "points do not add up")
		check(line.points <= before, "the table is out of order")
		before = line.points
		wins += line.wins
		losses += line.losses + line.late_losses
		scored += line.scored
		let_in += line.let_in
	check(wins == losses and scored == let_in, "wins %d losses %d, goals %d against %d" % [wins, losses, scored, let_in])


## Your own result goes in as it was, and the others play that day too.
func test_playing_a_game() -> void:
	var season: Season = Season.begin(MILD, 10, 3)
	var game: Season.Game = season.next_game()
	season.play(Vector2i(2, 2), false)
	check(not game.played(), "a tie was taken")
	season.play(Vector2i(4, 3), true)
	check(game.score == Vector2i(4, 3) and game.late, "the score was not kept")
	for other: Season.Game in season.games:
		check(other.played() == (other.day == game.day), "the wrong games were played")
	check(season.next_game() != game and season.next_game().day == season.next_day(), "the next game is wrong")


func test_simming_to_a_date() -> void:
	var season: Season = Season.begin(MILD, 41, 3)
	var day: int = season.own_games()[7].day
	season.sim_to(day)
	check(season.own_games()[7].played() and not season.own_games()[8].played(), "stopped on the wrong day")
	season.sim_to(day + 1)
	check(not season.own_games()[8].played(), "a day without games played one")
	season.sim_games(5)
	check(season.own_games()[12].played() and not season.own_games()[13].played(), "5 games were not 5")


func test_playoffs() -> void:
	for seed_value: int in range(1, 13):
		var season: Season = Season.begin(MILD, 10, seed_value)
		season.sim_games(10)
		check(season.in_playoffs() and season.series.size() == 8, "%d series in the first round" % season.series.size())
		var lines: Array[Season.Line] = season.table()
		check(season.series[0].clubs == Vector2i(lines[0].club, lines[15].club), "first does not meet sixteenth")
		check((season.next_game() != null) == (Season.place_of(MILD, lines) < 16), "in or out does not match the table")
		season.sim_all()
		check(season.series.size() == 15 and season.champion() >= 0 and season.next_game() == null, "the playoffs did not finish")
		for which: int in season.series.size():
			var fight: Season.Series = season.series[which]
			check(maxi(fight.wins.x, fight.wins.y) == 2 and mini(fight.wins.x, fight.wins.y) < 2, "a series ended %s" % fight.wins)
			check(fight.seeds.x < fight.seeds.y, "the better team is not first")
			var count: int = season.games.filter(func(game: Season.Game) -> bool: return game.series == which).size()
			check(count == fight.wins.x + fight.wins.y, "%d games in a series of %s" % [count, fight.wins])
		season.sim_day()
		check(season.is_over(), "played on after the final")


## First and second can only meet in the final.
func test_bracket() -> void:
	var order: Array[int] = Season._bracket(16)
	var sorted: Array[int] = order.duplicate()
	sorted.sort()
	var wanted: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7]
	check(sorted == wanted, "not everybody is in: %s" % [order])
	check((order.find(0) < 4) != (order.find(1) < 4), "first and second are on the same side")


## A season that was put away and opened again goes on exactly the same.
func test_saving() -> void:
	for days: int in [4, 14]:
		var season: Season = Season.begin(MILD, 10, 99)
		season.sim_games(days)
		season.write(KEPT)
		var again: Season = Season.read(KEPT)
		check(again != null, "nothing came back")
		if again == null:
			return
		check(again.club == MILD and again.length == 10 and again.next_day() == season.next_day(), "something was lost")
		season.sim_all()
		again.sim_all()
		check(season.champion() == again.champion(), "it went another way after loading")
		for i: int in season.games.size():
			check(season.games[i].score == again.games[i].score, "game %d ended differently" % i)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(KEPT))
	check(Season.read(KEPT) == null, "a season out of nowhere")


## Good teams end up high and bad ones low, but not always, and scores look like hockey.
func test_good_teams_win_more() -> void:
	var best: float = 0.0
	var worst: float = 0.0
	var goals: float = 0.0
	var late: float = 0.0
	var top: float = 0.0
	var bottom: float = 0.0
	const RUNS: int = 6
	for seed_value: int in RUNS:
		var season: Season = Season.begin(MILD, 82, seed_value + 1)
		season.sim_games(82)
		var lines: Array[Season.Line] = season.table()
		top += lines[0].points / float(RUNS)
		bottom += lines[31].points / float(RUNS)
		for line: Season.Line in lines:
			if League.CLUBS[line.club].contains("avalunch"):
				best += line.points / float(RUNS)
			if League.CLUBS[line.club].contains("coconuts"):
				worst += line.points / float(RUNS)
			goals += line.scored / (82.0 * 32.0 * RUNS)
			late += line.late_losses / (82.0 * 16.0 * RUNS)
	print("      Avalunch %.0f points, Coconuts %.0f, first %.0f, last %.0f, %.2f goals a team, %.0f%% late" % [best, worst, top, bottom, goals, late * 100.0])
	check(best > 105.0 and best < 130.0, "the best team gets %.0f points" % best)
	check(worst > 45.0 and worst < 75.0, "the worst team gets %.0f points" % worst)
	check(goals > 2.6 and goals < 3.6, "%.2f goals a team" % goals)


## The cup, its photo, and who lost the final.
func test_the_cup() -> void:
	var season := Season.begin(4, 10, 7)
	check(season.champion() == Season.NOBODY, "nobody has won before it is over")
	season.sim_all()
	var final: Season.Series = season.series.back()
	check(season.beaten() != season.champion(), "the one who lost is not the champion")
	check(season.beaten() in [final.clubs.x, final.clubs.y] and season.champion() in [final.clubs.x, final.clubs.y], "both were in the final")
	check(season.photo_words().size() == 2 and League.club(season.champion()).nickname in season.photo_words()[0], "their name is under the photo")


func test_best_skater() -> void:
	for which: int in League.size():
		var kit: TeamData = League.club(which)
		var man: int = kit.best_skater()
		check(man >= 0 and man < kit.skaters(), "%s has a best skater" % kit.nickname)


## Every size of playoffs with every length of series, for the clubs and for the countries.
func test_playoffs_as_you_like_them() -> void:
	for league: League.Group in [League.Group.AHA, League.Group.INTERNATIONAL] as Array[League.Group]:
		for many: int in [4, 8, 16]:
			for needed: int in range(1, Season.MOST_NEEDED + 1):
				var plan := Season.Plan.new()
				plan.league = league
				plan.teams_in = many
				plan.needed = needed
				var own: int = League.teams_of(league)[2]
				var season: Season = Season.begin(own, 10, many * 10 + needed, null, plan)
				var wanted: int = mini(many, season.teams.size())
				check(season.own_games().size() == 10 and season.table().size() == season.teams.size(), "the season is not 10 games")
				season.sim_all()
				check(season.series.size() == wanted - 1, "%d series for %d teams" % [season.series.size(), wanted])
				check(season.champion() in season.teams, "nobody won")
				for fight: Season.Series in season.series:
					check(maxi(fight.wins.x, fight.wins.y) == needed and mini(fight.wins.x, fight.wins.y) < needed, "a series to %d ended %s" % [needed, fight.wins])


## Straight into the bracket, clubs and countries together, and it can be put away and opened again.
func test_a_tournament() -> void:
	const AT: String = "user://test_cup.cfg"
	for seed_value: int in range(1, 9):
		var sure: Array[int] = [MILD, 33]
		var all: Array[int] = League.teams_of(League.Group.AHA) + League.teams_of(League.Group.INTERNATIONAL)
		var field: Array[int] = Season.draw_field(sure, all, 8, seed_value)
		check(field.size() == 8 and MILD in field and 33 in field, "the field is %s" % [field])
		var cup: Season = Season.begin_cup(MILD, field, 2, seed_value)
		check(cup.is_cup and cup.series.size() == 4 and cup.next_game() != null and cup.next_day() == 0, "it starts with the bracket")
		check(cup.round_words(0) == "Quarterfinals", "the first round is the %s" % cup.round_words(0))
		cup.play(Vector2i(4, 1), false)
		cup.write(AT)
		var again: Season = Season.read(AT)
		check(again != null and again.is_cup and again.teams == cup.teams and again.needed == 2, "it came back another one")
		cup.sim_all()
		again.sim_all()
		check(cup.series.size() == 7 and cup.champion() == again.champion(), "it went another way after loading")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(AT))


## A season from before the countries has none of the new parts.
func test_an_old_season_goes_on() -> void:
	var season: Season = Season.begin(MILD, 10, 4)
	season.sim_games(3)
	var all: Dictionary = season.to_save()
	all["clubs"] = Array(League.CLUBS).slice(0, 32)
	for part: String in ["teams", "teams_in", "needed", "cup"]:
		all.erase(part)
	var again: Season = Season.from_save(all)
	check(again != null and again.teams.size() == 32 and again.teams_in == 16 and again.needed == 2, "an old season was thrown away")


## What a friend sends may be anything.
func test_nonsense_is_not_a_season() -> void:
	var good: Dictionary = Season.begin_cup(33, League.teams_of(League.Group.INTERNATIONAL), 1, 3).to_save()
	check(Season.from_save(good) != null, "a good one is taken")
	var bad: Dictionary[String, Variant] = {"teams": PackedInt32Array([1, 1, 2, 3]), "teams_in": 7, "needed": 99, "games": PackedInt32Array([1, 2]), "series": "words", "clubs": 4}
	for part: String in bad:
		var one: Dictionary = good.duplicate()
		one[part] = bad[part]
		check(Season.from_save(one) == null, "%s was believed" % part)
	check(Season.from_save({}) == null, "nothing is a season")


## Two wins out of three, while another series still needs its third game: that is the next round, not the end.
func test_through_early_is_not_out() -> void:
	var waited: int = 0
	for seed_value: int in 60:
		var season: Season = Season.begin(seed_value % 32, 10, seed_value)
		while not season.is_over():
			season.sim_day()
			if season.is_waiting():
				waited += 1
				season.sim_wait()
				check(season.next_game() != null, "seed %d: won his series and has no game" % seed_value)
	check(waited > 5, "it only came up %d times" % waited)


func test_a_pro_plays_on_until_he_loses_a_series() -> void:
	var through: int = 0
	for seed_value: int in 12:
		var him := CreatedPlayer.new()
		var career: ProCareer = ProCareer.begin(him, ProLines.Position.WING, 5, 20, seed_value)
		while career.history.is_empty():
			career.sim_game()
			career.cards.clear()
		var fight: Season.Series = career.season.own_series()
		if fight == null:
			continue
		through += int(fight.round > 0)
		var missed: int = career.season.own_games().filter(func(game: Season.Game) -> bool: return game.played()).size() - int(career.history[0]["games"])
		check(missed == 0, "seed %d: his team played %d games after his season was over" % [seed_value, missed])
	check(through > 0, "nobody ever got past the first round")
