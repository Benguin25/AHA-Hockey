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


## A hard pass up the ice to a man with his back to it, for him or for somebody further on.
func test_a_pass_from_behind_ends_up_on_his_stick() -> void:
	for target: int in [1, 2]:
		var caught: int = 0
		for i: int in 40:
			var sim: MatchSim = match_sim(i)
			sim.phase = MatchSim.Phase.PLAY
			for s: SkaterState in sim.skaters:
				s.pos = Vector2(-10 + s.id * 4, 24)
				s.vel = Vector2.ZERO
			sim.skaters[1].pos = Vector2(0, 0)
			sim.skaters[1].facing = -PI * 0.5
			sim.skaters[2].pos = Vector2(0, -12)
			sim.puck.carrier = PuckState.NOBODY
			sim.puck.pos = Vector3(0, sim.tuning.puck_half_height, 7)
			sim.puck.vel = Vector3(0, 0, -sim.tuning.pass_speed_max)
			sim.puck.pass_from = 0
			sim.puck.pass_team = 0
			sim.puck.pass_target = target
			var inputs: Array[SkaterInput] = _blank(sim)
			inputs[1].aim = Vector3(0, 0, -10)
			for t: int in 40:
				sim.tick(inputs)
				for e: SimEvent in sim.events:
					check(e.type != SimEvent.BODY or e.skater != 1, "for %d: it hit his skates" % target)
				if sim.puck.carrier == 1:
					# He has to get it from his skates to the blade too.
					for later: int in 20:
						sim.tick(inputs)
					caught += int(sim.puck.carrier == 1)
					break
		check(caught >= 36, "for %d: he took %d of 40" % [target, caught])


## That is what it is for: a man in the lane gets a flat pass, and a saucer goes over him.
func test_a_saucer_goes_over_a_man_in_the_way() -> void:
	var arrived: Array[int] = [0, 0]
	for i: int in 40:
		for which: int in 2:
			var sim: MatchSim = match_sim(i)
			sim.phase = MatchSim.Phase.PLAY
			for s: SkaterState in sim.skaters:
				s.pos = Vector2(-10 + s.id * 4, 24)
				s.vel = Vector2.ZERO
			sim.skaters[0].pos = Vector2(-6, 0)
			sim.skaters[0].facing = 0.0
			sim.skaters[1].pos = Vector2(6, 0)
			sim.skaters[1].facing = PI
			sim.skaters[3].pos = Vector2(0.0, 0.0)
			sim.skaters[3].facing = PI
			sim.puck.carrier = 0
			var blade: Vector2 = Skating.blade(sim.skaters[0], sim.tuning)
			sim.puck.pos = Vector3(blade.x, sim.tuning.puck_half_height, blade.y)
			var inputs: Array[SkaterInput] = _blank(sim)
			inputs[0].aim = Vector3(6, 0, 0)
			inputs[1].aim = Vector3(-6, 0, 0)
			for t: int in 60:
				inputs[0].saucer = which == 1 and t < 4
				inputs[0].pass_puck = which == 0 and t < 4
				sim.tick(inputs)
				if sim.events.any(func(e: SimEvent) -> bool: return e.type == SimEvent.PASS_DONE and e.other == 1):
					arrived[which] += 1
	print("      past a man: %d of 40 flat, %d of 40 saucers" % arrived)
	check(arrived[1] >= 36 and arrived[1] > arrived[0] + 10, "flat and saucer %s" % [arrived])


## Nothing leaves the stick until he lets go, and the longer he holds the faster it is.
func test_a_saucer_goes_when_he_lets_go() -> void:
	var speeds: Array[float] = []
	for held: int in [1, 40]:
		var sim: MatchSim = _practice()
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[0].call_puck = true
		inputs[0].aim = Vector3(4, 0, 0)
		sim.tick(inputs)
		inputs[0].call_puck = false
		for i: int in 30:
			sim.tick(inputs)
		inputs[0].saucer = true
		for i: int in held:
			sim.tick(inputs)
			check(sim.puck.carrier == 0, "it left while he held it")
		inputs[0].saucer = false
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.PASS:
				check(e.detail == "saucer" and sim.puck.vel.y > 0.0, "it should fly")
				speeds.append(e.power)
	check(speeds.size() == 2 and speeds[1] > speeds[0] + 3.0, "speeds %s" % [speeds])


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


## Skater 1 taps a button and lets go just before the pass reaches him.
func _tap_early(use_pass: bool) -> Dictionary[StringName, int]:
	var sim: MatchSim = _practice()
	var line: float = -sim.rink.goal_line_z()
	sim.skaters[0].pos = Vector2(-6, line + 7)
	sim.skaters[1].pos = Vector2(6, line + 7)
	sim.skaters[2].pos = Vector2(0, 0)
	for s: SkaterState in sim.skaters:
		s.facing = -PI * 0.5
	var inputs: Array[SkaterInput] = _blank(sim)
	inputs[0].call_puck = true
	inputs[0].aim = Vector3(6, 0, line + 7)
	inputs[1].aim = Vector3(0, 0, 0) if use_pass else Vector3(0.6, 0.8, line)
	sim.tick(inputs)
	inputs[0].call_puck = false
	inputs[0].pass_puck = true
	sim.tick(inputs)
	inputs[0].pass_puck = false
	var seen: Dictionary[StringName, int] = {}
	for i: int in 90:
		var near: bool = sim.puck.carrier < 0 and sim.puck.flat_pos().distance_to(sim.skaters[1].pos) < 4.5
		var tap: bool = near and sim.puck.pass_target == 1 and not seen.has(&"tapped")
		inputs[1].shoot = tap and not use_pass
		inputs[1].pass_puck = tap and use_pass
		if tap:
			seen[&"tapped"] = i
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			if e.skater == 1:
				seen[e.type] = i
	return seen


