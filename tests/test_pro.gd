extends TestCase
## A career: the draft, growing, lines, trades, contracts and the saved file.

const KEPT := "user://test_pro.cfg"
const KEPT_SEASON := "user://test_pro_season.cfg"


func career(size: int = 5, seed_value: int = 3, position: int = ProLines.Position.WING, length: int = 10) -> ProCareer:
	var him := CreatedPlayer.new()
	him.name = "TESTY"
	him.number = 34
	return ProCareer.begin(him, position, size, length, seed_value)


func clear_cards(pro: ProCareer) -> void:
	while not pro.cards.is_empty():
		pro.answer(0)


func test_the_teams_are_whole() -> void:
	for size: int in [3, 5]:
		for position: int in 3:
			var pro: ProCareer = career(size, 3, position)
			for drafted: bool in [false, true]:
				if drafted:
					pro.sim_game()
					clear_cards(pro)
				var game: League.Matchup = pro.matchup()
				for side: int in 2:
					var kit: TeamData = game.squad(side)
					var numbers: Dictionary[int, bool] = {}
					for number: int in kit.player_numbers:
						numbers[number] = true
					check(kit.skaters() == 18 and kit.backs.size() == 6 and numbers.size() == 20, "not a whole team")
				check("TESTY" not in League.club(game.clubs.x).player_names, "the real team was changed")
				var both: Array[Array] = pro.lines_for(game)
				var me: int = pro.place_on(game.squad(0))
				check(me >= 0 and (me in game.squad(0).backs) == (position == ProLines.Position.DEFENSE), "he took the wrong man's place")
				var spot: int = ProLines.spot_of(position, size)
				var men: Dictionary[int, bool] = {}
				var there: bool = false
				for u: Shifts.Unit in both[0]:
					there = there or spot in u.spots and u.man_at(pro.line if drafted else 1, spot) == me
					for one: PackedInt32Array in u.lines:
						for man: int in one:
							check(not men.has(man), "somebody is on two lines")
							men[man] = true
				check(there, "he is not in his spot")
				check(men.size() == (18 if size == 5 else 11), "%d men have a line" % men.size())


func test_the_draft() -> void:
	var good: ProCareer = career()
	good._draft(96.0)
	var bad: ProCareer = career()
	bad._draft(25.0)
	check(good.pick == 1 and bad.pick == 224, "picks %d and %d" % [good.pick, bad.pick])
	check(good.points > 0 and bad.points == 0, "a good tryout is worth nothing")
	check(good.is_on_last_line() and good.season.club == good.club, "a rookie starts at the bottom")


func test_playing_well_and_badly() -> void:
	var pro: ProCareer = career(5, 5, ProLines.Position.WING, 82)
	pro._draft(70.0)
	clear_cards(pro)
	var none: Dictionary[String, int] = {}
	for i: int in 6:
		pro._take_in(none, 90.0, 5.0)
	check(pro.line < 3 and pro.points >= 30, "good games did not help: line %d, %d points" % [pro.line, pro.points])
	var was: int = pro.club
	var line: int = pro.line
	for i: int in 40:
		clear_cards(pro)
		pro._take_in(none, 35.0, 1.0)
		if i == 4:
			check(pro.line > line, "bad games did not cost him his line")
		pro._what_now(false)
		if pro.club != was:
			break
	check(pro.club != was and pro.season.club == pro.club, "nobody ever got rid of him")
	check(pro.season.next_game().has(pro.club), "his next game is not his new team's")


func test_growing() -> void:
	var pro: ProCareer = career()
	pro.points = 10
	var before: int = pro.player.skills[0]
	pro.buy(0)
	check(pro.player.skills[0] == before + 1 and pro.points == 9, "a point bought nothing")
	pro.player.skills[1] = 95
	check(pro.price_of(1) == pro.tuning.price[-1] and pro.price_of(1) > pro.price_of(0), "the last points should be dear")
	pro.player.skills[2] = Skills.MOST
	check(not pro.can_buy(2), "better than the best")
	pro.points = 0
	pro.buy(0)
	check(pro.player.skills[0] == before + 1, "bought for nothing")


