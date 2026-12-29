extends TestCase
## Fights: only after something, only if both want it, the three moves beat each
## other in a circle, and both teams keep all their men.


func _calm(seed_value: int = 1) -> MatchSim:
	var sim: MatchSim = match_sim(seed_value)
	sim.config.ref_strictness = 0.0
	sim.phase = MatchSim.Phase.PLAY
	for s: SkaterState in sim.skaters:
		s.pos = Vector2(-10 + s.id * 4, 15)
	sim.puck.pos = sim.on_ice(Vector2(0, 10))
	sim.tuning.fight_offer_chance = 1.0
	sim.tuning.injury_chance = 0.0
	return sim


func _idle(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for i: int in sim.skaters.size():
		inputs.append(SkaterInput.new())
	return inputs


## A huge hit, then a whistle.
func _offer(sim: MatchSim) -> void:
	sim.skaters[0].pos = Vector2(0, 5)
	sim.skaters[3].pos = Vector2(0.95, 5)
	Contact._hit(sim, sim.skaters[0], sim.skaters[3], 13.5)
	sim.blow(1.5, Vector2.ZERO)


## Both say yes and skate to each other.
func _start(sim: MatchSim) -> bool:
	_offer(sim)
	for i: int in 600:
		var inputs: Array[SkaterInput] = _idle(sim)
		inputs[0].protect = i > 2
		inputs[3].protect = i > 20
		sim.tick(inputs)
		if sim.fight != null and sim.fight.stage == Fight.Stage.FIGHT:
			return true
	return false


## Each does one thing. Taps are let go after a tick.
func _trade(sim: MatchSim, a: Fight.Act, b: Fight.Act, ticks: int = 30) -> PackedStringArray:
	var seen := PackedStringArray()
	for i: int in ticks:
		var inputs: Array[SkaterInput] = _idle(sim)
		for pair: Array in [[0, a], [3, b]]:
			inputs[pair[0]].shoot = pair[1] == Fight.Act.PUNCH and i == 0
			inputs[pair[0]].deke = pair[1] == Fight.Act.GRAB and i == 0
			inputs[pair[0]].pass_puck = pair[1] == Fight.Act.BLOCK
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.PUNCH:
				seen.append("%d %s" % [e.skater, e.detail])
	return seen


func test_no_offer_without_a_reason_or_long_after() -> void:
	var sim: MatchSim = _calm()
	sim.blow(1.5, Vector2.ZERO)
	check(sim.fight == null, "nothing happened, so nobody should be asked")
	sim = _calm()
	Fight.anger(sim, sim.skaters[0], sim.skaters[3])
	sim.tick_count += int(sim.tuning.fight_memory * 60.0) + 1
	sim.blow(1.5, Vector2.ZERO)
	check(sim.fight == null, "that was too long ago")


func test_both_have_to_say_yes() -> void:
	var sim: MatchSim = _calm()
	_offer(sim)
	check(sim.fight != null, "they should be asked")
	for i: int in 600:
		var inputs: Array[SkaterInput] = _idle(sim)
		inputs[0].protect = i % 20 < 10
		sim.tick(inputs)
		check(sim.phase != MatchSim.Phase.FIGHT, "one of them never said yes")
		if sim.phase == MatchSim.Phase.FACEOFF:
			break
	check(sim.phase == MatchSim.Phase.FACEOFF and sim.fight == null, "play should go on")


func test_holding_the_key_from_before_is_not_a_yes() -> void:
	var sim: MatchSim = _calm()
	_offer(sim)
	for i: int in 60:
		var inputs: Array[SkaterInput] = _idle(sim)
		inputs[0].protect = true
		inputs[3].protect = true
		sim.tick(inputs)
	check(not sim.fight.men[0].yes and not sim.fight.men[1].yes, "nobody pressed anything new")


## A huge hit with no whistle.
func _hit_in_play(will: bool) -> MatchSim:
	var sim: MatchSim = _calm()
	sim.ai = (load("res://tuning/ai.tres") as AiTuning).duplicate() as AiTuning
	sim.ai.fight_will = 1.0 if will else 0.0
	sim.skaters[0].pos = Vector2(0, 5)
	sim.skaters[3].pos = Vector2(0.95, 5)
	Contact._hit(sim, sim.skaters[0], sim.skaters[3], 13.5)
	return sim


## ai is whether nobody plays for the red team.
func _tick_team(sim: MatchSim, ai: bool, press: int) -> void:
	var inputs: Array[SkaterInput] = _idle(sim)
	if ai:
		for s: SkaterState in sim.skaters:
			if s.team == 1:
				inputs[s.id] = null
	if press >= 0:
		inputs[press].protect = true
	sim.tick(inputs)


func test_play_goes_on_while_they_are_asked() -> void:
	var sim: MatchSim = _hit_in_play(true)
	var asked: int = 0
	for i: int in 400:
		_tick_team(sim, false, -1)
		check(sim.phase == MatchSim.Phase.PLAY, "nobody said yes, so play should not stop")
		asked += int(sim.fight != null)
	check(absi(asked - int(sim.tuning.fight_offer_time * 60.0)) < 4, "they were asked for %.1f s" % (asked / 60.0))


func test_a_team_mate_you_are_playing_says_yes_and_it_starts() -> void:
	var sim: MatchSim = _hit_in_play(true)
	var seat := HumanSeat.new(0, 1)
	var whistle: String = ""
	for i: int in 900:
		# You are skater 1, not the one who made the hit.
		_tick_team(sim, true, 1 if sim.fight != null and i % 10 < 3 else -1)
		seat.follow_play(sim)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.WHISTLE:
				whistle = e.detail
		if sim.fight != null and sim.fight.stage == Fight.Stage.FIGHT:
			break
	check(whistle == "fight" and sim.phase == MatchSim.Phase.FIGHT, "no fight: whistle '%s'" % whistle)
	check(seat.skater == 0, "you should be the one fighting, not %d" % seat.skater)


func test_a_no_is_said_out_loud_and_play_goes_on() -> void:
	var sim: MatchSim = _hit_in_play(false)
	var no: int = -1
	for i: int in 300:
		if no >= 0:
			break
		_tick_team(sim, true, 0 if sim.fight != null and i % 10 < 3 else -1)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.FIGHT_OFFER and e.detail == "no":
				no = e.skater
	check(no == 3 and sim.fight == null and sim.phase == MatchSim.Phase.PLAY, "skater 3 should have said no, got %d" % no)


func test_punch_beats_grab_beats_block_beats_punch() -> void:
	var sim: MatchSim = _calm()
	check(_start(sim), "the fight never started")
	for i: int in 20:
		sim.tick(_idle(sim))
	var gap: float = sim.skaters[0].pos.distance_to(sim.skaters[3].pos)
	check(absf(gap - sim.tuning.fight_gap) < 0.05, "they stand %.2f m apart" % gap)
	var men: Array[Fight.Man] = sim.fight.men
	var seen: PackedStringArray = _trade(sim, Fight.Act.PUNCH, Fight.Act.GRAB)
	check("0 landed" in seen and "3 grab" not in seen and men[1].health < 0.85, "a punch should beat a grab: %s" % seen)
	var before: float = men[1].health
	seen = _trade(sim, Fight.Act.PUNCH, Fight.Act.BLOCK, 60)
	check("0 blocked" in seen and before - men[1].health < 0.03, "a block should beat a punch: %s" % seen)
	seen = _trade(sim, Fight.Act.GRAB, Fight.Act.BLOCK, 20)
	check("0 grab" in seen and men[1].held_left > 0.0, "a grab should beat a block: %s" % seen)


func test_a_knockout_costs_nobody_a_man_and_fires_up_the_winners() -> void:
	var sim: MatchSim = _calm()
	sim.tuning.injury_chance = 0.2
	check(_start(sim), "the fight never started")
	var clock: float = sim.clock
	sim.skaters[1].stamina = 0.1
	for i: int in 40:
		if sim.fight != null:
			_trade(sim, Fight.Act.PUNCH, Fight.Act.NONE)
	check(sim.fight == null and sim.phase != MatchSim.Phase.FIGHT, "it never ended")
	check(sim.clock == clock, "the clock ran during the fight")
	check(sim.skaters[1].stamina > 0.9 and sim.skaters[1].fired_left > 0.0 and sim.skaters[4].fired_left == 0.0, "the winners should get a boost")
	check(sim.skaters[3].down and sim.carried == 3, "he should lie there until they come for him")
	for i: int in 700:
		if sim.phase == MatchSim.Phase.FACEOFF:
			break
		sim.tick(_idle(sim))
	check(sim.count_of(0) == 3 and sim.count_of(1) == 3, "both teams should be complete")
	check(sim.skaters[0].man != 0 and sim.skaters[3].man != 0, "both fighters should be off")
	check(Vector2i(1, 0) in sim.unfit and sim.sitting.size() == 1, "the one who was knocked out is done for the night")
	var sub: int = sim.skaters[0].man
	for sit: Fight.Sitting in sim.sitting:
		sit.left = 0.0
	sim._set_faceoff(Vector2.ZERO)
	check(sim.skaters[0].man == 0 and sim.sitting.is_empty(), "the winner should be back, %d is still in" % sub)
	check(sim.skaters[3].man != 0, "the loser came back")


func test_no_injuries_means_none_from_a_knockout_either() -> void:
	var sim: MatchSim = _calm()
	sim.tuning.injury_chance = 0.0
	check(_start(sim), "the fight never started")
	for i: int in 40:
		if sim.fight != null:
			_trade(sim, Fight.Act.PUNCH, Fight.Act.NONE)
	check(sim.skaters[3].down and not sim.skaters[3].hurt and sim.sitting.size() == 2, "he should only sit his five minutes")


func test_time_runs_out_and_the_one_with_more_left_wins() -> void:
	var sim: MatchSim = _calm()
	check(_start(sim), "the fight never started")
	_trade(sim, Fight.Act.NONE, Fight.Act.PUNCH)
	var over: SimEvent = null
	for i: int in 60 * 25:
		sim.tick(_idle(sim))
		for e: SimEvent in sim.events:
			if e.type == SimEvent.FIGHT_OVER:
				over = e
	check(over != null and over.skater == 3 and over.detail == "decision", "skater 3 should win on points")


func test_ai_fights_end_and_the_better_one_wins_more() -> void:
	var wins: int = 0
	var longest: float = 0.0
	var total: float = 0.0
	for i: int in 40:
		var levels: Array[AiLevel] = [load("res://tuning/ai_all_star.tres") as AiLevel, load("res://tuning/ai_rookie.tres") as AiLevel]
		var sim: MatchSim = _calm(i + 1)
		sim.levels = levels
		sim.ai = (load("res://tuning/ai.tres") as AiTuning).duplicate() as AiTuning
		sim.ai.fight_will = 1.0
		_offer(sim)
		var none: Array[SkaterInput] = []
		none.resize(sim.skaters.size())
		var ticks: int = 0
		var done: bool = false
		while not done and ticks < 60 * 40:
			sim.tick(none)
			ticks += int(sim.phase == MatchSim.Phase.FIGHT)
			for e: SimEvent in sim.events:
				if e.type == SimEvent.FIGHT_OVER:
					done = true
					wins += int(e.team == 0)
		check(done, "fight %d never ended" % i)
		longest = maxf(longest, ticks / 60.0)
		total += ticks / 60.0
	print("      All-Star won %d of 40, average %.1f s, longest %.1f s" % [wins, total / 40.0, longest])
	check(wins >= 24, "the All-Star won only %d of 40" % wins)


func test_your_team_mate_who_is_asked_becomes_you() -> void:
	var sim: MatchSim = _calm()
	var seat := HumanSeat.new(1, 5)
	sim.events.clear()
	_offer(sim)
	seat.follow_play(sim)
	check(seat.skater == 5, "nobody said yes yet, so you stay who you are")
	for i: int in 400:
		var inputs: Array[SkaterInput] = _idle(sim)
		inputs[0].protect = i > 2
		inputs[5].protect = i > 2
		sim.tick(inputs)
		seat.follow_play(sim)
		if sim.phase == MatchSim.Phase.FIGHT:
			break
	check(seat.skater == 3, "you should be the one who fights")
	seat.switch_player(sim)
	check(seat.skater == 3, "you cannot switch away from a fight")


## The friend's keys, his view of the fight and the winner all go over a bad connection.
func test_a_whole_fight_online() -> void:
	var m := NetMatch.new(100.0, 12.0, 2.0, Link.Mode.VERSUS, 5)
	m.switching = false
	while m.sim.phase != MatchSim.Phase.PLAY:
		m.tick()
	for s: SkaterState in m.sim.skaters:
		s.pos = Vector2(-8 + s.id * 3, 6)
	m.sim.tuning.fight_offer_chance = 1.0
	Fight.anger(m.sim, m.sim.skaters[0], m.sim.skaters[4])
	m.sim.blow(1.5, Vector2.ZERO)
	check(m.sim.fight != null, "no offer")
	m.host_seat.follow_play(m.sim)
	m.friend_seat.follow_play(m.sim)
	var his: int = m.friend.side.skater(4)
	var hits: Array[int] = [0, 0]
	var worst: float = 0.0
	var ended: int = -1
	var seen_end: int = -1
	var up: float = 0.0
	for i: int in 60 * 40:
		# The host's man always says yes, and the friend answers from what he sees.
		if m.sim.fight != null:
			m.sim.fight.men[0].will = true
		if m.view.fight != null and m.view.fight.side_of(his) >= 0:
			var me: Fight.Man = m.view.fight.men[m.view.fight.side_of(his)]
			me.will = true
			if m.view.fight.stage == Fight.Stage.FIGHT:
				check(m.friend.seat_now().skater == his, "the friend is not the one fighting")
				me.wait = 1.0 if i % 40 != 0 else 0.0
				up += MatchSim.DT
				var gap: float = m.view.skaters[his].pos.distance_to(m.view.skaters[m.friend.side.skater(0)].pos)
				if up > 0.5:
					worst = maxf(worst, absf(gap - m.sim.tuning.fight_gap))
		m.tick()
		for e: SimEvent in m.sim.events:
			if e.type == SimEvent.PUNCH and e.detail != "missed":
				hits[int(e.skater == 4)] += 1
			if e.type == SimEvent.FIGHT_OVER:
				ended = e.skater
		for e: SimEvent in m.view.events:
			if e.type == SimEvent.FIGHT_OVER:
				seen_end = e.skater
		if seen_end >= 0:
			break
	check(ended >= 0 and seen_end == m.friend.side.skater(ended), "host saw %d win, friend saw %d" % [ended, seen_end])
	check(hits[0] > 0 and hits[1] > 0, "punches and grabs by each: %s" % [hits])
	check(worst < 0.4, "the friend saw them %.2f m off" % worst)
	check(m.problems.is_empty(), "problems: %s" % m.problems)
