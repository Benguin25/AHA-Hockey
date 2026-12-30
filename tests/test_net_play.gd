extends TestCase
## Whole online matches over a pretend bad connection. Slow, so tools/test.ps1
## runs each of these on its own.

const FIVE_MINUTES: int = 60 * 60 * 5
const HALF_OF_FIVE: int = 60 * 150
const THREE_MINUTES: int = 60 * 60 * 3
## As GameSettings.rules(), with every penalty called.
static var EVERY_RULE_3: Array[int] = _every_rule(0)
static var EVERY_RULE_5: Array[int] = _every_rule(1)


## Players, penalties, offside, icing, seconds in the box, over the glass, late hits, powerups and chaos, and then the sliders: rough, or as rough as it gets.
static func _every_rule(players: int, rough: int = 75, chaos: int = 0) -> Array[int]:
	var rules: Array[int] = [players, 100, 1, 1, 36, 1, 2, 1, chaos]
	for i: int in GameSettings.sliders().all.size():
		rules.append(rough if i < 6 else 50)
	return rules


func _play(m: NetMatch, ticks: int) -> void:
	if not m.problems.is_empty():
		check(false, m.problems[0])
		return
	for i: int in ticks:
		if m.sim.phase == MatchSim.Phase.OVER:
			break
		m.tick()
	# Let the last messages land, without new presses.
	for p: NetMatch.Pal in m.pals:
		p.tuning.fake_loss = 0.0
	for i: int in 60:
		m.wait()
		m._tick_host()
		for p: NetMatch.Pal in m.pals:
			if p.gone:
				continue
			p.link.step(SkaterInput.new(), false)
			for e: SimEvent in p.view.events:
				p.events.append(NetMatch._name(e, p.link.side))


func _check_all(m: NetMatch, name: String) -> void:
	print("      %s: score %s" % [name, m.sim.score])
	check(m.shared == 0, "two humans had the same skater, or one of the other team, %d times" % m.shared)
	check(NetMatch.share_of(m.sizes, 1.0) <= EventMail.ROOM, "a message of %.0f bytes does not fit in one packet" % NetMatch.share_of(m.sizes, 1.0))
	for i: int in m.pals.size():
		if not m.pals[i].gone:
			_check_one(m, m.pals[i], i + 1)


func _check_one(m: NetMatch, p: NetMatch.Pal, number: int) -> void:
	print("      friend %d: %d lost, key to host %.0f ms, own skater: correction half %.3f, 95%% %.3f, worst %.2f m, jump 99%% %.3f, puck jump 99%% %.3f" % [
		number, p.bad.lost, NetMatch.share_of(p.key_delay, 0.5), NetMatch.share_of(p.link.corrections, 0.5), NetMatch.share_of(p.link.corrections, 0.95),
		NetMatch.share_of(p.link.corrections, 1.0), NetMatch.share_of(p.jumps, 0.99), NetMatch.share_of(p.puck_jumps, 0.99)])
	check(p.compared > 1000, "friend %d got hardly any snapshots" % number)
	check(p.worst_desync < 0.01, "friend %d and the host disagree by %.3f m about the same tick" % [number, p.worst_desync])
	for i: int in InputFrame.PRESSES:
		check(p.pressed[i] == p.arrived[i], "friend %d, button %d: pressed %d times, arrived %d" % [number, i, p.pressed[i], p.arrived[i]])
	var shown: int = p.events.size()
	check(shown > m.host_events.size() - 40, "friend %d: only %d of %d events shown" % [number, shown, m.host_events.size()])
	check(m.host_events.slice(0, shown) == p.events, "friend %d: events differ or came in another order" % number)
	check(p.stats.bad_numbers == 0, "bad numbers on friend %d's side" % number)


## Ten minutes in two halves, so they can run side by side.
func test_five_minutes_at_120_ms_with_loss() -> void:
	var m := NetMatch.new(120.0, 15.0, 2.0)
	_play(m, FIVE_MINUTES)
	_check_all(m, "120 ms, 2% lost")


func test_five_more_minutes_at_120_ms_with_loss() -> void:
	var m := NetMatch.new(120.0, 15.0, 2.0, Link.Mode.VERSUS, 11)
	_play(m, FIVE_MINUTES)
	_check_all(m, "120 ms, 2% lost, again")


func test_three_minutes_at_60_ms() -> void:
	var m := NetMatch.new(60.0, 10.0, 1.0, Link.Mode.VERSUS, 2)
	_play(m, THREE_MINUTES)
	_check_all(m, "60 ms, 1% lost")