func test_five_seasons() -> void:
	for seed_value: int in 4:
		var pro: ProCareer = career(3, seed_value + 1, seed_value % 3)
		var signed: int = 0
		for i: int in 2000:
			if pro.history.size() == 5 and pro.cards.is_empty():
				break
			if not pro.cards.is_empty():
				signed += int(pro.cards[0]["title"] == "Your contract is up")
				pro.answer(i % 3)
			elif pro.closed:
				pro.start_season()
			else:
				pro.sim_game()
				for skill: int in Skills.NAMES.size():
					pro.buy(skill)
		check(pro.history.size() == 5, "only %d seasons" % pro.history.size())
		check(signed >= 1 and pro.years_left > 0, "no contract")
		check(pro.pay >= 750, "paid %d" % pro.pay)
		var goals: Array = pro.history.map(func(s: Dictionary) -> String: return "%d+%d in %d" % [s["goals"], s["assists"], s["games"]])
		print("      %s, overall %d, %s, %d fans, line %d" % [goals, pro.overall(), ProCareer.money(pro.pay), pro.fans, pro.line + 1])


func test_it_is_kept() -> void:
	var pro: ProCareer = career()
	pro.sim_game()
	clear_cards(pro)
	pro.sim_games(3)
	pro.write(KEPT, KEPT_SEASON)
	var back: ProCareer = ProCareer.read(KEPT, KEPT_SEASON)
	check(back != null, "it did not come back")
	if back == null:
		return
	for part: StringName in ProCareer.KEPT:
		check(back.get(part) == pro.get(part), "%s came back as %s, not %s" % [part, back.get(part), pro.get(part)])
	check(back.player.skills == pro.player.skills and back.season.next_game().day == pro.season.next_game().day, "he or his season changed")
	# The same thing happens next, too.
	clear_cards(pro)
	clear_cards(back)
	pro.sim_game()
	back.sim_game()
	check(back.last == pro.last, "it went on differently")
	for file: String in [KEPT, KEPT_SEASON]:
		DirAccess.remove_absolute(file)


## Every game he plays gives sane numbers, and the grades are spread out.
func test_grades_of_a_real_game_3_a() -> void:
	_grade_a_game(3, 0)


func test_grades_of_a_real_game_3_b() -> void:
	_grade_a_game(3, 1)


func test_grades_of_a_real_game_3_c() -> void:
	_grade_a_game(3, 2)


func test_grades_of_a_real_game_5_a() -> void:
	_grade_a_game(5, 0)


func test_grades_of_a_real_game_5_b() -> void:
	_grade_a_game(5, 1)


func test_grades_of_a_real_game_5_c() -> void:
	_grade_a_game(5, 2)


## One size and position each, so they can run side by side.
func _grade_a_game(size: int, position: int) -> void:
	var pro_level: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var pro: ProCareer = career(size, 11 + position, position)
	pro.sim_game()
	clear_cards(pro)
	var game: League.Matchup = pro.matchup()
	var config: MatchConfig = ProLines.fit((load(GameSettings.CONFIGS[0 if size == 3 else 1]) as MatchConfig).duplicate() as MatchConfig)
	config.period_seconds = 120.0
	var sim := MatchSim.new(load(config.rink_file) as RinkSpec, tuning(), config, position + 1, [pro_level, pro_level] as Array[AiLevel], load(config.ai_file) as AiTuning)
	sim.set_skills([game.squad(0).all_skills(), game.squad(1).all_skills()], [game.squad(0).goalie_skills, game.squad(1).goalie_skills])
	sim.set_lines(pro.lines_for(game))
	var night := ProNight.new(pro.tuning, pro.place_on(game.squad(0)), position, 5)
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	while sim.phase != MatchSim.Phase.OVER and sim.tick_count < 60 * 60 * 30:
		sim.tick(inputs)
		night.update(sim)
	check(night.ice > 40.0 and night.ice < 300.0, "%d seconds on the ice" % night.ice)
	check(night.tasks.size() == 3, "no goals from the coach")
	check(night.grade() > 15.0, "a %s" % night.grade())
	print("      " + "%s %ds %s" % [ProNight.letter(night.grade(), pro.tuning), night.ice, night.counts])


## A night that ended with him hurt.
func _hurt_night(pro: ProCareer, knocked_out: bool) -> ProNight:
	var night := ProNight.new(pro.tuning, 0, pro.position, 1)
	night.hurt = true
	night.knocked_out = knocked_out
	night.hurt_words = "Hit by Berg in the 2nd period"
	return night


