extends TestCase
## More than two people in one online game: the lobby, their sides, and who plays whom.


## A host and some friends, all in the lobby.
class Lobby:
	extends RefCounted
	var host: HostLink
	var friends: Array[JoinLink] = []
	var refused := PackedStringArray()
	var hall: LoopTransport = LoopTransport.hall()
	var now: float = 0.0

	func _init(count: int, mode: Link.Mode, players: int = 0) -> void:
		var t: NetTuning = load("res://tuning/net.tres") as NetTuning
		host = HostLink.new(hall, t)
		host.name_here = "BEN"
		var setup := LobbySetup.new()
		setup.mode = mode
		setup.rules = GameSettings.new().rules()
		setup.rules[0] = players
		host.propose(setup)
		for i: int in count:
			add("PAL%d" % (i + 1))

	func add(name: String) -> JoinLink:
		var made := JoinLink.new(hall.let_in(), host.tuning)
		made.name_here = name
		made.failed.connect(func(why: String) -> void: refused.append(why))
		friends.append(made)
		talk()
		return made

	func talk() -> void:
		for i: int in 6:
			now += 20.0
			host.poll(now)
			for f: JoinLink in friends:
				f.poll(now)

	func all_ready() -> void:
		for f: JoinLink in friends:
			f.set_stage(Link.Stage.READY)
		talk()

	func start() -> void:
		var config: MatchConfig = GameSettings.config_for(4, host.setup.rules)
		host.start_match(League.Matchup.new(), 4, 1, 0, 0, host.setup.rules, config, load("res://tuning/sim.tres") as SimTuning)
		talk()

	func names(link: Link, team: int) -> String:
		var found := PackedStringArray()
		for who: Person in link.people:
			if who.team == team:
				found.append(who.name)
		return " ".join(found)


func test_everybody_sees_everybody() -> void:
	var l := Lobby.new(3, Link.Mode.VERSUS)
	for link: Link in [l.host, l.friends[0], l.friends[1], l.friends[2]] as Array[Link]:
		check(l.names(link, 0) + " | " + l.names(link, 1) == "BEN PAL3 | PAL1 PAL2", "somebody sees %s | %s" % [l.names(link, 0), l.names(link, 1)])
	check(not l.host.can_start(), "it could start before anybody was ready")
	l.friends[0].set_stage(Link.Stage.READY)
	l.friends[1].set_stage(Link.Stage.READY)
	l.talk()
	check(not l.host.can_start() and l.friends[2].people[1].status() == "READY", "one is not ready yet, and the others should see who is")
	l.friends[2].set_stage(Link.Stage.READY)
	l.talk()
	check(l.host.can_start(), "all are ready")


func test_a_fifth_is_told_that_it_is_full() -> void:
	var l := Lobby.new(3, Link.Mode.VERSUS)
	l.add("LATE")
	check(l.host.people.size() == 4 and l.refused.size() == 1 and l.refused[0].contains("full"), "he heard %s" % l.refused)


func test_one_name_twice() -> void:
	var l := Lobby.new(1, Link.Mode.VERSUS)
	l.add("BEN")
	check(l.host.people[2].name == "BEN 2" and l.friends[0].people[2].name == "BEN 2", "he is called " + l.host.people[2].name)


