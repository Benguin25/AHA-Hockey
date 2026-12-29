extends TestCase
## Hitting somebody after the whistle.


func _after_whistle(rule: MatchConfig.LateHits, speed: float) -> MatchSim:
	var config: MatchConfig = (load("res://tuning/match.tres") as MatchConfig).duplicate() as MatchConfig
	config.late_hits = rule
	var sim: MatchSim = match_sim(2, config)
	sim.phase = MatchSim.Phase.PLAY
	for s: SkaterState in sim.active:
		s.pos = Vector2(-9.0 + s.id * 3.5, 8.0 if s.team == 0 else -8.0)
	sim.puck.pos = sim.on_ice(Vector2(8, 0))
	sim.skaters[0].pos = Vector2(0, 2.4)
	sim.skaters[0].vel = Vector2(0, -speed)
	sim.skaters[3].pos = Vector2(0, 0)
	sim.skaters[3].stand_ready(PI)
	sim.blow(sim.tuning.freeze_pause, Vector2.ZERO)
	return sim


## What happens in the next seconds. wait is how long he waits before he goes for him.
func _run(sim: MatchSim, wait: float, replay: Replay = null) -> Array[StringName]:
	var inputs: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		inputs.append(SkaterInput.new())
	var seen: Array[StringName] = []
	for i: int in 60 * 8:
		var on: bool = i >= roundi(wait * 60.0)
		inputs[0].shoot = on
		inputs[0].aim = Vector3(0, 0, -5)
		sim.tick(inputs)
		if replay != null and sim.phase == MatchSim.Phase.DEAD:
			replay.record(sim, sim.events)
		for e: SimEvent in sim.events:
			seen.append(e.type)
		if sim.phase == MatchSim.Phase.FACEOFF:
			break
	return seen


func test_you_can_hit_after_the_whistle_and_the_rule_decides() -> void:
	for rule: int in 3:
		var sim: MatchSim = _after_whistle(rule as MatchConfig.LateHits, 4.0)
		var seen: Array[StringName] = _run(sim, 0.0)
		check(SimEvent.HIT in seen, "no hit after the whistle")
		check((SimEvent.PENALTY in seen) == (rule == MatchConfig.LateHits.ALL), "rule %d: penalty %s" % [rule, SimEvent.PENALTY in seen])
		check(sim.phase == MatchSim.Phase.FACEOFF, "the game does not go on")
		if rule == MatchConfig.LateHits.ALL:
			check(sim.skaters[0].place == SkaterState.Place.BOX and sim.count_of(0) == 2, "he is not in the box")


func test_a_really_big_one_is_a_penalty_in_normal() -> void:
	var sim: MatchSim = _after_whistle(MatchConfig.LateHits.HUGE, 11.0)
	sim.tuning.smash_force = 1.0
	check(SimEvent.PENALTY in _run(sim, 0.0), "a huge one is free")


func test_only_for_a_few_seconds() -> void:
	var sim: MatchSim = _after_whistle(MatchConfig.LateHits.FREE, 0.0)
	sim.dead_timer = 6.0
	check(SimEvent.HIT not in _run(sim, sim.tuning.late_hit_time + 0.2), "still hitting")


func test_it_is_only_shown_again_if_it_is_a_penalty() -> void:
	for rule: MatchConfig.LateHits in [MatchConfig.LateHits.FREE, MatchConfig.LateHits.ALL]:
		var sim: MatchSim = _after_whistle(rule, 11.0)
		sim.tuning.smash_force = 1.0
		var replay := Replay.new(sim)
		replay.record(sim, [] as Array[SimEvent])
		check(SimEvent.HIT in _run(sim, 0.0, replay), "no hit")
		check(replay.ready() == (rule == MatchConfig.LateHits.ALL), "rule %d: replay %s" % [rule, replay.ready()])
		if rule == MatchConfig.LateHits.ALL:
			check(replay.best.foul == "roughing" and replay.best.skater == 3, "it has its name and the man who was hit")
