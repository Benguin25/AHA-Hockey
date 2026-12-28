extends TestCase
## Sticks knocked out of hands: gone until he gets one.


func _hit(force: float) -> MatchSim:
	var sim: MatchSim = match_sim(4)
	sim.arrange(PackedVector2Array([Vector2(0, 3), Vector2(8, 20), Vector2(-8, 20), Vector2(0, 0), Vector2(8, -20), Vector2(-8, -20)]), PuckState.NOBODY)
	sim.phase = MatchSim.Phase.PLAY
	sim.tuning.injury_chance = 0.0
	sim.puck.pos = Vector3(9.0, 0.02, 10.0)
	Contact._hit(sim, sim.skaters[0], sim.skaters[3], force)
	return sim


func test_a_smash_takes_his_stick_and_he_fetches_it() -> void:
	var sim: MatchSim = _hit(sim_force() * 1.2)
	var him: SkaterState = sim.skaters[3]
	check(him.stickless, "he still has it")
	# Nobody drops the gloves over it.
	him.vel = Vector2.ZERO
	sim.config = sim.config.duplicate() as MatchConfig
	sim.config.fights = false
	sim.grudge.clear()
	check(sim.rink.boards_distance(him.stick_at) < 0.0, "it lies outside the rink")
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	var had: bool = false
	for i: int in 900:
		sim.tick(inputs)
		had = had or him.stickless and sim.puck.carrier == him.id
		if not him.stickless:
			break
	check(not him.stickless and not had, "stickless %s, carried the puck %s" % [him.stickless, had])


func sim_force() -> float:
	return tuning().smash_force


func test_he_gets_another_at_the_bench() -> void:
	var sim: MatchSim = _hit(sim_force() * 1.2)
	var him: SkaterState = sim.skaters[3]
	him.stun_left = 0.0
	him.stick_at = Vector2(0, 25)
	him.pos = sim.bench_spot(him)
	LostStick.step(sim)
	check(not him.stickless, "nothing at the bench")


func test_everybody_has_one_at_a_faceoff() -> void:
	var sim: MatchSim = _hit(sim_force() * 1.2)
	sim._set_faceoff(Vector2.ZERO)
	check(not sim.skaters[3].stickless, "he lines up without one")


func test_it_crosses_the_network() -> void:
	var sim: MatchSim = _hit(sim_force() * 1.2)
	var p := Packet.new()
	Snapshot.write(p, sim, [0, 3], 0, 0)
	var side := Side.new(false, [3, 3])
	var back: Snapshot = Snapshot.read(Packet.from(p.bytes), side, sim.tuning)
	check(back != null and back.skaters[3].stickless and back.skaters[3].stick_at.distance_to(sim.skaters[3].stick_at) < 0.02, "lost on the way")
