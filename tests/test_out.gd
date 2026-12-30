extends TestCase
## The puck out of the rink: over the glass or into a bench.


func _with_puck(strict: float, from: Vector3, vel: Vector3) -> MatchSim:
	var config: MatchConfig = (load("res://tuning/match.tres") as MatchConfig).duplicate() as MatchConfig
	config.ref_strictness = strict
	var sim: MatchSim = match_sim(3, config)
	sim.phase = MatchSim.Phase.PLAY
	for s: SkaterState in sim.skaters:
		s.pos = Vector2(-10 + s.id * 2, 0)
	sim.puck.carrier = PuckState.NOBODY
	sim.puck.pos = from
	sim.puck.vel = vel
	return sim


## Until the whistle. Gives what it was for.
func _stop(sim: MatchSim, cleared_by: int) -> String:
	var inputs: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		inputs.append(SkaterInput.new())
	if cleared_by >= 0:
		sim.ref.cleared_by = cleared_by
	for i: int in 180:
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.WHISTLE:
				return e.detail
	return ""


func test_a_high_puck_leaves_and_a_low_one_comes_back() -> void:
	var from := Vector3(9.0, 2.0, -20.0)
	check(_stop(_with_puck(0.0, from, Vector3(20, 7, 0)), -1) == "over_glass", "a high one goes over the glass")
	var low: MatchSim = _with_puck(0.0, from, Vector3(20, 0, 0))
	check(_stop(low, -1) == "" and not low.puck_is_out(), "a low one hits the glass")


func test_it_lands_in_the_seats_and_play_starts_at_a_dot() -> void:
	var sim: MatchSim = _with_puck(0.0, Vector3(9.0, 2.0, -20.0), Vector3(20, 7, 0))
	check(_stop(sim, -1) == "over_glass", "out")
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	var ticks: int = 0
	while sim.phase != MatchSim.Phase.FACEOFF and ticks < 900:
		sim.tick(inputs)
		ticks += 1
		check(sim.puck.pos.is_finite() and sim.puck.pos.y > -0.1 and sim.puck.pos.length() < 80.0, "the puck flew off")
	check(sim.phase == MatchSim.Phase.FACEOFF and not sim.puck_is_out(), "a faceoff with the puck on the ice")


func test_it_is_a_penalty_if_the_rule_is_on_and_only_from_his_own_zone() -> void:
	for on: bool in [false, true]:
		for clears: bool in [false, true]:
			var sim: MatchSim = _with_puck(1.0, Vector3(9.0, 2.0, -20.0), Vector3(20, 7, 0))
			sim.config = sim.config.duplicate() as MatchConfig
			sim.config.glass_penalty = on
			check(_stop(sim, 1 if clears else -1) == "over_glass", "out")
			var called: Array[Penalty] = []
			called.append_array(sim.ref.delayed)
			called.append_array(sim.ref.penalties)
			var wanted: bool = clears and on
			check((called.size() == 1) == wanted, "on %s cleared %s: %d calls" % [on, clears, called.size()])
			if wanted and called.size() == 1:
				check(called[0].kind == "delay_of_game" and called[0].team == sim.skaters[1].team, "the wrong call")


func test_a_clear_counts_until_something_touches_it() -> void:
	var sim: MatchSim = _with_puck(1.0, Vector3(0, 0.02, 0), Vector3.ZERO)
	var own: float = -MatchSim.attack_dir(0) * (sim.rink.blue_line_z() + 3.0)
	sim.events.clear()
	sim.emit(SimEvent.PASS, Vector3(0, 0, own), 0, 10.0, "pass", 0)
	sim.ref._watch_clears(sim)
	check(sim.ref.cleared_by == 0, "from his own zone")
	sim.events.clear()
	sim.emit(SimEvent.GLASS, Vector3(5, 2, own), -1, 5.0)
	sim.ref._watch_clears(sim)
	check(sim.ref.cleared_by < 0, "the glass touched it")
	sim.events.clear()
	sim.emit(SimEvent.SHOT, Vector3(0, 0, -own), 0, 10.0, "wrist", 0)
	sim.ref._watch_clears(sim)
	check(sim.ref.cleared_by < 0, "a shot from the other end")


func test_the_sound_scale() -> void:
	check(absf(SoundBoard.gain_of(5) - 0.2) < 0.002, "5 is as loud as 7 was")
	check(SoundBoard.gain_of(0) == 0.0, "0 is silent")
	for i: int in range(1, 10):
		check(SoundBoard.gain_of(i + 1) > SoundBoard.gain_of(i) * 1.4, "step %d is too small to hear" % i)
	check(GameSettings.OLD_LOUDNESS.size() == 11 and GameSettings.OLD_LOUDNESS[7] == 5, "an old 7 is a 5 now")


func test_sim_is_serious_and_arcade_is_not() -> void:
	var made := SimTuning.new()
	var drops: Array[float] = []
	for i: int in [0, 2]:
		GameSettings.sliders().apply(load("res://tuning/sim.tres") as SimTuning, GameSettings.preset(i).picks, made)
		drops.append(made.carry_drop_chance)
	check(drops[0] == 0.0 and drops[1] >= 0.75, "drops: %s" % [drops])


func test_whoever_played_the_old_arcade_still_plays_arcade() -> void:
	var s := GameSettings.new()
	s.refs = GameSettings.preset(2).refs
	s.picks = GameSettings.preset(2).picks.duplicate()
	s.picks[3] = GameSettings.OLD_ARCADE_INJURIES
	s._follow_arcade()
	s._follow_presets()
	s._follow_goofy()
	check(GameSettings.style_name(s.rules()) == "Arcade", GameSettings.style_name(s.rules()))
	s.picks[0] = 10
	s._follow_arcade()
	check(s.picks[0] == 10, "his own mix was changed")


func test_it_never_flies_further_than_a_snapshot_can_say() -> void:
	for way: Vector3 in [Vector3(0, 6, 40), Vector3(0, 9, -45), Vector3(25, 8, 35)]:
		var sim: MatchSim = _with_puck(0.0, Vector3(0, 2.5, signf(way.z) * 27.0), way)
		check(_stop(sim, -1) == "over_glass", "out")
		var inputs: Array[SkaterInput] = []
		inputs.resize(sim.skaters.size())
		for i: int in 120:
			sim.tick(inputs)
			var p := Packet.new()
			p.put_pos(sim.puck.pos.z)
			var back := Packet.new()
			back.bytes = p.bytes
			check(absf(back.get_pos() - sim.puck.pos.z) < 0.002, "%.1f m does not fit" % sim.puck.pos.z)


## One tick at 5 and at 4, then two, three and four in a second, evenly spread.
func test_the_last_seconds_tick_quicker_and_quicker() -> void:
	var heard: Dictionary[int, int] = {}
	var before: int = 0
	for i: int in range(6 * 60, 0, -1):
		var clock: float = i / 60.0
		var second: int = ceili(clock) if clock <= MatchSim.COUNTED_LOUD else 0
		var now: int = SoundBoard.tick_of(second, clock)
		if now != before and now > 0:
			heard[second] = heard.get(second, 0) + 1
		before = now
	check(heard == ({5: 1, 4: 1, 3: 2, 2: 3, 1: 4} as Dictionary[int, int]), "ticks %s" % heard)