func test_an_injury_costs_him_games_or_skills() -> void:
	for answer: int in 2:
		for knocked_out: bool in [false, true]:
			var pro: ProCareer = career()
			pro._draft(70.0)
			clear_cards(pro)
			pro.finish_game(_hurt_night(pro, knocked_out), Vector2i(3, 1), false)
			var card: Dictionary = pro.cards[0]
			check(card.get("kind", "") == "injury", "the trainer said nothing")
			var games: int = card["games"]
			check(games >= 1 and games <= (3 if knocked_out else 5), "out for %d games" % games)
			var before: int = pro.season.own_games().filter(func(game: Season.Game) -> bool: return game.played()).size()
			var words: String = pro.answer(answer)
			var played: int = pro.season.own_games().filter(func(game: Season.Game) -> bool: return game.played()).size() - before
			if answer == 0:
				check(played == games and int(pro.totals["games"]) == 1 and pro.sore_games == 0 and pro.out_games == 0, "missed %d of %d" % [played, games])
				check(words.contains("missed"), "nobody told him how it went")
				check(pro.season.next_game() == null or pro.season.next_game().day == int(card["day"]), "back on the wrong day")
			else:
				check(played == 0 and pro.sore_games == games, "he should play hurt for %d games" % games)
				var squad: TeamData = pro.matchup().squad(0)
				check(squad.skills_of(pro.place_on(squad))[0] == pro.player.skills[0] - pro.tuning.sore_cost, "playing hurt costs him nothing")
				var none: Dictionary[String, int] = {}
				for i: int in games:
					pro._take_in(none, 62.0, 0.0)
				check(pro.sore_games == 0, "it never heals")
	var safe: ProCareer = career()
	safe.injuries = false
	safe._draft(70.0)
	clear_cards(safe)
	safe.finish_game(_hurt_night(safe, false), Vector2i(3, 1), false)
	check(safe.cards.all(func(card: Dictionary) -> bool: return card.get("kind", "") != "injury"), "injuries are off")


func test_asking_for_a_trade() -> void:
	var yes: Array[int] = [0, 0]
	for good: int in 2:
		for seed_value: int in 14:
			var pro: ProCareer = career(5, seed_value + 1, ProLines.Position.WING, 20)
			pro.trades = false
			pro._draft(70.0)
			clear_cards(pro)
			var none: Dictionary[String, int] = {}
			for i: int in 5:
				pro._take_in(none, 80.0 if good == 1 else 50.0, 0.0)
			clear_cards(pro)
			var wanted: Array[int] = [League.next(pro.club, 1), League.next(pro.club, 2)]
			var was: int = pro.club
			var coach: float = pro.coach
			var fans: float = pro.fans
			pro.ask_for_trade(wanted)
			check(pro.coach < coach and pro.fans < fans and not pro.can_ask(), "asking costs nothing")
			var games: int = 0
			while not pro.asked.is_empty() and games < 10:
				clear_cards(pro)
				pro._take_in(none, 80.0 if good == 1 else 50.0, 0.0)
				pro._what_now(true)
				games += 1
			check(games >= pro.tuning.ask_least and games <= pro.tuning.ask_most, "an answer after %d games" % games)
			check(pro.club == was or pro.club in wanted and pro.season.club == pro.club, "sent somewhere he never named")
			yes[good] += int(pro.club != was)
	check(yes[1] > yes[0] and yes[0] < 11, "good form should help: %s of 14" % [yes])


func test_nobody_trades_him_if_he_said_so() -> void:
	var pro: ProCareer = career(5, 5, ProLines.Position.WING, 82)
	pro.trades = false
	pro._draft(70.0)
	var was: int = pro.club
	var none: Dictionary[String, int] = {}
	for i: int in 40:
		clear_cards(pro)
		pro._take_in(none, 30.0, 0.0)
		pro._what_now(false)
	check(pro.club == was, "traded all the same")


func test_the_letter() -> void:
	var pro: ProCareer = career()
	pro._draft(70.0)
	clear_cards(pro)
	var none: Dictionary[String, int] = {}
	pro.mates = 70.0
	var seen: String = ""
	for i: int in pro.length:
		pro._take_in(none, 80.0, 0.0)
		seen += str(pro.letter)
	check(seen == "0000111112", "letters came at %s" % seen)
	var kit: TeamData = pro.matchup().squad(0)
	check(kit.letters.get(pro.place_on(kit), "") == "C", "there is no C on his chest")
	for i: int in 5:
		pro._take_in(none, 40.0, 0.0)
	check(pro.letter == ProCareer.Letter.NONE, "a slump should cost it")
	var disliked: ProCareer = career()
	disliked._draft(70.0)
	disliked.mates = 10.0
	for i: int in 10:
		disliked.mates = 10.0
		disliked._take_in(none, 80.0, 0.0)
	check(disliked.letter == ProCareer.Letter.NONE, "nobody likes him, and he is captain")


