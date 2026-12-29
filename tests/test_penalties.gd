extends TestCase
## Fouls, the penalty box, who is on the ice, penalty shots and the shootout.


func _config(size: int) -> MatchConfig:
	var config: MatchConfig = (load("res://tuning/match.tres") as MatchConfig).duplicate() as MatchConfig
	config.skaters_team_0 = size
	config.skaters_team_1 = size
	config.min_skaters = 3 if size > 3 else 2
	config.ref_strictness = 1.0
	return config


func _give(sim: MatchSim, id: int, seconds: float = 30.0, major: bool = false) -> void:
	sim.ref.penalties.append(Penalty.new(id, sim.skaters[id].team, "tripping", seconds, major))


func _men(sim: MatchSim) -> Array[int]:
	return [sim.count_of(0), sim.count_of(1)]


func _blank(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		inputs.append(SkaterInput.new())
	return inputs


## Plays on with everyone standing still and nobody near the puck.
func _wait(sim: MatchSim, seconds: float) -> void:
	var inputs: Array[SkaterInput] = _blank(sim)
	sim.phase = MatchSim.Phase.PLAY
	for s: SkaterState in sim.active:
		s.pos = Vector2(-11, -12 + s.id * 2.5)
	sim.puck.pos = sim.on_ice(Vector2(10, 0))
	for i: int in roundi(seconds * 60.0):
		sim.tick(inputs)


func test_three_on_three_goes_three_on_two_and_a_second_one_waits() -> void:
	var sim: MatchSim = match_sim(1, _config(3))
	_give(sim, 0, 10.0)
	_give(sim, 1, 10.0)
	sim._set_faceoff(Vector2.ZERO)
	check(_men(sim) == [2, 3], "stacked: %s" % [_men(sim)])
	check(sim.skaters[0].place == SkaterState.Place.BOX and sim.skaters[1].place == SkaterState.Place.ICE, "wrong man in the box")
	check(sim.centre_of(0) == sim.skaters[1], "the centre is in the box and nobody takes the draw")
	_wait(sim, 10.5)
	check(_men(sim) == [2, 3], "the second penalty never started: %s" % [_men(sim)])
	_wait(sim, 10.0)
	check(_men(sim) == [3, 3], "still short after both: %s" % [_men(sim)])
	check(sim.ref.penalties.is_empty(), "penalties left over")


func test_five_on_five_never_goes_under_three() -> void:
	var sim: MatchSim = match_sim(1, _config(5))
	for id: int in 3:
		_give(sim, id, 10.0 + id)
	_give(sim, 5, 5.0)
	sim._set_faceoff(Vector2.ZERO)
	check(_men(sim) == [3, 4], "three against one: %s" % [_men(sim)])
	_wait(sim, 5.2)
	check(_men(sim) == [3, 5], "theirs ended: %s" % [_men(sim)])
	_wait(sim, 6.2)
	# The first two are done, the third has only just started.
	check(_men(sim) == [4, 5], "two of ours ended: %s" % [_men(sim)])


func test_same_man_serves_his_two_one_after_the_other() -> void:
	var sim: MatchSim = match_sim(1, _config(5))
	_give(sim, 0, 5.0)
	_give(sim, 0, 5.0)
	sim._set_faceoff(Vector2.ZERO)
	_wait(sim, 6.0)
	check(_men(sim) == [4, 5], "double minor ended early: %s" % [_men(sim)])
	_wait(sim, 4.5)
	check(_men(sim) == [5, 5], "double minor never ended: %s" % [_men(sim)])


func test_overtime_gives_extra_men_instead_of_going_under_three() -> void:
	for both: bool in [false, true]:
		var sim: MatchSim = match_sim(1, _config(5))
		sim.period = 4
		_give(sim, 0, 5.0)
		if both:
			_give(sim, 5, 5.0)
		sim._set_faceoff(Vector2.ZERO)
		var want: Array[int] = [3, 3]
		if not both:
			want[1] = 4
		check(_men(sim) == want, "overtime: %s, wanted %s" % [_men(sim), want])
		if not both:
			_wait(sim, 5.2)
			check(_men(sim) == [4, 4], "he did not come back: %s" % [_men(sim)])
			sim._set_faceoff(Vector2.ZERO)
			check(_men(sim) == [3, 3], "not back to three each: %s" % [_men(sim)])


func test_a_power_play_goal_ends_a_minor_but_not_a_major() -> void:
	for major: bool in [false, true]:
		var sim: MatchSim = match_sim(1, _config(3))
		_give(sim, 0, 30.0, major)
		sim._set_faceoff(Vector2.ZERO)
		sim.phase = MatchSim.Phase.PLAY
		sim._score_goal(int(MatchSim.attack_dir(1)))
		sim._set_faceoff(Vector2.ZERO)
		check(_men(sim) == ([2, 3] if major else [3, 3]), "after the goal, major %s: %s" % [major, _men(sim)])
	# Scoring while short changes nothing.
	var short: MatchSim = match_sim(1, _config(3))
	_give(short, 0)
	short._set_faceoff(Vector2.ZERO)
	short.phase = MatchSim.Phase.PLAY
	short._score_goal(int(MatchSim.attack_dir(0)))
	short._set_faceoff(Vector2.ZERO)
	check(_men(short) == [2, 3], "short-handed goal: %s" % [_men(short)])


func test_play_goes_on_until_the_guilty_team_has_the_puck() -> void:
	var sim: MatchSim = match_sim(1, _config(3))
	sim.phase = MatchSim.Phase.PLAY
	for s: SkaterState in sim.skaters:
		s.pos = Vector2(-9 + s.id * 3.5, 6.0 if s.team == 0 else -6.0)
	var inputs: Array[SkaterInput] = _blank(sim)
	inputs[0].call_puck = true
	sim.tick(inputs)
	sim.ref.foul(sim, "hooking", sim.skaters[3], sim.skaters[0], false)
	inputs[0].call_puck = false
	for i: int in 60:
		sim.tick(inputs)
	check(sim.phase == MatchSim.Phase.PLAY and sim.puck.carrier == 0, "whistled while the other team had it")
	inputs[4].call_puck = true
	sim.tick(inputs)
	check(sim.phase == MatchSim.Phase.DEAD, "no whistle when they touched it")
	check(sim.ref.penalties.size() == 1 and sim.ref.penalties[0].skater == 3, "nobody got the penalty")
	check(sim.faceoff_spot.y < -10.0, "the faceoff should be in their end: %s" % sim.faceoff_spot)


func test_hits_are_judged_by_where_and_when() -> void:
	var sim: MatchSim = match_sim(1, _config(3))
	sim.phase = MatchSim.Phase.PLAY
	var a: SkaterState = sim.skaters[0]
	var b: SkaterState = sim.skaters[3]
	var cases: Array[Array] = [
		# where he stands, facing, has the puck, puck, run up -> call
		[Vector2(0, 5), Vector2(0, 1), true, Vector2(0, 5.5), 0.0, ""],
		[Vector2(0, 5), Vector2(0, 1), false, Vector2(9, -9), 0.0, "interference"],
		[Vector2(0, 5), Vector2(0, -1), true, Vector2(0, 4), 0.0, "charging"],
		[Vector2(0, 5), Vector2(0, 1), true, Vector2(0, 5.5), 3.0, "charging"],
		[Vector2(0, -29.5), Vector2(0, -1), true, Vector2(0, -30), 0.0, "boarding"]]
	for c: Array in cases:
		sim.ref.delayed.clear()
		sim.ref.shot_for = Referee.NOBODY
		b.pos = c[0]
		b.facing = (c[1] as Vector2).angle()
		b.since_puck = 0.0 if c[2] else 5.0
		a.pos = b.pos + Vector2(0, 0.8)
		a.run_up = c[4]
		sim.puck.pos = sim.on_ice(c[3])
		Referee.check_hit(sim, a, b, 10.0, c[2])
		var got: String = sim.ref.delayed[0].kind if not sim.ref.delayed.is_empty() else ""
		check(got == c[5], "wanted '%s', got '%s'" % [c[5], got])


func test_breakaway_foul_is_a_penalty_shot_and_the_ice_is_clear() -> void:
	var sim: MatchSim = match_sim(1, _config(3))
	sim.phase = MatchSim.Phase.PLAY
	for s: SkaterState in sim.skaters:
		s.pos = Vector2(-9 + s.id * 3, 10)
	sim.skaters[0].pos = Vector2(0, -8)
	sim.skaters[3].pos = Vector2(0, -6)
	sim.ref.foul(sim, "tripping", sim.skaters[3], sim.skaters[0], true)
	sim.blow(1.0, Vector2.ZERO)
	var inputs: Array[SkaterInput] = []
	inputs.resize(6)
	var seen: Array[StringName] = []
	for i: int in 60 * 20:
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			seen.append(e.type)
		if sim.solo != null:
			check(_men(sim) == [1, 0], "others on the ice: %s" % [_men(sim)])
		if sim.phase == MatchSim.Phase.FACEOFF:
			break
	check(SimEvent.SOLO_SET in seen and SimEvent.SOLO_DONE in seen, "no penalty shot was taken")
	check(_men(sim) == [3, 3] and sim.ref.penalties.is_empty(), "someone still sat for it: %s" % [_men(sim)])


func test_shootout_ends_as_soon_as_nobody_can_catch_up() -> void:
	var results: Array[Array] = [
		[[1, 0, 1, 0], 0], [[0, 0, 0, 0, 0, 0], -1], [[1, 1, 1, 1, 0, 1], 1], [[1, 1, 1, 1, 1, 1, 1], -1],
		[[1, 1, 1, 1, 1, 1, 1, 0], 0], [[0, 0, 1, 0, 0], -1], [[0, 0, 1, 0, 1], 0]]
	for r: Array in results:
		var shootout := Shootout.new(3, 0)
		for made: int in r[0]:
			shootout.tries[shootout.next_team()].append(made)
		check(shootout.winner() == r[1], "%s gave %d, wanted %d" % [r[0], shootout.winner(), r[1]])


## Enough of them that one bad evening does not count: about one try in five goes in.
func test_level_games_go_to_a_shootout_and_somebody_wins() -> void:
	var tries: int = 0
	var goals: int = 0
	for seed_value: int in 32:
		var sim: MatchSim = match_sim(seed_value, _config(3))
		sim.period = 4
		sim.clock = 0.05
		var inputs: Array[SkaterInput] = []
		inputs.resize(6)
		for i: int in 60 * 60 * 5:
			sim.tick(inputs)
			if sim.phase == MatchSim.Phase.OVER:
				break
		check(sim.phase == MatchSim.Phase.OVER, "never ended")
		check(absi(sim.score[0] - sim.score[1]) == 1, "shootout ended %s" % [sim.score])
		if sim.shootout != null:
			for team: int in 2:
				tries += sim.shootout.tries[team].size()
				goals += sim.shootout.made(team)
	print("      shootout: %d of %d went in" % [goals, tries])
	check(goals > tries * 0.15 and goals < tries * 0.6, "%d of %d" % [goals, tries])


## Two of the same team in the box's queue: whoever is done comes out at once, also when
## the next one only starts now, and he had a rest.
func test_nobody_is_stuck_in_the_box_after_his_time() -> void:
	for size: int in [3, 5]:
		for major: bool in [false, true]:
			var sim: MatchSim = match_sim(1, _config(size))
			for id: int in (2 if size == 3 else 3):
				_give(sim, id, 6.0 + 4.0 * id, major)
			sim._set_faceoff(Vector2.ZERO)
			sim.skaters[0].stamina = 0.0
			_wait(sim, 5.0)
			check(sim.skaters[0].place == SkaterState.Place.BOX and sim.skaters[0].stamina > 0.5, "no rest in the box: %.2f" % sim.skaters[0].stamina)
			_wait(sim, 1.2)
			check(sim.skaters[0].place == SkaterState.Place.ICE, "%d a side: he is still in there" % size)
			check(sim.count_of(0) == size - (1 if size == 3 else 2), "%d a side: %d men" % [size, sim.count_of(0)])


func test_nobody_stays_in_the_box_without_a_penalty() -> void:
	for seed_value: int in [5, 6]:
		var sim: MatchSim = match_sim(seed_value, _config(3))
		var inputs: Array[SkaterInput] = []
		inputs.resize(sim.skaters.size())
		var owed: Array[float] = [0, 0, 0, 0, 0, 0, 0, 0]
		for i: int in 60 * 60 * 9:
			sim.tick(inputs)
			for s: SkaterState in sim.skaters:
				var free: bool = s.place == SkaterState.Place.BOX and sim.phase == MatchSim.Phase.PLAY and sim.solo == null and not sim.ref._owes(s.id)
				owed[s.id] = owed[s.id] + MatchSim.DT if free else 0.0
				# The next man may have the puck on his stick for a while.
				check(owed[s.id] < 6.0, "he sat there for nothing at %d" % sim.tick_count)
