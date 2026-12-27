extends TestCase
## Bodies in the way: shots blocked on purpose, and nobody inside anybody else.


## Team 1 winds up in front of team 0's net and man 1, who is covering somebody,
## stands beside the line of the shot. Man 0 is wherever you say.
func _steps_in(share: float, mate_at: Vector2, winding_up: bool = true) -> bool:
	var sim: MatchSim = match_sim(3)
	var level: AiLevel = sim.levels[0].duplicate() as AiLevel
	level.block_share = share
	sim.levels = [level, level] as Array[AiLevel]
	var line: float = sim.rink.goal_line_z()
	sim.arrange(PackedVector2Array([mate_at, Vector2(1.3, line - 5.0), Vector2(-9, 0), Vector2(0, line - 11.0), Vector2(6.0, line - 6.0), Vector2(-8, 2)]), 3)
	sim.skaters[3].windup = 0.2 if winding_up else 0.0
	sim.plans[0].jobs[1] = TeamPlan.Job.MARK
	var input := SkaterInput.new()
	var goes: bool = SkaterBrain.new()._block_shot(input, sim, sim.skaters[1], sim.plans[0])
	if goes:
		check(input.move.x < -0.5, "he goes %s, away from the shot" % input.move)
	return goes


func test_defenders_step_in_front_of_a_shot() -> void:
	var away := Vector2(9, 0)
	check(_steps_in(1.0, away), "a brave one stayed out of the way")
	check(not _steps_in(0.0, away), "one who never blocks did")
	check(not _steps_in(1.0, away, false), "he left his man before there was a shot")
	check(not _steps_in(1.0, Vector2(0.1, 20.0)), "two in the way at once")


## Everybody at the same spot, against the boards and in front of the net.
func test_a_heap_of_men_comes_apart() -> void:
	for five: bool in [false, true]:
		var config: MatchConfig = load("res://tuning/match_5.tres" if five else "res://tuning/match.tres") as MatchConfig
		var sim: MatchSim = match_sim(1, config, load(config.rink_file) as RinkSpec)
		for middle: Vector2 in [Vector2.ZERO, Vector2(sim.rink.half_width() - 0.5, 0), Vector2(0, sim.rink.goal_line_z() - 2.0)]:
			for s: SkaterState in sim.skaters:
				s.pos = middle + Vector2.from_angle(s.id * 2.4) * 0.5
				s.vel = Vector2.ZERO
			for i: int in 15:
				sim._separate_skaters()
			var least: float = INF
			for a: SkaterState in sim.skaters:
				check(sim.rink.boards_distance(a.pos) < -sim.tuning.skater_radius + 0.06, "pushed into the boards at %s" % a.pos)
				for b: SkaterState in sim.skaters:
					if b.id > a.id:
						least = minf(least, a.pos.distance_to(b.pos))
			check(least > sim.tuning.skater_radius * 1.6, "two of them are %.2f m apart at %s" % [least, middle])
