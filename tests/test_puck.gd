extends TestCase


## Fires a shot and returns what decided it: a goal, iron, boards or glass.
## Netting does not decide anything, so a puck that brushes it plays on.
func _shoot(physics: PuckPhysics, from: Vector3, target: Vector3, speed: float, t: SimTuning) -> StringName:
	var p := PuckState.new()
	p.pos = from
	var flat := Vector2(target.x - from.x, target.z - from.z)
	var loft: float = Shooting.loft_for(flat.length(), target.y - from.y, speed, t)
	var dir: Vector2 = flat.normalized() * cos(loft) * speed
	p.vel = Vector3(dir.x, sin(loft) * speed, dir.y)
	for i: int in 240:
		physics.move(p, MatchSim.DT, i)
		if physics.goal_end != 0:
			return SimEvent.GOAL
		for hit: SimEvent in physics.hits:
			if hit.type != SimEvent.NET:
				return hit.type
	return &"nothing"


func test_fast_shots_at_the_net_always_go_in_or_hit_iron() -> void:
	var t: SimTuning = tuning()
	var r: RinkSpec = rink()
	var physics := PuckPhysics.new(r, t)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var goals: int = 0
	var posts: int = 0
	for i: int in 3000:
		var end: float = -1.0 if i % 2 == 0 else 1.0
		var from := Vector3(rng.randf_range(-9, 9), t.puck_half_height, end * rng.randf_range(4, 25))
		# Anywhere across the opening, including right on the iron.
		var target := Vector3(
			rng.randf_range(-r.net_width * 0.5, r.net_width * 0.5),
			rng.randf_range(t.puck_half_height, r.net_height),
			end * r.goal_line_z())
		var first: StringName = _shoot(physics, from, target, rng.randf_range(25, 80), t)
		if first == SimEvent.GOAL:
			goals += 1
		elif first == SimEvent.POST:
			posts += 1
		else:
			check(false, "shot from %s at %s gave %s" % [from, target, first])
	check(goals > 1500 and posts > 50, "goals %d, posts %d" % [goals, posts])


func test_shots_outside_the_net_never_score() -> void:
	var t: SimTuning = tuning()
	var r: RinkSpec = rink()
	var physics := PuckPhysics.new(r, t)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var gap: float = r.post_radius * 2.0 + t.puck_radius * 2.0
	for i: int in 1500:
		var from := Vector3(rng.randf_range(-9, 9), t.puck_half_height, -rng.randf_range(4, 25))
		var target := Vector3(0, 0, -r.goal_line_z())
		if i % 2 == 0:
			target.x = (r.net_width * 0.5 + gap + rng.randf_range(0, 2)) * (1.0 if i % 4 == 0 else -1.0)
			target.y = rng.randf_range(t.puck_half_height, 1.0)
		else:
			target.x = rng.randf_range(-0.9, 0.9)
			target.y = r.net_height + gap + rng.randf_range(0, 1)
		var result: StringName = _shoot(physics, from, target, rng.randf_range(25, 80), t)
		check(result != SimEvent.GOAL, "wide shot scored: %s at %s" % [from, target])


func test_puck_cannot_enter_through_the_netting() -> void:
	var t: SimTuning = tuning()
	var r: RinkSpec = rink()
	var physics := PuckPhysics.new(r, t)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i: int in 3000:
		# From behind or beside the net, straight at its middle.
		var p := PuckState.new()
		var angle: float = rng.randf_range(0.05, PI - 0.05)
		var middle := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.05, 1.0), r.goal_line_z() + 0.5)
		p.pos = middle + Vector3(cos(angle) * 2.5, 0.0, sin(angle) * 2.5)
		p.pos.y = t.puck_half_height if i % 2 == 0 else rng.randf_range(0.1, 3.0)
		p.vel = (middle - p.pos).normalized() * rng.randf_range(5, 80)
		for k: int in 12:
			physics.move(p, MatchSim.DT, k)
			check(physics.goal_end == 0, "went in through the netting, try %d" % i)


func test_puck_slides_far_then_stops() -> void:
	var t: SimTuning = tuning()
	var physics := PuckPhysics.new(rink(), t)
	var p := PuckState.new()
	p.pos = Vector3(0, t.puck_half_height, 25)
	p.vel = Vector3(0, 0, -10)
	for i: int in 60 * 30:
		physics.move(p, MatchSim.DT, i)
	check(p.pos.z < 8.0, "a 10 m/s puck only reached z %f" % p.pos.z)
	check(p.vel.length() == 0.0, "still moving after 30 s")


## Share of its speed a puck keeps when it hits the side boards this squarely.
func _kept(degrees: float) -> float:
	var t: SimTuning = tuning()
	var physics := PuckPhysics.new(rink(), t)
	var p := PuckState.new()
	p.pos = Vector3(rink().half_width() - 0.3, t.puck_half_height, 0)
	p.vel = Vector3(sin(deg_to_rad(degrees)), 0, -cos(deg_to_rad(degrees))) * 20.0
	for i: int in 60:
		var before: float = p.vel.length()
		physics.move(p, MatchSim.DT, i)
		if not physics.hits.is_empty():
			return p.vel.length() / before
	return -1.0


func test_boards_take_half_the_speed() -> void:
	for degrees: float in [90.0, 65.0, 45.0]:
		var kept: float = _kept(degrees)
		print("      hits at %.0f degrees, keeps %.2f" % [degrees, kept])
		check(kept > 0.38 and kept < 0.6, "kept %.2f at %.0f degrees" % [kept, degrees])
	var brush: float = _kept(10.0)
	print("      brushes them at 10 degrees, keeps %.2f" % brush)
	check(brush > 0.85, "a rim died on the boards: %.2f" % brush)