func test_sides_are_free_and_have_room_for_the_skaters_only() -> void:
	var l := Lobby.new(3, Link.Mode.COOP)
	check(l.names(l.host, 0) == "BEN PAL1 PAL2" and l.names(l.host, 1) == "PAL3", "3 on 3 has no room for four on one side: " + l.names(l.host, 0))
	check(l.host.setup.mode == Link.Mode.VERSUS, "somebody plays against the host, so it is versus")
	l.friends[2].ask_side(0)
	l.talk()
	check(l.host.people[3].team == 1 and l.friends[2].myself.team == 1, "a fourth man on a side of three")
	l.friends[0].ask_side(1)
	l.talk()
	check(l.names(l.friends[1], 1) == "PAL1 PAL3", "he did not get to the other side")
	# When the host changes sides, it is the others who end up across from him.
	l.host.choose_side(l.host.myself, 1)
	l.talk()
	check(l.names(l.friends[1], 0) == "BEN PAL1 PAL3" and l.names(l.host, 1) == "PAL2", "the host is with " + l.names(l.host, 0))
	var five := Lobby.new(3, Link.Mode.COOP, 1)
	check(five.names(five.host, 0) == "BEN PAL1 PAL2 PAL3" and five.host.setup.mode == Link.Mode.COOP, "5 on 5 has room for all")
	five.all_ready()
	check(five.host.can_start(), "all ready")
	var small: LobbySetup = five.host.setup.copy()
	small.rules[0] = 0
	five.host.propose(small)
	five.all_ready()
	check(not five.host.fits() and not five.host.can_start(), "four on a side of three may not start")


func test_changing_sides_means_ready_again() -> void:
	var l := Lobby.new(2, Link.Mode.VERSUS)
	l.all_ready()
	check(l.host.can_start(), "not ready")
	l.friends[0].ask_side(0)
	l.talk()
	check(not l.host.can_start(), "still ready on another side")


func test_everybody_starts_in_the_middle_and_picks_a_side() -> void:
	var l := Lobby.new(2, Link.Mode.VERSUS)
	var next: LobbySetup = l.host.setup.copy()
	next.step = LobbySetup.Step.LOBBY
	next.team = 3
	next.foe = 6
	l.host.propose(next)
	l.talk()
	l.all_ready()
	check(l.host.all_ready(), "ready did not count in the lobby")
	next = l.host.setup.copy()
	next.step = LobbySetup.Step.SIDES
	l.host.propose(next)
	l.talk()
	for link: Link in [l.host, l.friends[0], l.friends[1]] as Array[Link]:
		for who: Person in link.people:
			check(link.half_of(who) == Link.MIDDLE, "%s does not start in the middle" % who.name)
	l.all_ready()
	check(not l.host.can_start(), "it could start with everybody in the middle")
	# One to the left, then the host to the right: the teams stay where they are on the screen.
	l.friends[0].ask_side(0)
	l.talk()
	l.host.choose_side(l.host.myself, 1)
	l.friends[1].ask_side(1)
	l.talk()
	var seen: Link = l.friends[0]
	check(seen.half_of(seen.people[0]) == 1 and seen.half_of(seen.people[1]) == 0 and seen.half_of(seen.people[2]) == 1, "they are not where they went")
	check(seen.myself.team == 1 and seen.people[2].team == 0, "who is on the right plays with the host")
	check(seen.setup.away and seen.setup.team == 6 and seen.setup.foe == 3, "the teams went along with the host")
	l.all_ready()
	check(l.host.can_start(), "all have a side and are ready")
	# Back to the middle is not playing.
	l.friends[1].ask_side(Link.MIDDLE)
	l.talk()
	check(not l.host.can_start() and l.friends[0].half_of(l.friends[0].people[2]) == Link.MIDDLE, "he did not get back to the middle")


func test_looks_and_new_names_reach_everybody() -> void:
	var l := Lobby.new(2, Link.Mode.VERSUS)
	l.friends[0].show_looks(4)
	l.friends[0].show_looks(4, 7)
	l.friends[0].show_hand(Person.Hand.PLAYSTATION)
	l.host.show_looks(2, 3)
	l.friends[0].rename("ZED")
	l.talk()
	var seen: Array[Person] = l.friends[1].people
	check(seen[1].hand == Person.Hand.PLAYSTATION, "what he plays with did not arrive")
	check(seen[1].club == 4 and seen[1].celly == 7 and seen[1].cellies == 1 and seen[1].name == "ZED", "his looks did not arrive")
	check(seen[0].club == 2 and seen[0].celly == 3, "nor did the host's")