func test_how_a_career_starts() -> void:
	var plan := ProCareer.Plan.new()
	plan.way = ProCareer.Way.PICK
	plan.wishes = [4]
	var him := CreatedPlayer.new()
	him.name = "TESTY"
	var pro: ProCareer = ProCareer.begin(him, 0, 5, 10, 3, plan)
	check(pro.drafted and pro.club == 4 and pro.season.club == 4 and pro.is_on_last_line() and pro.season.next_game().has(4), "he should be on the team he picked")
	var got: Array[int] = [0, 0]
	for good: int in 2:
		for seed_value: int in 16:
			plan.way = ProCareer.Way.WISHES
			plan.wishes = [1, 5, 9]
			pro = ProCareer.begin(him, 0, 5, 10, seed_value, plan)
			pro._draft(95.0 if good == 1 else 40.0)
			got[good] += int(pro.club in plan.wishes)
	check(got[1] > got[0] and got[1] > 11 and got[0] > 1, "his teams took him %s of 16 times" % [got])
	var sums: Dictionary[int, bool] = {}
	for style: int in ProCreator.STYLES.size():
		var sum: int = 0
		for skill: int in ProCareer.rookie_skills(1, style, pro.tuning):
			sum += skill
			check(skill >= Skills.LEAST and skill <= Skills.MOST, "a skill of %d" % skill)
		sums[sum] = true
	check(sums.size() == 1 and pro.tuning.styles.size() == ProCreator.STYLES.size(), "one style is better than another: %s" % [sums.keys()])


func test_an_old_career_goes_on() -> void:
	var pro: ProCareer = career()
	pro.sim_game()
	clear_cards(pro)
	pro.letter = 1
	pro.asked = [2, 3]
	pro.asked_left = 2
	pro.write(KEPT, KEPT_SEASON)
	var again: ProCareer = ProCareer.read(KEPT, KEPT_SEASON)
	check(again != null and again.letter == 1 and again.asked.size() == 2 and again.asked[1] == 3 and again.asked_left == 2, "the new things are not kept")
	var file := ConfigFile.new()
	file.load(KEPT)
	for part: StringName in ProCareer.NEWER:
		file.erase_section_key("pro", part)
	file.save(KEPT)
	again = ProCareer.read(KEPT, KEPT_SEASON)
	check(again != null and again.letter == 0 and again.injuries and again.trades, "a career from before is lost")


## Every simmed game has its page, the pages add up, and the best scorer of the league is the MVP.
func test_his_stats_and_the_mvp() -> void:
	var clubs: Array[TeamData] = []
	for i: int in League.size():
		clubs.append(League.club(i))
	var pro: ProCareer = career(5, 4)
	pro.sim_game()
	clear_cards(pro)
	check(pro.book.is_empty(), "the tryout is no game of the season")
	pro.sim_games(1)
	clear_cards(pro)
	for i: int in 200:
		if pro.closed:
			break
		pro.sim_game()
		if not pro.closed:
			clear_cards(pro)
	var goals: int = 0
	var plus: int = 0
	for page: Dictionary in pro.book:
		goals += int(page["goals"])
		plus += int(page["plus"])
		check(int(page["goals"]) + int(page["assists"]) <= int(page["us"]), "more points than goals")
		check(int(page["plus"]) <= int(page["us"]) and int(page["plus"]) >= -int(page["them"]), "plus %d" % page["plus"])
	check(pro.book.size() == pro.totals["games"] and goals == pro.totals["goal"] and plus == pro.totals["goal_for"] - pro.totals["goal_against"], "the pages do not add up")
	var race: ScoringRace = ScoringRace.of(pro)
	var him: ScoringRace.Row = race.rows[race.place_of_him()]
	check(him.games == 10 and him.goals <= goals, "%d regular games" % him.games)
	var told: int = 0
	var scored: int = 0
	for row: ScoringRace.Row in race.rows:
		told += row.goals
	for game: Season.Game in pro.season.games:
		if game.series < 0:
			scored += game.score.x + game.score.y
	check(told == scored, "%d goals in the race, %d scored" % [told, scored])
	check(pro.history.back()["mvp"] == race.is_his(), "the wrong MVP")
	# The same season with him far ahead.
	pro.closed = false
	pro.cards.clear()
	pro.history.clear()
	pro.totals["assist"] = 500
	pro._close_season()
	check(pro.history.back()["mvp"] and pro.cards[0]["title"] == "You're the MVP", "the most points and no MVP")


