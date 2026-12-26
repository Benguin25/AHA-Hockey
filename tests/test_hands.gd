extends TestCase
## Players who shoot left and players who shoot right.


func _sim(left: bool) -> MatchSim:
	var sim: MatchSim = new_sim()
	sim.set_lefties([PackedInt32Array([0] if left else []), PackedInt32Array()] as Array[PackedInt32Array])
	return sim


func test_the_blade_is_on_his_own_side() -> void:
	for left: bool in [false, true]:
		var sim: MatchSim = _sim(left)
		var s: SkaterState = sim.skaters[0]
		s.pos = Vector2.ZERO
		s.facing = -PI * 0.5
		var x: float = Skating.blade(s, sim.tuning).x
		check(x < -0.2 if left else x > 0.2, "left %s, blade at %f" % [left, x])


## The same skating the other way round has to give the mirror image, or one hand is better.
func test_a_lefty_is_a_righty_in_a_mirror() -> void:
	var ends: Array[Vector3] = []
	for left: bool in [false, true]:
		var turn: float = -1.0 if left else 1.0
		var sim: MatchSim = _sim(left)
		var s: SkaterState = sim.skaters[0]
		s.pos = Vector2(3.0 * turn, 20.0)
		s.facing = -PI * 0.5
		var blade: Vector2 = Skating.blade(s, sim.tuning)
		sim.puck.pos = sim.on_ice(blade)
		var input := SkaterInput.new()
		for i: int in 150:
			input.move = Vector2(turn * sin(i * 0.06), -1.0).normalized()
			sim.tick(one(input))
		check(sim.puck.carrier == 0, "left %s lost the puck" % left)
		ends.append(Vector3(sim.puck.pos.x * turn, sim.puck.pos.z, s.pos.x * turn))
	check(ends[0].distance_to(ends[1]) < 0.02, "righty %s, lefty in the mirror %s" % ends)


func test_the_man_off_the_bench_brings_his_own_hand() -> void:
	var sim: MatchSim = _sim(true)
	check(sim.skaters[0].left, "the first man shoots left")
	sim.put_man(sim.skaters[0], 1)
	check(not sim.skaters[0].left, "the second man shoots right")


func test_every_team_has_both() -> void:
	for file: String in SkaterView.TEAMS:
		var team: TeamData = load(file) as TeamData
		check(team.lefties.size() > 0 and team.lefties.size() < team.player_names.size(), "%s: %d lefties" % [file, team.lefties.size()])