## Everybody in the match reads it, once, and nobody can flood the others.
func test_a_chirp_reaches_everybody_else() -> void:
	var m := NetMatch.new(40.0, 0.0, 0.0, Link.Mode.VERSUS, 1, GameSettings.new().rules(), null, [1, 0] as Array[int])
	var read: Array[PackedStringArray] = [PackedStringArray(), PackedStringArray(), PackedStringArray()]
	m.host.chirped.connect(func(who: Person, words: String) -> void: read[0].append("%d %s" % [who.place, words]))
	for i: int in 2:
		m.pals[i].link.chirped.connect(func(who: Person, words: String) -> void: read[i + 1].append("%d %s" % [who.place, words]))
	for i: int in 30:
		m.tick()
	for i: int in 5:
		m.pals[0].link.chirp("Too\nslow!  ")
	m.host.chirp("x".repeat(90))
	for i: int in 60:
		m.tick()
	check(read[0] == PackedStringArray(["1 Tooslow!"]), "the host read %s" % read[0])
	check(read[1] == PackedStringArray(["0 " + "x".repeat(Chirps.LETTERS)]), "he who said it read %s" % read[1])
	check(read[2].size() == 2 and "1 Tooslow!" in read[2], "the other friend read %s" % read[2])


func test_who_comes_late_waits_in_the_lobby() -> void:
	var l := Lobby.new(1, Link.Mode.VERSUS)
	l.all_ready()
	l.start()
	var late: JoinLink = l.add("LATE")
	check(late.connected and not late.myself.in_match and l.host.crew.size() == 2, "he is in the middle of the game")
	check(late.people[0].status() == "LOADING", "he should see that a game is on, not " + late.people[0].status())
	l.host.set_ready()
	l.friends[0].set_ready()
	l.talk()
	check(l.host.playing() and l.friends[0].playing(), "the game waits for somebody who is not in it")
	l.friends[0].leave()
	l.friends.remove_at(0)
	l.talk()
	check(not l.host.connected and l.host.people.size() == 2, "nobody is left in the game")
	l.host.set_stage(Link.Stage.LOBBY)
	late.set_stage(Link.Stage.READY)
	l.talk()
	check(l.host.connected and l.host.can_start(), "he should be in the next one")


func test_pauses_replays_and_skips_count_for_all() -> void:
	var l := Lobby.new(3, Link.Mode.VERSUS)
	l.all_ready()
	l.start()
	var links: Array[Link] = [l.host, l.friends[0], l.friends[1], l.friends[2]]
	for link: Link in links:
		check(not link.playing(), "playing before all are there")
		link.set_ready()
		l.talk()
	for link: Link in links:
		check(link.playing() and not link.paused(), "not playing")
	l.friends[1].set_paused(true)
	l.friends[2].set_paused(true)
	l.talk()
	l.friends[1].set_paused(false)
	l.talk()
	for link: Link in links:
		check(link.paused(), "one of the two is still paused")
	check(l.host.names_of(&"paused", true) == "PAL3", "it waits for " + l.host.names_of(&"paused", true))
	l.friends[2].set_paused(false)
	l.host.call_replay()
	l.talk()
	for i: int in 4:
		check(links.all(func(link: Link) -> bool: return link.in_replay() and not link.skipped()), "skipped after %d" % i)
		links[i].set_skip()
		l.talk()
	check(links.all(func(link: Link) -> bool: return link.skipped()), "all four skipped")
	for link: Link in links:
		link.set_seen()
	l.talk()
	check(links.all(func(link: Link) -> bool: return not link.in_replay()), "still in the replay")


## Nobody waits long for one whose line is stuck, once the host has seen the replay.
func test_a_stuck_line_does_not_hold_up_the_replay() -> void:
	var l := Lobby.new(2, Link.Mode.VERSUS)
	l.all_ready()
	l.start()
	for link: Link in [l.host, l.friends[0], l.friends[1]] as Array[Link]:
		link.set_ready()
	l.talk()
	l.host.call_replay()
	l.talk()
	l.host.set_seen()
	l.friends[0].set_seen()
	l.talk()
	check(l.host.in_replay(), "he gets a moment")
	l.now += HostLink.PATIENCE_MSEC
	l.talk()
	check(not l.host.in_replay() and not l.friends[0].in_replay(), "everybody still waits")