func test_three_minutes_at_200_ms() -> void:
	var m := NetMatch.new(200.0, 30.0, 5.0, Link.Mode.VERSUS, 3)
	_play(m, THREE_MINUTES)
	_check_all(m, "200 ms, 5% lost")


func test_three_minutes_of_five_on_five_with_every_rule() -> void:
	var m := NetMatch.new(120.0, 15.0, 2.0, Link.Mode.VERSUS, 6, EVERY_RULE_5)
	_play(m, THREE_MINUTES)
	_check_all(m, "5 on 5, 120 ms, 2% lost")
	var seen: Dictionary[String, int] = {}
	for e: String in m.pals[0].events:
		seen[e.get_slice(" ", 1)] = seen.get(e.get_slice(" ", 1), 0) + 1
	print("      penalties %d, whistles %d" % [seen.get("penalty", 0), seen.get("whistle", 0)])


func test_three_minutes_of_co_op() -> void:
	var m := NetMatch.new(120.0, 15.0, 2.0, Link.Mode.COOP, 4)
	_play(m, THREE_MINUTES)
	_check_all(m, "co-op, 120 ms, 2% lost")


## Glass, ragdolls and replays are drawn from these events, so on the friend's side
## a man who was hit has to be down when he hears of it, and glass has to break where there is some.
func test_big_hits_look_right_on_both_screens() -> void:
	for versus: bool in [true, false]:
		var m := NetMatch.new(120.0, 15.0, 3.0, Link.Mode.VERSUS if versus else Link.Mode.COOP, 8, _every_rule(0, 100))
		var pal: NetMatch.Pal = m.pals[0]
		var side: Side = pal.link.side
		check(pal.view.rink.at_bench(side.flat(Vector2(-m.sim.rink.half_width() + 0.2, 3.0))), "the friend's benches are across the ice")
		var seen: Array[int] = [0, 0, 0]
		pal.link.truth_moved.connect(func() -> void: _watch_hits(pal.link.truth, -1, seen))
		m.shown.connect(func(p: NetMatch.Pal) -> void: _watch_hits(p.view, p.link.seat_now().skater, seen))
		if not m.problems.is_empty():
			check(false, m.problems[0])
			return
		m.sim.tuning = m.sim.tuning.duplicate() as SimTuning
		m.sim.tuning.over_chance = 1.0
		m.sim.tuning.over_glass_chance = 1.0
		m.sim.tuning.glass_break_chance = 1.0
		m.sim.tuning.injury_chance = 0.0
		for i: int in 4000:
			if i % 97 == 0 and m.sim.phase == MatchSim.Phase.PLAY:
				_throw_at_the_boards(m.sim, i / 97)
			m.tick()
		print("      %d men flattened, %d panes and %d men over the boards" % seen)
		check(mini(seen[0], mini(seen[1], seen[2])) > 0, "not enough happened to tell")


## Whoever is carried off goes the same way, with the same mishaps, on both screens.
func test_a_man_is_carried_off_on_both_screens() -> void:
	var m := NetMatch.new(120.0, 15.0, 3.0, Link.Mode.VERSUS, 8, _every_rule(0, 100))
	var pal: NetMatch.Pal = m.pals[0]
	m.sim.tuning = m.sim.tuning.duplicate() as SimTuning
	m.sim.tuning.injury_chance = 1.0
	m.sim.tuning.over_chance = 0.0
	var here: Array[String] = []
	var there: Array[String] = []
	pal.link.truth_moved.connect(func() -> void: _note_carries(pal.link.truth, there, null))
	for i: int in 4000:
		if i % 97 == 0 and m.sim.phase == MatchSim.Phase.PLAY:
			_throw_at_the_boards(m.sim, i / 97)
		m.tick()
		_note_carries(m.sim, here, pal.link.side)
	print("      carried off: ", here)
	check(not here.is_empty(), "nobody was hurt")
	# The last one may still be on its way.
	check(there.size() >= here.size() - 1 and there == here.slice(0, there.size()), "the friend saw %s" % [there])


