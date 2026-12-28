extends TestCase


func _random_input(input: SkaterInput, rng: RandomNumberGenerator, sim: MatchSim) -> void:
	# Hold each choice for a while, like a person mashing keys.
	if rng.randf() < 0.05:
		input.move = Vector2(rng.randi_range(-1, 1), rng.randi_range(-1, 1)).limit_length()
		# Often go after a loose puck, so picking up and losing it get exercised.
		if sim.puck.carrier == PuckState.NOBODY and rng.randf() < 0.7:
			input.move = sim.skaters[0].pos.direction_to(sim.puck.flat_pos())
	if rng.randf() < 0.03:
		input.sprint = not input.sprint
	if rng.randf() < 0.03:
		input.shoot = not input.shoot
	if rng.randf() < 0.1:
		input.aim = Vector3(rng.randf_range(-15, 15), rng.randf_range(0, 2), rng.randf_range(-32, 32))
	input.call_puck = rng.randf() < 0.004


func _state(sim: MatchSim) -> Array:
	var s: SkaterState = sim.skaters[0]
	return [s.pos, s.vel, s.facing, s.stamina, sim.puck.pos, sim.puck.vel, sim.puck.carrier, sim.score.duplicate()]


func test_ten_minutes_of_random_play() -> void:
	var sim: MatchSim = new_sim(3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var input := SkaterInput.new()
	var counts: Dictionary[StringName, int] = {}
	for i: int in 60 * 60 * 10:
		_random_input(input, rng, sim)
		sim.tick(one(input))
		for e: SimEvent in sim.events:
			counts[e.type] = counts.get(e.type, 0) + 1
		var s: SkaterState = sim.skaters[0]
		check(s.pos.is_finite() and s.vel.is_finite() and is_finite(s.facing) and is_finite(s.stamina),
			"bad skater number at tick %d" % i)
		check(sim.puck.pos.is_finite() and sim.puck.vel.is_finite(), "bad puck number at tick %d" % i)
		check(sim.phase != MatchSim.Phase.PLAY or sim.rink.boards_distance(sim.puck.flat_pos()) < 0.001, "puck out of the rink in play at tick %d" % i)
		check(sim.puck.pos.y >= sim.tuning.puck_half_height - 0.001, "puck under the ice at tick %d" % i)
		check(sim.rink.boards_distance(s.pos) < 0.001, "skater out of the rink at tick %d" % i)
	print("      events: %s, score %s" % [counts, sim.score])
	for type: StringName in [SimEvent.SHOT, SimEvent.PICKUP, SimEvent.PUCK_LOST, SimEvent.BOARDS]:
		check(counts.get(type, 0) > (2 if type == SimEvent.PUCK_LOST else 5), "only %d %s events" % [counts.get(type, 0), type])


func test_same_seed_and_inputs_give_the_same_game() -> void:
	var results: Array[Array] = []
	for run: int in 2:
		var sim: MatchSim = new_sim(11)
		var rng := RandomNumberGenerator.new()
		rng.seed = 12
		var input := SkaterInput.new()
		for i: int in 60 * 60:
			_random_input(input, rng, sim)
			sim.tick(one(input))
		results.append(_state(sim))
	check(results[0] == results[1], "runs differ")


func _with_puck() -> MatchSim:
	var sim: MatchSim = new_sim()
	sim.skaters[0].pos = Vector2(0, -15)
	var input := SkaterInput.new()
	input.call_puck = true
	input.aim = Vector3(0, 0, -27)
	sim.tick(one(input))
	return sim


func _shoot(sim: MatchSim, hold_ticks: int, aim: Vector3) -> SimEvent:
	var input := SkaterInput.new()
	input.aim = aim
	input.shoot = true
	for i: int in hold_ticks:
		sim.tick(one(input))
	input.shoot = false
	# A slap shot leaves once the stick has come down.
	for i: int in 2 + ceili(sim.tuning.slap_swing_time / MatchSim.DT):
		sim.tick(one(input))
		for e: SimEvent in sim.events:
			if e.type == SimEvent.SHOT:
				return e
	return null


func test_tap_is_a_wrist_shot_and_hold_is_a_harder_slap_shot() -> void:
	var aim := Vector3(0.4, 0.6, -27.13)
	var wrist: SimEvent = _shoot(_with_puck(), 4, aim)
	var slap: SimEvent = _shoot(_with_puck(), 60, aim)
	check(wrist != null and wrist.detail == "wrist", "tap was not a wrist shot")
	check(slap != null and slap.detail == "slap", "hold was not a slap shot")
	if wrist != null and slap != null:
		check(wrist.power >= 24.0 and wrist.power <= 32.0, "wrist speed %f" % wrist.power)
		check(slap.power >= 40.0 and slap.power <= 42.1, "slap speed %f" % slap.power)


func test_shooting_an_empty_net_scores_and_play_restarts() -> void:
	var sim: MatchSim = _with_puck()
	_shoot(sim, 4, Vector3(0, 0.5, -27.13))
	for i: int in 60:
		sim.tick(one(SkaterInput.new()))
	check(sim.score == [1, 0], "score %s" % [sim.score])
	for i: int in int(sim.tuning.goal_pause * 60.0):
		sim.tick(one(SkaterInput.new()))
	check(sim.dead_timer == 0.0 and absf(sim.puck.pos.z) < 0.01, "puck did not come back to centre")


func test_holding_the_button_before_getting_the_puck_does_not_shoot() -> void:
	var sim: MatchSim = new_sim()
	var input := SkaterInput.new()
	input.shoot = true
	sim.tick(one(input))
	input.call_puck = true
	sim.tick(one(input))
	input.call_puck = false
	sim.tick(one(input))
	check(sim.skaters[0].windup == 0.0, "wound up from a stale press")


func test_carrying_survives_turns_but_not_the_boards() -> void:
	var sim: MatchSim = _with_puck()
	sim.skaters[0].pos = Vector2(0, 10)
	var input := SkaterInput.new()
	input.call_puck = true
	sim.tick(one(input))
	input.call_puck = false
	input.sprint = true
	for i: int in 60 * 6:
		# Weave up and down the middle.
		var angle: float = float(i) / 25.0
		input.move = Vector2(cos(angle), sin(angle))
		input.aim = Vector3(0, 0, -27)
		sim.tick(one(input))
	check(sim.puck.carrier == 0, "lost the puck just turning")
	# Rested again, so he really does hit them at a sprint.
	sim.skaters[0].stamina = 1.0
	sim.skaters[0].winded = false
	input.move = Vector2(1, 0)
	var lost: bool = false
	for i: int in 60 * 4:
		sim.tick(one(input))
		for e: SimEvent in sim.events:
			lost = lost or e.type == SimEvent.PUCK_LOST
	check(lost, "ramming the boards kept the puck")


func test_skating_over_the_puck_picks_it_up_wherever_you_aim() -> void:
	for aim: Vector3 in [Vector3(0, 0, -27), Vector3(0, 0, 27), Vector3(12, 0, 0), Vector3(-12, 0, 0)]:
		for offset: float in [-0.5, 0.0, 0.5]:
			for sprint: bool in [false, true]:
				var sim: MatchSim = new_sim()
				sim.skaters[0].pos = Vector2(offset, 12)
				var input := SkaterInput.new()
				input.move = Vector2(0, -1)
				input.aim = aim
				input.sprint = sprint
				for i: int in 60 * 2:
					sim.tick(one(input))
				check(sim.puck.carrier == 0, "aim %s offset %.1f sprint %s missed" % [aim, offset, sprint])


## Share of shots at the top corner that score, skating in at cruise speed.
func _corner_rate(distance: float, hold_ticks: int) -> float:
	var goals: int = 0
	for i: int in 200:
		var sim: MatchSim = new_sim(i)
		var s: SkaterState = sim.skaters[0]
		# He skates in while he winds up, and lets go at the distance.
		var slap: bool = hold_ticks * MatchSim.DT > sim.tuning.slap_hold_time
		var run_up: float = hold_ticks * MatchSim.DT + (sim.tuning.slap_swing_time if slap else 0.0)
		s.pos = Vector2(-3, -sim.rink.goal_line_z() + distance + run_up * sim.tuning.cruise_speed * (sim.tuning.windup_speed_factor if slap else 1.0))
		s.vel = Vector2(0, -sim.tuning.cruise_speed)
		var input := SkaterInput.new()
		input.move = Vector2(0, -1)
		input.aim = Vector3(0.6, 0.9, -sim.rink.goal_line_z())
		input.call_puck = true
		sim.tick(one(input))
		input.call_puck = false
		input.shoot = true
		for k: int in hold_ticks:
			sim.tick(one(input))
		input.shoot = false
		for k: int in 90:
			sim.tick(one(input))
			if sim.score[0] > 0:
				goals += 1
				break
	return goals / 200.0


func test_accuracy_drops_with_distance_and_slap_shots_are_wilder() -> void:
	var wrist_near: float = _corner_rate(9.0, 4)
	var wrist_far: float = _corner_rate(20.0, 4)
	var slap_far: float = _corner_rate(20.0, 45)
	print("      corner goals on an empty net: wrist 9 m %.2f, wrist 20 m %.2f, slap from 20 m %.2f" % [
		wrist_near, wrist_far, slap_far])
	check(wrist_near > 0.95, "close wrist shots miss an empty net")
	check(wrist_far > 0.6 and wrist_far < wrist_near, "far wrist rate %f" % wrist_far)
	check(slap_far > 0.35 and slap_far < wrist_far, "far slap rate %f" % slap_far)
