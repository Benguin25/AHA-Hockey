@warning_ignore_start("untyped_declaration")
extends TestCase
## The goofy stuff between whistles: when it comes, how long it takes, and that play is not touched.


func _sim(chaos: float = 1.0, seed_value: int = 7) -> MatchSim:
	var config: MatchConfig = (load("res://tuning/match.tres") as MatchConfig).duplicate() as MatchConfig
	config.chaos = chaos
	var sim: MatchSim = match_sim(3, config)
	sim.rng.seed = seed_value
	return sim


func _nobody(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	return inputs


## Every act that came in this many ticks, by name.
func _watch(sim: MatchSim, ticks: int) -> Dictionary:
	var seen: Dictionary = {}
	for i: int in ticks:
		sim.tick(_nobody(sim))
		for e: SimEvent in sim.events:
			if e.type == SimEvent.GOOFY:
				seen[e.detail] = int(seen.get(e.detail, 0)) + 1
	return seen


func test_nothing_goofy_without_chaos() -> void:
	check(_sim(0.0).goofy == null, "chaos without asking")


func test_a_stop_gets_one_and_ends_in_a_faceoff() -> void:
	var sim: MatchSim = _sim()
	sim.tuning = sim.tuning.duplicate() as SimTuning
	sim.tuning.goofy_chance = 1.0
	sim.tuning.goofy_rest = 0
	sim.phase = MatchSim.Phase.PLAY
	sim._stop_play(2.0, Vector2.ZERO)
	var ticks: int = 0
	var acts: int = 0
	while sim.phase == MatchSim.Phase.DEAD and ticks < 3000:
		sim.tick(_nobody(sim))
		ticks += 1
		for e: SimEvent in sim.events:
			acts += int(e.type == SimEvent.GOOFY and e.detail != Goofy.FAN_DOWN)
	check(acts == 1, "%d acts in one stop" % acts)
	check(ticks > 60 * 5 and ticks < 60 * 14, "the stop took %d ticks" % ticks)
	check(sim.phase == MatchSim.Phase.FACEOFF and sim.goofy.act == "", "it went on into the faceoff")


func test_a_third_goal_brings_hats() -> void:
	var sim: MatchSim = _sim(0.05)
	var acts: Array[String] = []
	for goal: int in 3:
		sim.phase = MatchSim.Phase.PLAY
		sim.events.clear()
		sim._stop_play(2.0, Vector2.ZERO)
		sim.emit(SimEvent.GOAL, Vector3.ZERO, 0, 20.0, "wrist", sim.skaters[0].team)
		sim.goofy.step(sim)
		sim.goofy.choose(sim)
		acts.append(sim.goofy.act)
		sim.goofy.finish()
	check(acts[0] == "" and acts[2] == Goofy.HATS, "hats: %s" % [acts])


func test_you_can_run_a_fan_over() -> void:
	var sim: MatchSim = _sim()
	sim.phase = MatchSim.Phase.DEAD
	sim.dead_timer = 6.0
	sim.goofy._begin(sim, Goofy.FAN, null)
	var at: Vector2 = Goofy.fan_at(sim.rink, sim.goofy.way, sim.tuning.goofy_fan_time - 6.0)
	sim.skaters[0].pos = at
	sim.skaters[0].vel = Vector2(5.0, 0.0)
	sim.events.clear()
	sim.goofy.step(sim)
	check(sim.goofy.caught and sim.events.size() == 1 and sim.events[0].detail == Goofy.FAN_DOWN, "he ran on")


func test_the_fan_stays_on_the_ice_and_out_of_the_nets() -> void:
	var rink: RinkSpec = match_sim().rink
	for way: int in range(0, Goofy.WAYS, 37):
		for i: int in range(8, 110):
			var at: Vector2 = Goofy.fan_at(rink, way, i * 0.1)
			var step: float = at.distance_to(Goofy.fan_at(rink, way, i * 0.1 + 0.1)) * 10.0
			if rink.boards_distance(at) > -0.4 or absf(at.y) > rink.goal_line_z() - 2.0 or step > 13.0:
				check(false, "way %d at %.1f s: %s, %.1f m/s" % [way, i * 0.1, at, step])
				return
	check(true, "")


func test_a_whole_game_with_all_of_it() -> void:
	var sim: MatchSim = _sim(1.0, 21)
	var seen: Dictionary = _watch(sim, 60 * 60 * 9)
	print("  acts: ", seen)
	var total: int = 0
	for what: String in seen:
		total += int(seen[what])
		check(what in EventMail.DETAILS, what + " cannot be mailed")
	check(total >= 3 and total <= 40, "%d acts in nine minutes" % total)