func test_the_host_leaves() -> void:
	var l := Lobby.new(3, Link.Mode.VERSUS)
	var heard: Array[int] = [0]
	for f: JoinLink in l.friends:
		f.host_lost.connect(func(why: String) -> void: heard[0] += int(why != ""))
	l.all_ready()
	l.start()
	l.host.leave()
	l.talk()
	check(heard[0] == 3, "only %d heard it" % heard[0])


## Many whole minutes of everything that moves people about, with four people on one side of three
## and of five skaters: injuries, penalties, lines over the boards, fights.
func test_no_two_people_get_one_skater_3_on_3() -> void:
	_mix_up(false)


func test_no_two_people_get_one_skater_5_on_5() -> void:
	_mix_up(true)


func _mix_up(five: bool) -> void:
	var watched: int = 0
	var rules: Array[int] = GameSettings.new().rules()
	rules[0] = 1 if five else 0
	var config: MatchConfig = GameSettings.config_for(4, rules)
	var sim := MatchSim.new(load(config.rink_file) as RinkSpec, load("res://tuning/sim.tres") as SimTuning, config, 9, NetMatch._levels(), load(config.ai_file) as AiTuning)
	var seats: Array[HumanSeat] = []
	for i: int in 4 if five else 3:
		seats.append(HumanSeat.new(0, 0))
	HumanSeat.share(seats, sim)
	var nobody: Array[SkaterInput] = []
	nobody.resize(sim.skaters.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for tick: int in 60 * 60 * 4:
		if sim.phase == MatchSim.Phase.OVER:
			break
		# Now and then two sit at once, so there are more people than men.
		if tick % 2400 == 1200 and sim.phase == MatchSim.Phase.PLAY:
			for id: int in 2:
				sim.ref.penalties.append(Penalty.new(id, 0, "hooking", 12.0, false))
				sim.skaters[id].place = SkaterState.Place.BOX
			sim.count_players()
		if rng.randf() < 0.02:
			seats[rng.randi() % seats.size()].switch_player(sim)
		sim.tick(nobody)
		for seat: HumanSeat in seats:
			seat.follow_play(sim)
		var taken: Dictionary[int, bool] = {}
		var free: bool = false
		for seat: HumanSeat in seats:
			check(not taken.has(seat.skater) and sim.skaters[seat.skater].team == 0, "tick %d: skater %d twice, or of the wrong team" % [tick, seat.skater])
			taken[seat.skater] = true
		for s: SkaterState in sim.active:
			free = free or s.team == 0 and s.place == SkaterState.Place.ICE and not taken.has(s.id)
		for seat: HumanSeat in seats:
			if seat.is_watching(sim):
				watched += 1
				check(not free, "tick %d: %d watches while a man is free: %s, on the ice %s" % [tick, seat.turn, seats.map(func(x: HumanSeat) -> int: return x.skater), sim.active.map(func(x: SkaterState) -> Array: return [x.id, x.place])])
		if not failures.is_empty():
			return
	HumanSeat.part(seats)
	print("      ticks somebody watched: %d" % watched)
	check(watched > 0, "nobody ever had to watch, so that was not tested")



## Line breaks, line back: the same place, the same side, and nobody waits for him.
func test_back_in_after_the_line_broke() -> void:
	for noticed: bool in [true, false]:
		var l := Lobby.new(2, Link.Mode.VERSUS)
		l.all_ready()
		l.start()
		for link: Link in [l.host, l.friends[0], l.friends[1]] as Array[Link]:
			link.set_ready()
		l.talk()
		var back: Array[String] = []
		l.host.friend_back.connect(func(who: Person) -> void: back.append(who.name))
		l.friends[1].friend_back.connect(func(who: Person) -> void: back.append(who.name))
		var old: JoinLink = l.friends[0]
		var his: Person = l.host.crew[1]
		check(his.name == "PAL1" and old.myself.ticket != 0 and old.myself.ticket == his.ticket, "no ticket")
		if noticed:
			(old.net as LoopTransport).close()
		l.friends.remove_at(0)
		l.talk()
		check(l.host.people.size() == (2 if noticed else 3), "people %d" % l.host.people.size())
		var again := JoinLink.new(l.hall.let_in(), l.host.tuning)
		again.name_here = "PAL1"
		again.myself.ticket = old.myself.ticket
		var offers: Array[JoinLink.Offer] = []
		again.match_offered.connect(func(offer: JoinLink.Offer) -> void: offers.append(offer))
		l.friends.append(again)
		l.talk()
		check(offers.size() == 1 and offers[0].again, "he got %d games" % offers.size())
		check(l.host.crew[1] == his and his in l.host.people and his.in_match, "not in his own place")
		check(again.myself.place == his.place and again.myself.team == his.team and again.crew.find(again.myself) == 1, "he thinks he is somebody else")
		check(l.host.playing() and l.friends[0].playing(), "they wait for him")
		# Where nobody saw him go, the other friend has nothing to hear.
		check(back.size() == (2 if noticed else 1), "who heard it: %s" % [back])
		check(l.friends[0].crew[1] in l.friends[0].people, "the other friend has him twice")
		again.set_ready()
		l.talk()
		check(again.playing() and l.host.take_orders().size() == 3, "he does not play")
		check(l.host.names_of(&"in_match", false) == "Your friends", "somebody is out")


func test_no_way_back_with_a_wrong_ticket_or_after_the_end() -> void:
	for wrong: bool in [true, false]:
		var l := Lobby.new(2, Link.Mode.VERSUS)
		l.all_ready()
		l.start()
		var old: JoinLink = l.friends[0]
		l.friends.remove_at(0)
		(old.net as LoopTransport).close()
		l.talk()
		if not wrong:
			l.host.set_stage(Link.Stage.RESULTS)
		var again := JoinLink.new(l.hall.let_in(), l.host.tuning)
		again.name_here = "PAL1"
		again.myself.ticket = old.myself.ticket ^ int(wrong)
		l.friends.append(again)
		l.talk()
		check(again.connected and not again.myself.in_match, "he should be in the lobby")
		check(again.myself.ticket != old.myself.ticket, "a new place, a new ticket")
		check(not wrong or l.host.people[-1].place == 3, "he took the place of the one who may come back: %d" % l.host.people[-1].place)


## The host was alone, so his pause, his replay or his break between periods was his own business.
## Whoever comes back has to wait for them all the same.
func test_back_in_while_the_host_stands_still() -> void:
	for what: String in ["pause", "rest", "replay"]:
		var l := Lobby.new(1, Link.Mode.VERSUS)
		l.all_ready()
		l.start()
		l.host.set_ready()
		var ticket: int = l.friends[0].myself.ticket
		(l.friends[0].net as LoopTransport).close()
		l.friends.clear()
		l.talk()
		check(not l.host.connected, "he is still there")
		var again := JoinLink.new(l.hall.let_in(), l.host.tuning)
		again.myself.ticket = ticket
		l.host.friend_back.connect(func(_who: Person) -> void:
			l.host.wait_with(what == "rest", what == "replay")
			l.host.set_paused(what == "pause"))
		l.friends.append(again)
		l.talk()
		again.set_ready()
		l.talk()
		for link: Link in [l.host, again] as Array[Link]:
			check(link.paused() == (what == "pause") and link.resting() == (what == "rest") and link.in_replay() == (what == "replay"), "%s: not the same for both" % what)
		l.host.set_paused(false)
		l.host.set_rested()
		l.host.set_seen()
		l.talk()
		for link: Link in [l.host, again] as Array[Link]:
			check(link.playing() and not link.paused() and not link.resting() and not link.in_replay(), "%s: it does not go on" % what)