func test_tapping_shoot_early_is_still_a_one_timer() -> void:
	check(_tap_early(false).has(SimEvent.SHOT), "early shot press was lost")


func test_tapping_pass_early_is_a_one_touch_pass() -> void:
	var seen: Dictionary[StringName, int] = _tap_early(true)
	check(seen.has(SimEvent.PASS), "early pass press was lost")
	check(seen.get(SimEvent.PASS, 99) - seen.get(SimEvent.PICKUP, 0) <= 2, "one-touch pass was slow: %s" % seen)


## The man with the puck gets time to look up before the nearest defender goes at him.
func test_a_defender_gives_you_room_first_and_then_attacks() -> void:
	var sim: MatchSim = match_sim(3)
	var places := PackedVector2Array([Vector2(0, 2), Vector2(-9, 4), Vector2(9, 4), Vector2(0, -4), Vector2(-6, -9), Vector2(6, -9)])
	sim.arrange(places, 0)
	var inputs: Array[SkaterInput] = []
	inputs.resize(6)
	inputs[0] = SkaterInput.new()
	var closest_early: float = INF
	var closest: float = INF
	for i: int in 240:
		sim.tick(inputs)
		var gap: float = sim.skaters[3].pos.distance_to(sim.skaters[0].pos)
		closest = minf(closest, gap)
		if i < int(sim.levels[1].patience * 45.0):
			closest_early = minf(closest_early, gap)
	check(closest_early > 2.0, "he was on you at once, %.1f m away" % closest_early)
	check(closest < 1.8, "he never came, %.1f m away" % closest)


func test_the_last_man_joins_the_attack_in_their_zone() -> void:
	var sim: MatchSim = match_sim(5)
	var places := PackedVector2Array([Vector2(8, -22), Vector2(-5, -20), Vector2(0, 0), Vector2(3, -24), Vector2(-3, -22), Vector2(0, -16)])
	sim.arrange(places, 0)
	var inputs: Array[SkaterInput] = []
	inputs.resize(6)
	inputs[0] = SkaterInput.new()
	inputs[0].protect = true
	var highest: float = 0.0
	for i: int in 180:
		sim.tick(inputs)
		highest = minf(highest, maxf(sim.skaters[1].pos.y, sim.skaters[2].pos.y))
	check(highest < -sim.rink.blue_line_z() - 1.0, "the point man stayed at %.1f" % highest)


## A shout is answered at once with the way clear, and not into somebody's stick.
func test_a_call_is_answered_if_the_lane_is_open() -> void:
	for blocked: bool in [false, true]:
		var sim: MatchSim = match_sim(4)
		sim.phase = MatchSim.Phase.PLAY
		var spots: Array[Vector2] = [Vector2(0, 5), Vector2(8, 0), Vector2(-10, 12), Vector2(3.9, 2.8) if blocked else Vector2(-9, -20), Vector2(-6, -22), Vector2(6, -24)]
		for s: SkaterState in sim.active:
			s.pos = spots[s.id]
			s.vel = Vector2.ZERO
		sim._give_puck(sim.skaters[0])
		var inputs: Array[SkaterInput] = []
		inputs.resize(sim.skaters.size())
		inputs[1] = SkaterInput.new()
		for id: int in range(3, 6):
			inputs[id] = SkaterInput.new()
		var passed: float = -1.0
		for i: int in 60:
			inputs[1].want_puck = i == 12
			if blocked:
				# He stays in the way, whatever the man with the puck does.
				sim.skaters[3].pos = sim.skaters[0].pos.lerp(sim.skaters[1].pos, 0.5)
			sim.tick(inputs)
			for e: SimEvent in sim.events:
				if e.type == SimEvent.PASS and e.other == 1 and passed < 0.0 and i >= 12:
					passed = (i - 12) / 60.0
			if blocked and i > 40:
				break
		print("      blocked %s: passed after %.2f s" % [blocked, passed])
		if not blocked:
			check(passed >= 0.0 and passed < 0.5, "he took %.2f s" % passed)
		else:
			check(passed < 0.0, "straight into him")


## Standing with his back to it, the pass still finds his stick.
func test_a_pass_to_a_man_with_his_back_turned() -> void:
	var got: int = 0
	for seed_value: int in 20:
		var sim: MatchSim = practice_sim(seed_value + 1)
		sim.phase = MatchSim.Phase.PLAY
		var from: SkaterState = sim.skaters[0]
		var to: SkaterState = sim.skaters[1]
		sim.skaters[2].pos = Vector2(0, 15)
		from.pos = Vector2(5.5, 5.0)
		to.pos = Vector2(-3.5, 5.0)
		to.facing = from.facing + PI
		for i: int in 360:
			if to.facing_dir().dot(Vector2.LEFT) < 0.999:
				to.facing += TAU / 360.0
		sim._give_puck(from)
		var inputs: Array[SkaterInput] = []
		for s: SkaterState in sim.skaters:
			inputs.append(SkaterInput.new())
		for i: int in 90:
			inputs[0].aim = Vector3(to.pos.x, 0.0, to.pos.y)
			inputs[0].pass_puck = i in [1, 2, 3]
			sim.tick(inputs)
			for e: SimEvent in sim.events:
				got += int(e.type in [SimEvent.PASS_DONE])
	print("      back turned: %d of 20" % got)
	check(got >= 13, "only %d of 20 got there" % got)