## Something goofy in nearly every stop: both screens show the same, and the clocks still agree.
func test_goofy_stuff_is_the_same_on_both_screens() -> void:
	var m := NetMatch.new(120.0, 15.0, 3.0, Link.Mode.VERSUS, 8, _every_rule(0, 50, 100))
	var pal: NetMatch.Pal = m.pals[0]
	m.sim.tuning = m.sim.tuning.duplicate() as SimTuning
	m.sim.tuning.goofy_chance = 1.0
	m.sim.tuning.goofy_rest = 0
	var here: Array[String] = []
	var there: Array[String] = []
	pal.link.truth_moved.connect(func() -> void: _note_goofy(pal.link.truth, there, null))
	for i: int in 7000:
		if i % 900 == 0 and m.sim.phase == MatchSim.Phase.PLAY:
			m.sim._stop_play(1.0, Vector2.ZERO)
		m.tick()
		_note_goofy(m.sim, here, pal.link.side)
	print("      goofy: ", here)
	check(here.size() >= 3, "nothing goofy happened")
	check(there.size() >= here.size() - 1 and there == here.slice(0, there.size()), "the friend saw %s" % [there])
	check(m.problems.is_empty(), str(m.problems))


func _note_goofy(s: MatchSim, list: Array[String], side: Side) -> void:
	for e: SimEvent in s.events:
		if e.type == SimEvent.GOOFY:
			list.append("%d %s" % [e.skater if side == null else side.skater(e.skater), e.detail])


## By the friend's numbers.
func _note_carries(s: MatchSim, list: Array[String], side: Side) -> void:
	for e: SimEvent in s.events:
		if e.type == SimEvent.CARRY:
			list.append("%d %s %d" % [e.skater if side == null else side.skater(e.skater), e.detail, roundi(e.power)])


## Somebody runs into a man standing at the boards, on one side and then on the other.
func _throw_at_the_boards(s: MatchSim, turn: int) -> void:
	var out := Vector2(1.0 if turn % 2 == 0 else -1.0, 0.0)
	var victim: SkaterState = s.skaters[2]
	var hitter: SkaterState = s.skaters[5]
	if victim.place != SkaterState.Place.ICE or hitter.place != SkaterState.Place.ICE or victim.down or hitter.down:
		return
	victim.pos = out * (s.rink.half_width() - 1.5) + Vector2(0.0, 3.0)
	victim.vel = Vector2.ZERO
	victim.steady_left = 0.0
	hitter.pos = victim.pos - out * 1.3
	hitter.vel = out * 14.0
	hitter.facing = out.angle()
	hitter.check_left = 0.3


func _watch_hits(s: MatchSim, me: int, seen: Array[int]) -> void:
	for e: SimEvent in s.events:
		if e.flattened() and e.other != me:
			seen[0] += 1
			check(s.skaters[e.other].down, "%d was hit at tick %d and is still on his feet at %d" % [e.other, e.tick, s.tick_count])
		elif e.type == SimEvent.GLASS_BREAK:
			seen[1] += 1
			check(not s.rink.at_bench(Vector2(e.pos.x, e.pos.z)), "a pane broke at the benches, where there is none")
		elif e.type == SimEvent.OVER_BOARDS:
			seen[2] += 1
			check((e.detail == "bench") == s.rink.at_bench(Vector2(e.pos.x, e.pos.z)), "he went over into the %s somewhere else" % e.detail)
			check(e.skater == me or s.skaters[e.skater].place == SkaterState.Place.OVER, "he went over but still stands on the ice")


## Four people, ten minutes in quarters that run side by side.
func test_four_people_two_on_two() -> void:
	_two_on_two(21)


func test_four_people_two_on_two_again() -> void:
	_two_on_two(31)


func _two_on_two(seed_value: int) -> void:
	var m := NetMatch.new(120.0, 15.0, 2.0, Link.Mode.VERSUS, seed_value, EVERY_RULE_3, null, [1, 0, 1])
	_play(m, HALF_OF_FIVE)
	_check_all(m, "2 people on 2")


func test_four_people_against_the_computer() -> void:
	_against_the_computer(22)


func test_four_people_against_the_computer_again() -> void:
	_against_the_computer(32)


func _against_the_computer(seed_value: int) -> void:
	var m := NetMatch.new(120.0, 15.0, 2.0, Link.Mode.COOP, seed_value, EVERY_RULE_5, null, [0, 0, 0])
	_play(m, HALF_OF_FIVE)
	_check_all(m, "4 people against the computer, 5 on 5")


func test_four_people_three_on_one() -> void:
	var m := NetMatch.new(200.0, 25.0, 2.0, Link.Mode.VERSUS, 23, EVERY_RULE_3, null, [1, 1, 1])
	_play(m, HALF_OF_FIVE)
	_check_all(m, "1 person on 3, 200 ms")


