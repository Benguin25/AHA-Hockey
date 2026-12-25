extends TestCase


func _practice(seed_value: int = 1) -> MatchSim:
	return practice_sim(seed_value)


func _blank(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for i: int in sim.skaters.size():
		inputs.append(SkaterInput.new())
	return inputs


## Skater 0 passes to skater 1 across the ice. Returns what happened.
func _pass_across(sim: MatchSim, saucer: bool, hold_shot: bool) -> Dictionary[StringName, SimEvent]:
	var line: float = -sim.rink.goal_line_z()
	sim.skaters[0].pos = Vector2(-5, line + 7)
	sim.skaters[1].pos = Vector2(5, line + 6)
	sim.skaters[2].pos = Vector2(0, 10)
	for s: SkaterState in sim.skaters:
		s.facing = -PI * 0.5
	var inputs: Array[SkaterInput] = _blank(sim)
	inputs[0].call_puck = true
	inputs[0].aim = Vector3(4, 0, line + 6)
	inputs[1].aim = Vector3(0.6, 0.8, line)
	sim.tick(inputs)
	inputs[0].call_puck = false
	for i: int in 30:
		sim.tick(inputs)
	inputs[1].shoot = hold_shot
	inputs[0].saucer = saucer
	inputs[0].pass_puck = not saucer
	var seen: Dictionary[StringName, SimEvent] = {}
	for i: int in 90:
		sim.tick(inputs)
		inputs[0].saucer = false
		inputs[0].pass_puck = false
		for e: SimEvent in sim.events:
			if not seen.has(e.type):
				seen[e.type] = e
	return seen


func test_pass_and_saucer_reach_the_teammate() -> void:
	for saucer: bool in [false, true]:
		var done: int = 0
		for i: int in 40:
			var seen: Dictionary[StringName, SimEvent] = _pass_across(_practice(i), saucer, false)
			if seen.has(SimEvent.PASS_DONE) and seen[SimEvent.PASS_DONE].other == 1:
				done += 1
		check(done >= 38, "saucer %s: %d of 40 arrived" % [saucer, done])


func test_holding_shoot_as_the_pass_arrives_is_a_one_timer() -> void:
	var seen: Dictionary[StringName, SimEvent] = _pass_across(_practice(), false, true)
	check(seen.has(SimEvent.SHOT) and seen[SimEvent.SHOT].detail == "one_timer", "no one-timer")


func test_control_follows_the_puck() -> void:
	var sim: MatchSim = _practice()
	var seat := HumanSeat.new(0, 0)
	var inputs: Array[SkaterInput] = _blank(sim)
	inputs[0].call_puck = true
	inputs[0].aim = Vector3(sim.skaters[1].pos.x, 0, sim.skaters[1].pos.y)
	sim.tick(inputs)
	inputs[0].call_puck = false
	inputs[0].pass_puck = true
	sim.tick(inputs)
	inputs[0].pass_puck = false
	sim.tick(inputs)
	seat.follow_play(sim)
	check(seat.skater == 1, "controlling %d after passing to 1" % seat.skater)


func test_deke_swings_the_puck_aside() -> void:
	var sim: MatchSim = _practice()
	sim.skaters[0].pos = Vector2(0, 10)
	sim.skaters[0].facing = -PI * 0.5
	var inputs: Array[SkaterInput] = _blank(sim)
	inputs[0].call_puck = true
	inputs[0].aim = Vector3(0, 0, -27)
	sim.tick(inputs)
	inputs[0].call_puck = false
	for i: int in 20:
		sim.tick(inputs)
	var before: float = sim.puck.pos.x - sim.skaters[0].pos.x
	inputs[0].deke = true
	inputs[0].move = Vector2(-1, 0)
	var furthest: float = 0.0
	for i: int in 18:
		sim.tick(inputs)
		furthest = maxf(furthest, absf(sim.puck.pos.x - sim.skaters[0].pos.x - before))
	check(furthest > 0.7, "puck only moved %f" % furthest)
	check(sim.puck.carrier == 0, "lost the puck deking")


func test_ai_teammates_spread_out_and_get_open() -> void:
	var sim: MatchSim = _practice()
	var inputs: Array[SkaterInput] = [SkaterInput.new(), null, null]
	inputs[0].call_puck = true
	inputs[0].aim = Vector3(0, 0, -27)
	sim.tick(inputs)
	inputs[0].call_puck = false
	inputs[0].move = Vector2(0, -0.5)
	for i: int in 60 * 4:
		sim.tick(inputs)
	var a: Vector2 = sim.skaters[0].pos
	var b: Vector2 = sim.skaters[1].pos
	var c: Vector2 = sim.skaters[2].pos
	check(minf(a.distance_to(b), minf(b.distance_to(c), a.distance_to(c))) > 3.5, "bunched up: %s %s %s" % [a, b, c])
