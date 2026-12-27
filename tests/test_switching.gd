extends TestCase
## The button that hands you another skater.


## You are 0 and far from the puck, 1 is right beside it. The puck is loose.
func _chase() -> MatchSim:
	var sim: MatchSim = match_sim()
	var places := PackedVector2Array()
	for s: SkaterState in sim.skaters:
		places.append(Vector2(10, -20 + s.id * 2) if s.team == 1 else Vector2(0, 8))
	places[1] = Vector2(0, -3)
	places[2] = Vector2(-8, 15)
	sim.arrange(places, PuckState.NOBODY)
	sim.puck.pos = Vector3(0, 0.025, -5)
	return sim


func test_a_loose_puck_lets_you_switch_to_the_closest() -> void:
	var sim: MatchSim = _chase()
	var seat := HumanSeat.new(0, 0)
	seat.switch_player(sim)
	check(seat.skater == 1, "switched to %d" % seat.skater)


## Before, whoever a missed pass was meant for could not switch until it was touched.
func test_a_pass_that_missed_you_does_not_lock_you_in() -> void:
	for speed: Vector3 in [Vector3.ZERO, Vector3(0, 0, -12), Vector3(12, 0, 0)]:
		var sim: MatchSim = _chase()
		sim.puck.pass_from = 2
		sim.puck.pass_team = 0
		sim.puck.pass_target = 0
		sim.puck.vel = speed
		var seat := HumanSeat.new(0, 0)
		seat.switch_player(sim)
		check(seat.skater == 1, "still %d with the puck going %s" % [seat.skater, speed])


func test_a_pass_on_its_way_to_you_is_still_a_one_touch() -> void:
	var sim: MatchSim = _chase()
	sim.puck.pass_from = 2
	sim.puck.pass_team = 0
	sim.puck.pass_target = 0
	sim.puck.vel = Vector3(0, 0, 18)
	var seat := HumanSeat.new(0, 0)
	seat.switch_player(sim)
	check(seat.skater == 0, "the button took you away from your pass")


## Skating hard across it, the pass is aimed at where you will be, not where you are.
func test_a_pass_in_front_of_you_is_still_yours() -> void:
	for gap: float in [12.0, 6.0, 2.0]:
		var sim: MatchSim = _chase()
		sim.puck.pass_from = 2
		sim.puck.pass_team = 0
		sim.puck.pass_target = 0
		sim.puck.pos = Vector3(0, 0.025, 8.0 - gap)
		sim.puck.vel = Vector3(0, 0, 20)
		sim.skaters[0].vel = Vector2(9, 0)
		sim.skaters[0].pos = Vector2(-9.0 * gap / 20.0, 8)
		var seat := HumanSeat.new(0, 0)
		seat.switch_player(sim)
		check(seat.skater == 0, "lost your pass %.0f m away" % gap)