func test_four_people_five_on_five() -> void:
	var m := NetMatch.new(60.0, 8.0, 2.0, Link.Mode.VERSUS, 24, EVERY_RULE_5, null, [1, 0, 1])
	_play(m, HALF_OF_FIVE)
	_check_all(m, "2 people on 2, 5 on 5, 60 ms")


## One terrible line. The other two play as if he was not there.
func test_one_bad_line_slows_nobody_else() -> void:
	var delays: Array[Array] = []
	for bad: bool in [false, true]:
		var m := NetMatch.new(60.0, 8.0, 0.0, Link.Mode.VERSUS, 25, GameSettings.new().rules(), null, [1, 1, 0])
		if bad:
			m.pals[1].tuning.fake_ping = 300.0
			m.pals[1].tuning.fake_jitter = 80.0
			m.pals[1].tuning.fake_loss = 10.0
			m.pals[1].tuning.fake_stall = 400.0
		_play(m, 60 * 60)
		_check_all(m, "one bad line" if bad else "all good")
		delays.append([])
		for k: int in [0, 2]:
			delays[-1].append_array([NetMatch.share_of(m.pals[k].key_delay, 0.95), NetMatch.share_of(m.pals[k].view_delay, 0.95)])
	print("      the others: %s alone, %s beside him" % delays)
	for i: int in delays[0].size():
		check(delays[1][i] <= delays[0][i] + 1.0, "somebody else got %.1f ms instead of %.1f" % [delays[1][i], delays[0][i]])


## One says goodbye, one's PC dies. The computer plays on for both, and the last one notices nothing.
func test_people_leave_in_the_middle() -> void:
	var m := NetMatch.new(80.0, 10.0, 1.0, Link.Mode.VERSUS, 26, GameSettings.new().rules(), null, [1, 1, 0])
	for i: int in 900:
		m.tick()
	m.pals[0].gone = true
	m.pals[0].link.leave()
	for i: int in 900:
		m.tick()
	check(m.seats[1].gone and not m.seats[2].gone and m.host.people.size() == 3, "the one who left is still in")
	check(m.pals[1].link.people.size() == 3 and m.pals[1].link.playing(), "the others were not told, or stopped")
	# No goodbye: his transport just dies.
	m.pals[1].gone = true
	m.host.guests[0].net.state = Transport.State.CLOSED
	(m.host.guests[0].net as LoopTransport).other = null
	for i: int in 900:
		m.tick()
	check(m.seats[2].gone and m.host.connected and m.pals[2].link.playing(), "the crash stopped the game")
	_play(m, 600)
	_check_all(m, "after two left")
	check(m.stats.bad_numbers == 0, "bad numbers after they left")


## His internet drops for ten seconds. He gets the same seat back and plays like before.
func test_back_in_the_same_game() -> void:
	var m := NetMatch.new(80.0, 10.0, 1.0, Link.Mode.VERSUS, 31, GameSettings.new().rules(), null, [1, 0])
	for i: int in 900:
		m.tick()
	m.break_line(0)
	for i: int in 600:
		m.tick()
	check(m.seats[1].gone and not m.seats[2].gone, "the computer did not take over")
	m.come_back(0)
	check(not m.seats[1].gone, "he is not back")
	for i: int in 60:
		m.tick()
	var p: NetMatch.Pal = m.pals[0]
	check(p.view.score == [m.sim.score[1], m.sim.score[0]] and p.view.period == m.sim.period, "his score is %s" % [p.view.score])
	check(absf(p.view.clock - m.sim.clock) < 1.0, "his clock says %.1f, not %.1f" % [p.view.clock, m.sim.clock])
	p.jumps.clear()
	p.puck_jumps.clear()
	p.key_delay.clear()
	var before: int = m.play_ticks
	for i: int in 3000:
		m.tick()
	check(m.play_ticks > before, "nothing goes on")
	check(m.pals.all(func(one: NetMatch.Pal) -> bool: return one.link.playing()), "somebody does not play")
	check(p.worst_desync < 0.05 and p.compared > 2000, "his picture is %.2f m off" % p.worst_desync)
	check(NetMatch.share_of(p.key_delay, 0.5) < 200.0 and not p.key_delay.is_empty(), "his keys take %.0f ms" % NetMatch.share_of(p.key_delay, 0.5))
	check(m.problems.is_empty() and m.shared == 0, "problems: %s, one skater for two: %d" % [m.problems, m.shared])