func test_a_loose_puck_dies_out() -> void:
	var t: SimTuning = tuning()
	var physics := PuckPhysics.new(rink(), t)
	for speed: float in [6.0, 12.0]:
		var p := PuckState.new()
		p.pos = Vector3(0, t.puck_half_height, 26)
		p.vel = Vector3(0, 0, -speed)
		var ticks: int = 0
		while p.vel.length() > 0.0 and ticks < 1200:
			physics.move(p, MatchSim.DT, ticks)
			ticks += 1
		var went: float = 26.0 - p.pos.z
		print("      %.0f m/s stops in %.1f s after %.1f m" % [speed, ticks / 60.0, went])
		check(ticks < 400, "%.0f m/s still going after %.1f s" % [speed, ticks / 60.0])
		var told: float = PuckPhysics.slide_distance(speed, 60.0, t)
		check(absf(told - went) < 0.5, "computer players expect %.1f m, it went %.1f" % [told, went])


func test_board_bounce_mirrors_the_angle() -> void:
	var t: SimTuning = tuning()
	var physics := PuckPhysics.new(rink(), t)
	var p := PuckState.new()
	p.pos = Vector3(8, t.puck_half_height, 0)
	p.vel = Vector3(15, 0, -15)
	for i: int in 30:
		physics.move(p, MatchSim.DT, i)
	check(p.vel.x < -5.0 and p.vel.z < -5.0, "bounced to %s" % p.vel)


func test_a_body_cannot_squeeze_the_puck_through_the_netting() -> void:
	var t: SimTuning = tuning()
	var r: RinkSpec = rink()
	var physics := PuckPhysics.new(r, t)
	var rng := RandomNumberGenerator.new()
	rng.seed = 10
	for i: int in 1500:
		# Puck resting against the back or side, skater pushing into it.
		var p := PuckState.new()
		var back: bool = i % 2 == 0
		var side: float = 1.0 if i % 4 < 2 else -1.0
		p.pos = Vector3(rng.randf_range(-0.8, 0.8), t.puck_half_height, r.goal_line_z() + r.net_depth + 0.07)
		var push := Vector2(0, -1)
		if not back:
			p.pos = Vector3((r.net_width * 0.5 + 0.12) * side, t.puck_half_height, r.goal_line_z() + rng.randf_range(0.2, 0.9))
			push = Vector2(-side, 0)
		var s := SkaterState.new()
		s.pos = p.flat_pos() - push.rotated(rng.randf_range(-0.6, 0.6)) * rng.randf_range(0.5, 0.8)
		s.vel = push * rng.randf_range(1.0, 10.0)
		for k: int in 12:
			s.pos += s.vel * MatchSim.DT
			physics.move(p, MatchSim.DT, k, [s] as Array[SkaterState])
			check(physics.goal_end == 0, "squeezed in, try %d" % i)


## Skates at the right-hand boards this many degrees off going along them, stick
## aimed somewhere. True if he still has the puck after.
func _keeps_it_at_the_boards(degrees: float, sprint: bool, aim_at: Vector2) -> bool:
	var sim: MatchSim = new_sim()
	var s: SkaterState = sim.skaters[0]
	var way := Vector2(sin(deg_to_rad(degrees)), -cos(deg_to_rad(degrees)))
	s.pos = Vector2(sim.rink.half_width() - (5.0 if degrees > 10.0 else 1.2), 8)
	s.facing = way.angle()
	s.vel = way * 7.5
	var input := SkaterInput.new()
	input.move = way
	input.sprint = sprint
	input.call_puck = true
	for i: int in 90:
		input.aim = Vector3(s.pos.x + aim_at.x, 0, s.pos.y + aim_at.y)
		sim.tick(one(input))
		input.call_puck = false
		for e: SimEvent in sim.events:
			if e.type == SimEvent.PUCK_LOST:
				return false
	return true


func test_only_a_sprint_straight_into_the_boards_loses_the_puck() -> void:
	for degrees: float in [5.0, 25.0, 45.0, 90.0]:
		for aim_at: Vector2 in [Vector2(0, -6), Vector2(-6, -3), Vector2(6, -3), Vector2(6, 3)]:
			check(_keeps_it_at_the_boards(degrees, false, aim_at), "lost it at %d degrees aiming %s" % [degrees, aim_at])
			if degrees < 50.0:
				check(_keeps_it_at_the_boards(degrees, true, aim_at), "lost it sprinting at %d degrees aiming %s" % [degrees, aim_at])
	check(not _keeps_it_at_the_boards(90.0, true, Vector2(6, 0)), "a full sprint into the boards should cost him the puck")


func test_the_puck_stays_with_him_round_the_net() -> void:
	for gap: float in [0.5, 0.7, 0.9, 1.2, 1.6]:
		for aim_at: Vector2 in [Vector2(6, 0), Vector2(3, 6), Vector2(3, -6)]:
			var sim: MatchSim = new_sim()
			var s: SkaterState = sim.skaters[0]
			s.pos = Vector2(-5, -(sim.rink.goal_line_z() + sim.rink.net_depth + gap))
			s.facing = 0.0
			s.vel = Vector2(7.5, 0)
			var input := SkaterInput.new()
			input.move = Vector2(1, 0)
			input.call_puck = true
			for i: int in 70:
				input.aim = Vector3(s.pos.x + aim_at.x, 0, s.pos.y + aim_at.y)
				sim.tick(one(input))
				input.call_puck = false
				for e: SimEvent in sim.events:
					check(e.type != SimEvent.PUCK_LOST, "lost it %.1f m behind the net aiming %s" % [gap, aim_at])
