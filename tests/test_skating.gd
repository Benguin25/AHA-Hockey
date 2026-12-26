extends TestCase


func _skate(sim: MatchSim, input: SkaterInput, seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		sim.tick(one(input))


func _lone_sim() -> MatchSim:
	var sim: MatchSim = new_sim()
	sim.skaters[0].pos = Vector2(5, 24)
	sim.skaters[0].facing = -PI * 0.5
	return sim


func test_reaches_cruise_and_sprint_speed() -> void:
	var sim: MatchSim = _lone_sim()
	var input := SkaterInput.new()
	input.move = Vector2(0, -1)
	_skate(sim, input, 2.0)
	check(absf(sim.skaters[0].vel.length() - sim.tuning.cruise_speed) < 0.2, "cruise %f" % sim.skaters[0].vel.length())
	input.sprint = true
	_skate(sim, input, 1.5)
	check(sim.skaters[0].vel.length() > sim.tuning.sprint_speed - 0.4, "sprint %f" % sim.skaters[0].vel.length())


func test_top_speed_turns_are_wider() -> void:
	var widths: Array[float] = []
	for speed: float in [3.0, 11.0]:
		var sim: MatchSim = _lone_sim()
		var s: SkaterState = sim.skaters[0]
		s.pos = Vector2(-5, 5)
		s.vel = Vector2(0, -speed)
		var input := SkaterInput.new()
		input.move = Vector2(1, 0)
		input.sprint = speed > 9.0
		var start: float = s.pos.y
		_skate(sim, input, 0.8)
		widths.append(start - s.pos.y)
	check(widths[1] > widths[0] * 2.0, "turn widths %s" % [widths])


func test_hard_stop_is_quick_and_gliding_is_not() -> void:
	var sim: MatchSim = _lone_sim()
	var s: SkaterState = sim.skaters[0]
	s.vel = Vector2(0, -10)
	var input := SkaterInput.new()
	_skate(sim, input, 0.5)
	check(s.vel.length() > 8.5, "gliding lost too much: %f" % s.vel.length())
	s.vel = Vector2(0, -10)
	input.move = Vector2(0, 1)
	var ticks: int = 0
	while s.vel.y < 0.0 and ticks < 200:
		sim.tick(one(input))
		ticks += 1
	check(ticks > 15 and ticks < 50, "hard stop took %d ticks" % ticks)


func test_stamina_runs_out_and_comes_back() -> void:
	var sim: MatchSim = _lone_sim()
	var s: SkaterState = sim.skaters[0]
	var input := SkaterInput.new()
	input.move = Vector2(0.0, -1)
	input.sprint = true
	_skate(sim, input, sim.tuning.stamina_seconds + 0.1)
	check(s.winded and not s.sprinting, "should be winded")
	input.sprint = false
	_skate(sim, input, sim.tuning.stamina_refill_seconds + 0.1)
	check(s.stamina == 1.0 and not s.winded, "should be fresh")


func test_a_retreating_defender_faces_the_puck_unless_sprinting() -> void:
	for sprint: bool in [false, true]:
		var t: SimTuning = tuning()
		var s := SkaterState.new()
		s.defending = true
		s.facing = -PI * 0.5
		var puck := PuckState.new()
		puck.pos = Vector3(0, 0, -12)
		var input := SkaterInput.new()
		input.move = Vector2(0, 1)
		input.sprint = sprint
		for i: int in 90:
			Skating.step(s, input, puck, t, MatchSim.DT)
		var faces_puck: bool = s.facing_dir().dot(puck.flat_pos() - s.pos) > 0.0
		check(faces_puck != sprint, "sprint %s, faces puck %s" % [sprint, faces_puck])
		check(s.vel.y > 6.0, "retreat speed %f" % s.vel.y)
