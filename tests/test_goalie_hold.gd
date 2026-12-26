extends TestCase
## What a goalie does with the puck in his glove.


func _blank(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		inputs.append(SkaterInput.new())
	return inputs


## Goalie 0 has just caught it with a mate open up the ice and nobody near.
func _held(seed_value: int = 1) -> MatchSim:
	var sim: MatchSim = match_sim(seed_value)
	sim.arrange(PackedVector2Array([Vector2(-6, 12), Vector2(6, 5), Vector2(0, 0), Vector2(-3, -15), Vector2(3, -15), Vector2(0, -18)]), PuckState.NOBODY)
	sim.tuning.goalie_bad_pass_chance = 0.0
	sim.events.clear()
	GoalieHold.start(sim, sim.goalies[0])
	return sim


func test_he_covers_it_after_three_seconds() -> void:
	var sim: MatchSim = _held()
	var inputs: Array[SkaterInput] = _blank(sim)
	var ticks: int = 0
	while sim.phase == MatchSim.Phase.PLAY and ticks < 600:
		sim.tick(inputs)
		ticks += 1
	check(absf(ticks / 60.0 - sim.tuning.goalie_hold_time) < 0.1, "covered after %.2f s" % (ticks / 60.0))
	check(sim.events.any(func(e: SimEvent) -> bool: return e.type == SimEvent.FREEZE), "no whistle for it")


func test_a_press_from_any_teammate_passes_to_the_man_aimed_at() -> void:
	for presser: int in 3:
		var sim: MatchSim = _held()
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[presser].aim = Vector3(-6, 0, 12)
		sim.tick(inputs)
		inputs[presser].pass_puck = true
		for i: int in 12:
			sim.tick(inputs)
		check(sim.held_by == 0, "he passed before the button was let go")
		inputs[presser].pass_puck = false
		sim.tick(inputs)
		check(sim.held_by == -1 and sim.puck.pass_target == 0, "passed to %d" % sim.puck.pass_target)
		var done: bool = false
		for i: int in 120:
			sim.tick(inputs)
			done = done or sim.puck.carrier == 0
		check(done, "the pass never got there")


func test_the_other_team_cannot_pass_it_for_him() -> void:
	var sim: MatchSim = _held()
	var inputs: Array[SkaterInput] = _blank(sim)
	for i: int in 60:
		inputs[4].pass_puck = i % 10 < 5
		sim.tick(inputs)
	check(sim.held_by == 0, "an opponent made him pass")


func test_the_computer_passes_to_an_open_man_and_covers_under_pressure() -> void:
	var none: Array[SkaterInput] = []
	none.resize(6)
	var passed: int = 0
	var covered: int = 0
	for i: int in 20:
		var sim: MatchSim = _held(i)
		while sim.held_by == 0 and sim.phase == MatchSim.Phase.PLAY:
			sim.tick(none)
		passed += int(sim.phase == MatchSim.Phase.PLAY)
		sim = _held(i)
		sim.skaters[3].pos = sim.goalies[0].pos + Vector2(0.8, -1.2)
		var crash: Array[SkaterInput] = none.duplicate()
		crash[3] = SkaterInput.new()
		while sim.held_by == 0 and sim.phase == MatchSim.Phase.PLAY:
			sim.tick(crash)
		covered += int(sim.phase == MatchSim.Phase.DEAD)
	check(passed >= 18, "passed %d of 20" % passed)
	check(covered >= 18, "covered %d of 20" % covered)


## Every pass he can be asked for leaves the net alone.
func test_he_never_throws_it_into_his_own_net() -> void:
	for i: int in 48:
		var sim: MatchSim = _held(i)
		sim.tuning.goalie_bad_pass_chance = 1.0 if i % 2 == 0 else 0.0
		var at: Vector2 = sim.goalies[0].pos + Vector2.from_angle(TAU * i / 48.0) * 8.0
		var inputs: Array[SkaterInput] = _blank(sim)
		for s: SkaterState in sim.skaters:
			s.pos = Vector2(-10.0 + s.id, -20.0)
		inputs[0].aim = Vector3(at.x, 0, at.y)
		inputs[0].pass_puck = true
		sim.tick(inputs)
		inputs[0].pass_puck = false
		for k: int in 60:
			sim.tick(inputs)
		check(sim.score[1] == 0, "own goal aiming at %d degrees" % (i * 360 / 48))


func test_a_poke_at_his_glove_rarely_works() -> void:
	var stolen: int = 0
	for i: int in 400:
		var sim: MatchSim = _held(i)
		var inputs: Array[SkaterInput] = _blank(sim)
		sim.skaters[3].pos = sim.goalies[0].pos + Vector2(0, -1.2)
		inputs[3].deke = true
		sim.tick(inputs)
		stolen += int(sim.held_by == -1)
	check(stolen > 2 and stolen < 40, "%d of 400 pokes worked" % stolen)
