extends TestCase
## Moves run into each other: nothing jumps when one cuts into another, a slap
## shot swings before the puck goes, a hitter pays for his hit, and a man climbs
## back over the boards without ending up inside them.


## The blade swings one way, and then a move wants it somewhere else entirely.
func test_a_new_move_never_makes_a_part_jump() -> void:
	var glide := PoseGlide.new()
	var last := Vector3.ZERO
	var most: float = 0.0
	var at := Vector3.ZERO
	for i: int in 90:
		var pose := SkaterPose.new()
		pose.tip = Vector3(-0.5 + i * 0.02, 0.4, -1.0) if i < 30 else Vector3(0.9, 1.5, 0.6)
		if i == 30:
			glide.stir(0.12)
		glide.settle(pose, MatchSim.DT)
		if i > 0:
			most = maxf(most, pose.tip.distance_to(last))
		last = pose.tip
		at = pose.tip
	print("      the blade moved %.2f m at most in one frame, the change is 1.9 m" % most)
	check(most < 0.6, "it jumped %.2f m" % most)
	check(at.distance_to(Vector3(0.9, 1.5, 0.6)) < 0.001, "it never got there: %s" % at)


func test_a_slap_shot_swings_before_the_puck_goes() -> void:
	var sim: MatchSim = new_sim()
	var s: SkaterState = sim.skaters[0]
	s.pos = Vector2(0, -10)
	s.facing = -PI * 0.5
	sim._give_puck(s)
	var input := SkaterInput.new()
	input.aim = Vector3(0, 0.5, -sim.rink.goal_line_z())
	var inputs: Array[SkaterInput] = []
	for i: int in sim.skaters.size():
		inputs.append(input if i == 0 else SkaterInput.new())
	sim.tick(inputs)
	input.shoot = true
	for i: int in 40:
		sim.tick(inputs)
	input.shoot = false
	var wait: int = 0
	while sim.puck.carrier == 0 and wait < 60:
		sim.tick(inputs)
		wait += 1
	check(absf(wait * MatchSim.DT - sim.tuning.slap_swing_time) < 0.035, "the puck left %.3f s after he let go" % (wait * MatchSim.DT))
	check(s.swing == 0.0 and s.windup == 0.0, "he is still swinging")


func test_the_hitter_slows_down_too() -> void:
	var sim: MatchSim = match_sim(1)
	var hitter: SkaterState = sim.skaters[0]
	var victim: SkaterState = sim.skaters[3]
	hitter.pos = Vector2(0, 0)
	victim.pos = Vector2(0.95, 0)
	hitter.vel = Vector2(9, 0)
	victim.vel = Vector2.ZERO
	Contact._hit(sim, hitter, victim, 9.0)
	check(hitter.vel.x > 4.0 and hitter.vel.x < 8.0, "he goes on at %.1f m/s" % hitter.vel.x)
	check(victim.vel.x > 3.0, "the other man only got %.1f m/s" % victim.vel.x)


## He is never drawn lower than the boards while his middle is over them.
func test_the_climb_goes_over_the_boards_and_not_through_them() -> void:
	check(SkaterMoves.at_height(0.45) > 0.1, "he starts on the floor behind them")
	check(SkaterMoves.at_height(-0.36) == 0.0, "he ends on the ice")
	var last: float = SkaterMoves.at_height(0.6)
	for i: int in 100:
		var past: float = lerpf(0.6, -0.4, i / 99.0)
		var high: float = SkaterMoves.at_height(past)
		check(absf(high - last) < 0.05, "he jumps %.2f m at %.2f" % [high - last, past])
		last = high
		if absf(past) < 0.08:
			check(high > 0.65, "only %.2f m up on top of the boards" % high)
