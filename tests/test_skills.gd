extends TestCase
## Player stats: what they do on the ice, what they make of a team, and created players.


func _all(value: int) -> PackedInt32Array:
	var made := PackedInt32Array()
	for i: int in Skills.NAMES.size():
		made.append(value)
	return made


func _player(name: String = "HOLT", number: int = 9) -> CreatedPlayer:
	var made := CreatedPlayer.new()
	made.name = name
	made.number = number
	made.left = true
	made.face = 3
	made.skills = PackedInt32Array([80, 95, 70, 85, 75, 70])
	return made


func test_everybody_has_stats_and_the_league_is_average() -> void:
	var t: SimTuning = tuning()
	var sums := Vector3.ZERO
	for which: int in League.size():
		var kit: TeamData = League.club(which)
		check(kit.skaters() == kit.player_names.size() - 2, "%s: %d skaters have stats" % [kit.nickname, kit.skaters()])
		for man: int in kit.skaters():
			check(Skills.good(kit.skills_of(man), Skills.NAMES.size()), "%s has a strange man" % kit.nickname)
		check(Skills.good(kit.goalie_skills, Skills.GOALIE_NAMES.size()), "%s has a strange goalie" % kit.nickname)
		sums += Vector3(kit.offense(), kit.defense(), kit.goalie())
		check(League.dressed(which, League.Wear.SPECIAL).offense() == kit.offense(), "another jersey made them better")
	sums /= League.size()
	for value: float in [sums.x, sums.y, sums.z]:
		check(absf(value - t.skill_middle) < 2.0, "the league averages %s" % sums)


func test_a_team_is_the_average_of_its_players() -> void:
	var kit := TeamData.new()
	kit.skater_skills = PackedInt32Array([80, 80, 80, 80, 50, 50, 60, 60, 60, 60, 90, 90])
	kit.goalie_skills = PackedInt32Array([70, 80, 90])
	check(kit.offense() == 70 and kit.defense() == 70 and kit.goalie() == 80, "%d %d %d" % [kit.offense(), kit.defense(), kit.goalie()])


func test_the_shown_ratings_are_spread_like_chel() -> void:
	var overall: Array[int] = []
	for which: int in League.size():
		overall.append(League.club(which).shown_ratings()[0])
	overall.sort()
	print("      overall: ", overall)
	check(overall[-1] >= 93 and overall[-3] >= 90, "no great teams: %s" % [overall])
	check(overall[0] >= 57 and overall[0] <= 63, "no bad teams: %s" % [overall])
	check(overall.filter(func(n: int) -> bool: return n >= 80).size() >= 16, "half the teams should be in the 80s or 90s: %s" % [overall])


func test_an_average_man_plays_as_if_there_were_no_stats() -> void:
	var plain: MatchSim = match_sim(4)
	var rated: MatchSim = match_sim(4)
	var middle: Array[PackedInt32Array] = [_all(75), _all(75), _all(75)]
	rated.set_skills([middle, middle], [PackedInt32Array([75, 75, 75]), PackedInt32Array([75, 75, 75])])
	var none: Array[SkaterInput] = []
	none.resize(6)
	for i: int in 3600:
		plain.tick(none)
		rated.tick(none)
	check(plain.puck.pos.is_equal_approx(rated.puck.pos) and plain.score == rated.score, "the games went different ways")


