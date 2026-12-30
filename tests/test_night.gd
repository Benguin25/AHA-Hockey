extends TestCase
## Tournaments and seasons with friends: who plays whom, who plays on his own, and what everybody sees.

const Lobby := preload("res://tests/test_people.gd").Lobby
const USA: int = 33


func begin(l: Lobby, own: bool, field: Night.Field = Night.Field.COUNTRIES) -> Night:
	var made := Night.new()
	made.own = own
	made.field = field
	made.needed = 1
	made.picks = GameSettings.new().picks
	l.host.open_night(made)
	l.talk()
	return made


func test_everybody_picks_his_own_team() -> void:
	var l := Lobby.new(3, Link.Mode.COOP)
	var night: Night = begin(l, true)
	var clubs: Dictionary[int, bool] = {}
	for man: Night.Man in night.men:
		clubs[man.club] = true
	check(night.men.size() == 4 and clubs.size() == 4 and not clubs.has(-1), "two have the same team")
	var before: int = night.men[0].club
	l.friends[0].choose_club(before)
	l.talk()
	check(night.men[1].club != before, "he took the host's team")
	var free: int = night.next_free(1, 1)
	l.friends[0].choose_club(free)
	l.talk()
	check(night.men[1].club == free and l.friends[2].night.men[1].club == free, "not everybody sees his pick")
	l.friends[1].choose_club(3)
	l.talk()
	check(night.men[2].club >= 32, "a club in a tournament for countries")


## Everybody plays his own games, whoever is first waits, and then the next round comes.
func test_a_whole_tournament_with_own_teams() -> void:
	for seed_value: int in range(1, 13):
		var l := Lobby.new(3, Link.Mode.COOP)
		var night: Night = begin(l, true, Night.Field.MIXED)
		night.many = [4, 8, 16][seed_value % 3]
		night.needed = 1 + seed_value % 2
		night.draw(seed_value)
		l.host.send_night()
		l.talk()
		check(night.season.teams.size() == night.many, "%d teams" % night.season.teams.size())
		var links: Array[Link] = [l.host, l.friends[0], l.friends[1], l.friends[2]]
		var guard: int = 0
		var met: int = 0
		while not night.season.is_over() and guard < 60:
			guard += 1
			var day: int = night.season.next_day()
			if night.to_play().is_empty():
				night.season.sim_day()
				l.host.send_night()
				l.talk()
				continue
			var left: int = night.to_play().size()
			for link: Link in links:
				var place: int = link.myself.place
				var game: int = link.night.game_of(link.night.club_of(place))
				if game < 0 or night.results.has(game) or night.season.next_day() != day:
					continue
				if link.night.is_online(game):
					if game in night.to_play():
						met += 1
						l.host.tell_score(game, Vector2i(2, 5), false)
						left -= 1
				else:
					link.go_away(true)
					l.talk()
					check(night.man_at(place).away and l.friends[1].night.man_at(place).away, "nobody sees that he plays")
					link.tell_score(game, Vector2i(4, 1), true)
					left -= 1
				l.talk()
				check(not night.man_at(place).away, "he is back")
				for friend: JoinLink in l.friends:
					check(friend.night.results == night.results, "a friend sees other scores: %s" % friend.night.results)
				check((night.season.next_day() == day) == (left > 0), "the day ended with %d games to go" % left)
			for friend: JoinLink in l.friends:
				check(friend.night.season.games.size() == night.season.games.size() and friend.night.season.next_day() == night.season.next_day(), "a friend sees another day")
		check(night.season.is_over(), "it never ended")
		if night.many == 4:
			check(met == 3 * night.needed or night.needed == 2 and met >= 6, "four friends in a bracket of four met %d times" % met)


func test_on_one_team() -> void:
	var l := Lobby.new(2, Link.Mode.COOP)
	var night: Night = begin(l, false)
	night.season = Season.begin(5, 10, 3)
	night.is_cup = false
	for man: Night.Man in night.men:
		man.club = 5
	l.host.send_night()
	l.talk()
	var game: int = l.friends[1].night.game_of(l.friends[1].night.club_of(2))
	check(l.friends[1].night.season.club == 5 and game >= 0 and night.is_online(game) and night.players_of(game).size() == 3, "they are not in one game")
	check(night.to_play().size() == 1 and night.to_play()[0] == game, "only our own game is ours")
	l.friends[0].tell_score(game, Vector2i(9, 0), false)
	l.talk()
	check(night.season.next_day() == 0, "only the host says how it went")
	l.host.tell_score(game, Vector2i(3, 2), true)
	l.talk()
	check(night.season.next_day() > 0 and l.friends[0].night.season.games[game].late, "the day is over")
	check(l.friends[0].night.season.table().size() == 32, "the whole table")


