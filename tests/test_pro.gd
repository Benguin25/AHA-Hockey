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
