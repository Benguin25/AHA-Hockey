extends TestCase
## The goalie comes off for one more skater: by hand, and by himself when the net is safe.


func _blank(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		inputs.append(SkaterInput.new())
	return inputs


## Play goes on with team 0 holding the puck at its own blue line and everybody out of the way.
func _start(seed_value: int = 1) -> MatchSim:
	var sim: MatchSim = match_sim(seed_value)
	var places := PackedVector2Array()
	for s: SkaterState in sim.skaters:
		places.append(Vector2(-9.0 + s.id * 2.0, 8.0 if s.team == 0 else -8.0))
	sim.arrange(places, 0)
	return sim


func _run(sim: MatchSim, seconds: float, until: Callable = Callable()) -> Array[SimEvent]:
	var seen: Array[SimEvent] = []
	for i: int in roundi(seconds * 60.0):
		sim.tick(_blank(sim))
		seen.append_array(sim.events)
		if until.is_valid() and until.call():
			break
	return seen


func _press(sim: MatchSim, id: int) -> void:
	var inputs: Array[SkaterInput] = _blank(sim)
	inputs[id].pull_goalie = true
	sim.tick(inputs)
	# Still held, by another skater of his.
	inputs = _blank(sim)
	inputs[id + 1].pull_goalie = true
	sim.tick(inputs)


func _on(sim: MatchSim, team: int) -> int:
	var men: int = 0
	for s: SkaterState in sim.active:
		men += int(s.team == team)
	return men


func _out(sim: MatchSim, team: int) -> GoalieState.Out:
	return sim.goalies[team].out


func test_by_hand_he_goes_off_and_comes_back() -> void:
	var sim: MatchSim = _start()
	_press(sim, 0)
	check(sim.goalies[0].by_hand and not sim.goalies[1].by_hand, "one press should call off our goalie only")
	check(_on(sim, 0) == 3, "the extra man came on before the goalie was off")
	_run(sim, 10.0, func() -> bool: return _out(sim, 0) == GoalieState.Out.OUT)
	check(_out(sim, 0) == GoalieState.Out.OUT, "he never got to the bench")
	check(_on(sim, 0) == 4 and sim.count_of(0) == 3 and _on(sim, 1) == 3, "wrong number of men: %d" % _on(sim, 0))
	var extra: SkaterState = GoaliePull.extra_of(sim, 0)
	var men: Array[int] = []
	for s: SkaterState in sim.active:
		if s.team == 0:
			check(s.man not in men, "one man is on the ice twice")
			men.append(s.man)
	check(extra.place == SkaterState.Place.ICE and sim.rink.boards_distance(extra.pos) < 0.0, "the extra man is not on the ice")
	_press(sim, 0)
	_run(sim, 25.0, func() -> bool: return _out(sim, 0) == GoalieState.Out.IN)
	check(_out(sim, 0) == GoalieState.Out.IN and _on(sim, 0) == 3, "he did not come back: %d, %d men" % [_out(sim, 0), _on(sim, 0)])


func test_by_hand_he_stays_off_after_a_whistle_but_not_after_a_goal() -> void:
	var sim: MatchSim = _start()
	_press(sim, 0)
	_run(sim, 10.0, func() -> bool: return _out(sim, 0) == GoalieState.Out.OUT)
	sim.blow(0.5, Vector2(5, 5))
	_run(sim, 1.0, func() -> bool: return sim.phase == MatchSim.Phase.FACEOFF)
	check(sim.phase == MatchSim.Phase.FACEOFF and _out(sim, 0) == GoalieState.Out.OUT and _on(sim, 0) == 4, "back in his net after a whistle")
	sim._score_goal(int(MatchSim.attack_dir(1)))
	_run(sim, 40.0, func() -> bool: return sim.phase == MatchSim.Phase.FACEOFF)
	check(sim.phase == MatchSim.Phase.FACEOFF and _out(sim, 0) == GoalieState.Out.IN and _on(sim, 0) == 3, "still off after a goal")


func test_an_empty_net_stops_nothing() -> void:
	for pulled: bool in [true, false]:
		var sim: MatchSim = _start()
		if pulled:
			_press(sim, 0)
			_run(sim, 10.0, func() -> bool: return _out(sim, 0) == GoalieState.Out.OUT)
		sim.release_puck(sim.skaters[0])
		sim.puck.pos = sim.on_ice(Vector2(0.0, 18.0))
		sim.puck.vel = Vector3(0, 0, 14)
		_run(sim, 1.5, func() -> bool: return sim.score[1] == 1)
		check(sim.score[1] == int(pulled), "pulled %s, goals %d" % [pulled, sim.score[1]])


func test_he_goes_by_himself_on_a_delayed_penalty() -> void:
	var sim: MatchSim = _start()
	sim.ref.delayed.append(Penalty.new(4, 1, "tripping", 30.0, false))
	_run(sim, 10.0, func() -> bool: return _out(sim, 0) == GoalieState.Out.OUT)
	check(_out(sim, 0) == GoalieState.Out.OUT and _on(sim, 0) == 4, "he stayed in")
	check(_out(sim, 1) == GoalieState.Out.IN, "the wrong goalie went")
	sim._give_puck(sim.skaters[3])
	_run(sim, 0.1)
	check(sim.phase == MatchSim.Phase.DEAD, "no whistle when they touched it")
	_run(sim, 15.0, func() -> bool: return sim.phase == MatchSim.Phase.FACEOFF)
	check(_out(sim, 0) == GoalieState.Out.IN and _on(sim, 0) == 3 and _on(sim, 1) == 2, "after the whistle: %d on %d" % [_on(sim, 0), _on(sim, 1)])


func test_he_stays_in_when_they_have_the_puck_or_both_did_it() -> void:
	var sim: MatchSim = _start()
	sim.ref.delayed.append(Penalty.new(1, 0, "tripping", 30.0, false))
	sim.ref.delayed.append(Penalty.new(4, 1, "tripping", 30.0, false))
	for g: GoalieState in sim.goalies:
		check(not GoaliePull._is_wanted(sim, g), "goalie %d left with penalties on both" % g.team)


func test_he_goes_by_himself_when_one_of_theirs_is_hurt() -> void:
	var sim: MatchSim = _start()
	sim.skaters[4].hurt = true
	sim.skaters[4].stun_left = 99.0
	sim.hurt_team = 1
	sim.hurt_wait = 0.5
	_run(sim, 10.0, func() -> bool: return _out(sim, 0) == GoalieState.Out.OUT)
	check(_out(sim, 0) == GoalieState.Out.OUT and _out(sim, 1) == GoalieState.Out.IN, "nobody went off for an injury")


func test_the_extra_man_can_get_a_penalty() -> void:
	var sim: MatchSim = _start()
	_press(sim, 0)
	_run(sim, 10.0, func() -> bool: return _out(sim, 0) == GoalieState.Out.OUT)
	var extra: SkaterState = GoaliePull.extra_of(sim, 0)
	var man: int = extra.man
	sim.ref.delayed.append(Penalty.new(extra.id, 0, "tripping", 30.0, false))
	sim._give_puck(sim.skaters[0])
	_run(sim, 15.0, func() -> bool: return sim.phase == MatchSim.Phase.FACEOFF)
	var boxed: Array[int] = []
	for s: SkaterState in sim.skaters:
		if s.place == SkaterState.Place.BOX:
			boxed.append(s.man)
	check(boxed == [man], "in the box: %s, wanted %d" % [boxed, man])
	check(_on(sim, 0) == 3 and sim.count_of(0) == 2, "%d men on the ice" % _on(sim, 0))


func test_not_in_a_shootout_and_not_in_practice() -> void:
	var sim: MatchSim = _start()
	_press(sim, 0)
	_run(sim, 10.0, func() -> bool: return _out(sim, 0) == GoalieState.Out.OUT)
	sim._start_solo(3, false)
	check(_out(sim, 0) == GoalieState.Out.IN and sim.active.size() == 1, "nobody in the net for a penalty shot")
	check(practice_sim().extras.is_empty(), "practice has extra men")


func test_it_crosses_the_wire() -> void:
	var sim: MatchSim = _start()
	_press(sim, 0)
	_run(sim, 10.0, func() -> bool: return _out(sim, 0) == GoalieState.Out.OUT)
	for turned: bool in [false, true]:
		var side := Side.new(turned, [3, 3])
		var ids: Array[int] = []
		for s: SkaterState in sim.skaters:
			var id: int = side.skater(s.id)
			check(id not in ids and id >= 0 and id < side.count(), "skater %d becomes %d" % [s.id, id])
			ids.append(id)
		check(side.skater(6) == (7 if turned else 6), "the extra men did not change sides")
	var input := SkaterInput.new()
	input.pull_goalie = true
	var frame: InputFrame = InputFrame.take(input, false, InputFrame.new())
	var p := Packet.new()
	frame.write(p, Side.new(false, [3, 3]))
	check(PressReader.new().read(InputFrame.read(Packet.from(p.bytes), 1)).input().pull_goalie, "the press was lost")