## Ready for the teams is not ready for the game, and both ends know it.
func test_ready_is_for_one_day() -> void:
	var l := Lobby.new(1, Link.Mode.COOP)
	var night: Night = begin(l, true)
	l.friends[0].set_stage(Link.Stage.READY)
	l.talk()
	check(l.host.all_ready(), "he is ready")
	night.draw(3)
	l.host.open_night(night)
	l.talk()
	check(not l.host.all_ready() and l.friends[0].myself.stage == Link.Stage.LOBBY, "the two ends disagree")
	l.friends[0].set_stage(Link.Stage.READY)
	l.talk()
	check(l.host.all_ready(), "he is ready again")
	var mine: int = night.game_of(night.club_of(0))
	if not night.is_online(mine) and night.to_play().size() > 1:
		l.host.tell_score(mine, Vector2i(1, 0), false)
		l.talk()
		check(l.host.all_ready(), "somebody else's game is over, and he has to press Ready again")


func test_leaving_and_coming_back() -> void:
	const AT: String = "user://test_night.cfg"
	var l := Lobby.new(2, Link.Mode.COOP)
	var night: Night = begin(l, true)
	night.draw(4)
	var his: int = night.men[1].club
	l.host.send_night()
	l.talk()
	# The other two are done, and the one everybody waits for goes.
	for place: int in [0, 2]:
		var game: int = night.game_of(night.club_of(place))
		if game not in night.to_play() or 1 in night.players_of(game).map(func(man: Night.Man) -> int: return man.place):
			continue
		night.record(game, Vector2i(3, 1), false)
	l.friends[0].leave()
	l.talk()
	for game: int in night.to_play():
		night.record(game, Vector2i(3, 1), false)
	check(night.season.next_day() > 0 and night.man_at(1) == null, "everybody waits for somebody who left")
	l.friends.remove_at(0)
	l.add("PAL1")
	l.talk()
	check(night.men.size() == 3 and night.man_at(1).club == his, "he did not get his team back")
	l.add("NEW")
	l.talk()
	check(night.man_at(3) != null and night.man_at(3).club == Night.NOBODY and l.friends[2].night != null, "somebody new can only watch")
	night.keep(AT)
	var again: Night = Night.read_file(AT)
	check(again != null and again.own and again.men[1].name == "PAL1" and again.men[1].club == his and again.here().size() == 1, "it was not kept")
	again.meet(2, "PAL1", 0)
	check(again.man_at(2).club == his, "another evening, another chair, the same team")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(AT))


func test_only_some_of_them_play() -> void:
	var l := Lobby.new(2, Link.Mode.VERSUS)
	var config: MatchConfig = GameSettings.config_for(4, l.host.setup.rules)
	# The others are still looking at the numbers of the last game.
	l.host.people[1].in_match = true
	l.host.start_match(League.Matchup.new(), 4, 1, 0, 0, l.host.setup.rules, config, load("res://tuning/sim.tres") as SimTuning, [l.host.people[0], l.host.people[2]] as Array[Person])
	l.talk()
	check(l.friends[1].myself.in_match and l.friends[1].crew.size() == 2, "he plays")
	check(not l.friends[0].myself.in_match and l.friends[0].playback == null, "he is left alone")
	l.friends[1].set_ready()
	l.host.set_ready()
	l.talk()
	check(l.host.playing() and l.friends[1].playing(), "they wait for somebody who does not play")


func test_nonsense_is_not_a_night() -> void:
	var good := Night.new()
	good.picks = GameSettings.new().picks
	good.meet(0, "BEN", USA)
	good.own = true
	good.draw(3)
	var p := Packet.new()
	good.write(p)
	check(Night.read(Packet.from(p.bytes)) != null, "a good one is taken")
	print("      a tournament is %d bytes" % p.bytes.size())
	for i: int in range(0, p.bytes.size(), 3):
		Night.read(Packet.from(p.bytes.slice(0, i)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in 300:
		var broken: PackedByteArray = p.bytes.duplicate()
		broken[rng.randi_range(0, 40)] = rng.randi_range(0, 255)
		var heard: Night = Night.read(Packet.from(broken))
		if heard != null:
			heard.to_play()