func test_better_stats_help() -> void:
	var t: SimTuning = tuning()
	var worst := SkaterState.new()
	var best := SkaterState.new()
	worst.skills = _all(50)
	best.skills = _all(99)
	check(Skating.quickness(best, t) > 1.03 and Skating.quickness(worst, t) < 0.97, "speed does nothing")
	check(Contact._steal_factor(best, worst, t) > 1.2 and Contact._steal_factor(worst, best, t) < 0.8, "stealing and hands do nothing")
	var spread: Array[float] = [0.0, 0.0]
	for i: int in 2:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for n: int in 300:
			var v: Vector3 = Shooting.release([worst, best][i] as SkaterState, Vector3(0, 0.02, 0), Vector3(0, 0, -15), "wrist", 0.0, t, rng)
			spread[i] += absf(atan2(v.x, -v.z))
	check(spread[1] < spread[0] * 0.65, "good shooters miss as much: %s" % [spread])
	var level: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var wall: AiLevel = Skills.goalie_level(level, PackedInt32Array([99, 99, 99]), t)
	check(wall.goalie_reaction < level.goalie_reaction and wall.goalie_read_error < level.goalie_read_error and wall.goalie_hand_speed > level.goalie_hand_speed, "a great goalie is no better")
	check(level.goalie_reaction > 0.0 and level != wall, "the level itself was changed")


func test_a_new_man_brings_his_own_stats() -> void:
	var sim: MatchSim = match_sim(1)
	var men: Array[PackedInt32Array] = [_all(60), _all(70), _all(80), _all(90)]
	sim.set_skills([men, men], [PackedInt32Array(), PackedInt32Array()])
	check(sim.skaters[1].skills == _all(70), "man 1 has somebody else's stats")
	sim.put_man(sim.skaters[1], 3)
	check(sim.skaters[1].skills == _all(90), "the man from the bench plays like the one who left")
	sim.put_man(sim.skaters[1], 8)
	check(sim.skaters[1].skills.is_empty(), "a man without stats should be average")


func test_created_players_stay_inside_their_points() -> void:
	var him := CreatedPlayer.new()
	check(him.is_good() and him.points_left() == 30, "a new one starts with %d" % him.points_left())
	him.turn_skill(0, 99)
	check(him.skills[0] == 99 and him.points_left() == 6, "24 more should fit")
	him.turn_skill(1, 20)
	check(him.skills[1] == 81 and him.points_left() == 0, "spent more than there was")
	him.turn_skill(1, -99)
	check(him.skills[1] == Skills.LEAST and him.is_good(), "went below the lowest")
	check(CreatedPlayer.from_save(him.to_save()).same(him), "saving changed him")
	him.skills[2] = 99
	him.skills[3] = 99
	var p := Packet.new()
	him.write(p)
	check(CreatedPlayer.read(Packet.from(p.bytes)) == null, "a cheater came through")
	check(CreatedPlayer.from_save(him.to_save()) == null, "a cheater was loaded")
	check(CreatedPlayer.from_save({}) == null and CreatedPlayer.read(Packet.from(PackedByteArray([200, 1]))) == null, "nonsense was accepted")


func test_he_takes_the_first_place_on_one_side_only() -> void:
	var made := League.Matchup.new(0, 0)
	made.invite(0, _player("HOLT", League.club(0).player_numbers[4]))
	made.invite(0, _player("ZED", 98))
	var ours: TeamData = made.squad(0)
	var theirs: TeamData = made.squad(1)
	check(ours.player_names[0] == "HOLT" and ours.player_names[1] == "ZED" and ours.face_of(0, 1) == 3, "they are not on the team")
	check(ours.skills_of(0) == _player().skills and 0 in ours.lefties, "he plays like the man he replaced")
	check(theirs.player_names[0] == League.club(0).player_names[0] and not theirs.faces.has(0), "he is on the other team too")
	check(League.club(0).skills_of(0) != _player().skills, "the team file was changed")
	var numbers: Dictionary[int, bool] = {}
	for number: int in ours.player_numbers:
		numbers[number] = true
	check(numbers.size() == 20, "two men wear the same number")
	check(not made.same(League.Matchup.new(0, 0)), "the arena would not be dressed again for him")


