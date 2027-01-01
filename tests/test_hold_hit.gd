extends TestCase
## Holding the hit button: whoever comes near with the puck still gets hit, without perfect timing.


## A man with the puck skates past. The other presses this long before he gets there, for so many
## ticks. Returns how many of 20 were hit.
func _hits(early: float, held: int, with_puck: bool = true) -> int:
	var hits: int = 0
	for i: int in 20:
		var sim: MatchSim = match_sim(i)
		sim.phase = MatchSim.Phase.PLAY
		for s: SkaterState in sim.skaters:
			s.pos = Vector2(-10 + s.id * 4, 24)
			s.vel = Vector2.ZERO
		var me: SkaterState = sim.skaters[0]
		var foe: SkaterState = sim.skaters[3]
		me.pos = Vector2(0, 4)
		me.facing = -PI * 0.5
		foe.vel = Vector2(0, 6)
		foe.facing = PI * 0.5
		foe.pos = Vector2(-0.6 + i * 0.06, 2.0 - 6.0 * early)
		sim.puck.carrier = foe.id if with_puck else 4
		sim.puck.pos = sim.on_ice(sim.skaters[sim.puck.carrier].pos)
		var inputs: Array[SkaterInput] = []
		for s: SkaterState in sim.skaters:
			inputs.append(SkaterInput.new())
		inputs[0].aim = Vector3(0, 0, -20)
		inputs[3].move = Vector2(0, 0.7)
		inputs[3].aim = Vector3(0, 0, 20)
		for t: int in roundi(early * 60.0) + 50:
			inputs[0].shoot = t < held
			sim.tick(inputs)
			if sim.events.any(func(e: SimEvent) -> bool: return e.type == SimEvent.HIT and e.skater == 0):
				hits += 1
				break
	return hits


func test_held_early_it_still_hits() -> void:
	for early: float in [0.5, 1.0, 1.5, 1.8]:
		var held: int = _hits(early, 999)
		print("      %.1f s early: held %d of 20, tapped %d" % [early, held, _hits(early, 3)])
		check(held >= 18, "%.1f s early: %d of 20" % [early, held])


func test_it_does_not_last_for_ever() -> void:
	check(_hits(3.0, 999) == 0, "he held it far too long")


func test_it_leaves_a_man_without_the_puck_alone() -> void:
	check(_hits(1.5, 999, false) == 0, "that would be a penalty")