## In a game he played himself, whoever really scored has the goals.
func test_a_played_game_counts_for_everybody() -> void:
	var pro: ProCareer = career(5, 6)
	pro.sim_game()
	clear_cards(pro)
	var game: Season.Game = pro.season.next_game()
	var foe: int = game.other(pro.club)
	var night := ProNight.new(pro.tuning, pro.place_on(pro.matchup().squad(0)), pro.position, 1)
	night.counts = {"goal": 2, "assist": 1, "shot": 4, "goal_for": 3, "goal_against": 1}
	var men: Dictionary[Vector2i, Dictionary] = {Vector2i(0, night.man): {"goal": 2, "assist": 1}, Vector2i(0, (night.man + 1) % 18): {"goal": 1, "assist": 2},
		Vector2i(1, 5): {"goal": 1, "hit": 3}, Vector2i(1, MatchStats.GOALIE): {"save": 20}}
	pro.finish_game(night, Vector2i(3, 1), false, men)
	pro.write(KEPT, KEPT_SEASON)
	var back: ProCareer = ProCareer.read(KEPT, KEPT_SEASON)
	check(back != null and back.book == pro.book and back.book[0]["plus"] == 2 and not back.book[0]["sim"], "the page is not kept")
	var found: Array[int] = [0, 0, 0]
	for row: ScoringRace.Row in ScoringRace.of(back).rows:
		if row.is_him():
			found[0] = row.points()
		elif row.club == pro.club:
			found[1] += row.goals * 10 + row.assists
		elif row.club == foe:
			found[2] += row.goals * 10 + row.assists
	check(found == [3, 12, 10], "points %s" % [found])
	for file: String in [KEPT, KEPT_SEASON]:
		DirAccess.remove_absolute(file)


## A good season gets him called up, the cup is played out, and then the career goes on.
func test_his_country_calls() -> void:
	const AT: String = "user://test_worlds.cfg"
	const SEASON_AT: String = "user://test_worlds_season.cfg"
	var went: int = 0
	var titles: int = 0
	for seed_value: int in range(1, 13):
		var plan := ProCareer.Plan.new()
		plan.country = 32 + seed_value % 8
		plan.injuries = false
		plan.trades = false
		var pro: ProCareer = ProCareer.begin(CreatedPlayer.new(), 0, 5, 10, seed_value, plan)
		# Good enough to be noticed, except for one of them.
		if seed_value > 1:
			pro.player.skills.fill(92)
		var guard: int = 0
		while not (pro.closed and pro.cards.is_empty()) and guard < 500:
			guard += 1
			if not pro.cards.is_empty():
				pro.answer(0)
			else:
				pro.sim_game()
			if pro.in_worlds():
				break
		if not pro.in_worlds():
			check(pro.can_start_season(), "nobody called and nothing goes on")
			continue
		went += 1
		while not pro.cards.is_empty():
			pro.answer(0)
		check(not pro.can_start_season() and not pro.is_resting() and pro.team() == plan.country, "he is with his country")
		var game: League.Matchup = pro.matchup()
		check(game.clubs.x == plan.country and pro.place_on(game.squad(0)) >= 0, "he is not on his country's team")
		check(game.squad(0).letters.get(pro.place_on(game.squad(0)), "") == "", "his letter stays with the club")
		var games: int = pro.totals["games"]
		pro.write(AT, SEASON_AT)
		var again: ProCareer = ProCareer.read(AT, SEASON_AT)
		check(again != null and again.in_worlds() and again.worlds.next_game().clubs == pro.worlds.next_game().clubs, "the tournament was not kept")
		while pro.in_worlds():
			pro.sim_games(1)
		if again != null:
			while again.in_worlds():
				again.sim_games(1)
			check(again.history.back().get("worlds") == pro.history.back().get("worlds"), "it went another way after loading")
		check(pro.totals["games"] == games, "a game for his country counts for the club")
		check(pro.is_champion() == (pro.history.back()["worlds"] == "won"), "the cup is not his")
		if pro.is_champion():
			titles += 1
			check(pro.cup_matchup().clubs.x == plan.country, "the wrong team lifts it")
		while not pro.cards.is_empty():
			pro.answer(0)
		check(pro.can_start_season(), "there is no next season")
		pro.start_season()
		check(pro.season.next_game() != null and pro.team() == pro.club, "he is not back with his club")
	print("      called up %d times out of 12, won it %d times" % [went, titles])
	check(went >= 6, "his country only called %d times" % went)
	for file: String in [AT, SEASON_AT]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