func test_he_plays_online_for_the_friend_too() -> void:
	for mode: Link.Mode in [Link.Mode.VERSUS, Link.Mode.COOP]:
		var got: Array[JoinLink.Offer] = []
		var m := NetMatch.new(40.0, 0.0, 0.0, mode, 1, GameSettings.new().rules(), _player())
		check(m.problems.is_empty() and m.host.guests[0].star != null and m.host.guests[0].star.same(_player()), "the host never met him")
		m.friend.match_offered.connect(func(offer: JoinLink.Offer) -> void: got.append(offer))
		var teams := League.Matchup.new()
		teams.invite(0, _player("BEN", 7))
		teams.invite(1 if mode == Link.Mode.VERSUS else 0, m.host.guests[0].star)
		m.host.start_match(teams, 4, 1, 0, 0, m.rules, GameSettings.config_for(4, m.rules), m.sim.tuning)
		for i: int in 60:
			m.wait()
		check(got.size() == 1, "the offer did not arrive")
		if got.is_empty():
			continue
		# His own team is always 0 on his side.
		var mine: Array = got[0].guests[0]
		if mode == Link.Mode.VERSUS:
			check(mine.size() == 1 and mine[0].name == "HOLT" and got[0].guests[1][0].name == "BEN", "they are on the wrong teams")
		else:
			check(mine.size() == 2 and mine[0].name == "BEN" and mine[1].name == "HOLT" and got[0].guests[1].is_empty(), "they should play together")


## Nobody changes lines, so a 3-on-3 game only shows the first three. A created player takes
## the first place, and a friend's the second.
func test_the_best_three_start_and_the_star_is_third() -> void:
	for which: int in League.size():
		var kit: TeamData = League.club(which)
		var worth: Array[int] = []
		for man: int in kit.skaters():
			var sum: int = 0
			for skill: int in kit.skills_of(man):
				sum += skill
			worth.append(sum)
		check(worth[2] == worth.max(), "%s's best man would lose his place" % kit.nickname)
		check(mini(worth[0], worth[1]) >= (worth.slice(3).max() as int), "%s leaves a better man on the bench" % kit.nickname)


## He was once left behind on every team he had played for.
func test_a_created_player_leaves_no_trace() -> void:
	var him := CreatedPlayer.new()
	him.name = "TESTY"
	var game := League.Matchup.new(0, 1)
	game.guests[0] = [him]
	check("TESTY" in game.squad(0).player_names, "he is not on the team")
	check("TESTY" not in League.dressed(0, League.Wear.HOME).player_names and "TESTY" not in League.club(0).player_names
		and "TESTY" not in League.Matchup.new(0, 1).squad(0).player_names, "he is still there in the next game")


## 5 on 5 helps its goalies a little. 3 on 3 leaves them exactly as their level says.
func test_goalie_help_only_in_5_on_5() -> void:
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var levels: Array[AiLevel] = [pro, pro]
	var three: MatchSim = match_sim()
	check(three._keepers.is_empty() and three.ai.goalie_help == 0.0, "3 on 3 goalies were changed")
	var config: MatchConfig = load("res://tuning/match_5.tres") as MatchConfig
	var five := MatchSim.new(load(config.rink_file) as RinkSpec, tuning(), config, 1, levels, load(config.ai_file) as AiTuning)
	check(five._keepers.size() == 2 and five._keepers[0].goalie_speed > pro.goalie_speed
		and five._keepers[0].goalie_reaction < pro.goalie_reaction, "5 on 5 goalies got no help")
	five.set_skills([[], []] as Array[Array], [PackedInt32Array([75, 75, 75]), PackedInt32Array([75, 75, 75])] as Array[PackedInt32Array])
	check(five._keepers[1].goalie_speed > pro.goalie_speed, "the help was lost with the skills")


func test_a_play_style_is_a_fair_start() -> void:
	var page := CreatorPage.new()
	for style: int in ProCreator.STYLES.size():
		var him := CreatedPlayer.new()
		him.skills = page.style_skills(style)
		check(him.is_good() and him.points_left() == CreatedPlayer.new().points_left(), "%s: %d points left" % [ProCreator.STYLES[style], him.points_left()])
	page.free()
