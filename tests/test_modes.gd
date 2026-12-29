extends TestCase
## One against one, the shootout by itself, and the pond.


func _sim(file: String, seed_value: int, change: Callable = Callable()) -> MatchSim:
	var config: MatchConfig = (load("res://tuning/%s.tres" % file) as MatchConfig).duplicate() as MatchConfig
	if change.is_valid():
		change.call(config)
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var levels: Array[AiLevel] = [pro, pro]
	return MatchSim.new(load(config.rink_file) as RinkSpec, load("res://tuning/sim.tres") as SimTuning, config, seed_value, levels, load(config.ai_file) as AiTuning)


func _nobody(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	return inputs


## Plays it out, and says what happened.
func _play(sim: MatchSim, minutes: float = 20.0) -> Dictionary[StringName, Array]:
	var seen: Dictionary[StringName, Array] = {}
	var inputs: Array[SkaterInput] = _nobody(sim)
	for i: int in int(minutes * 3600.0):
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			if not seen.has(e.type):
				seen[e.type] = []
			seen[e.type].append(e)
		check(sim.puck.pos.is_finite(), "bad puck")
		if sim.phase == MatchSim.Phase.OVER:
			break
	return seen


func test_duel_is_turn_about() -> void:
	for seed_value: int in 4:
		var sim: MatchSim = _sim("duel", seed_value)
		var seen: Dictionary[StringName, Array] = _play(sim)
		check(sim.phase == MatchSim.Phase.OVER, "it never ends")
		check(not seen.has(SimEvent.FACEOFF_SET), "there is a faceoff")
		check(not seen.has(SimEvent.PENALTY) and not seen.has(SimEvent.INJURY), "no penalties and nobody hurt")
		var turns: Array = seen[SimEvent.TURN_SET]
		for i: int in range(1, turns.size()):
			check((turns[i] as SimEvent).team != (turns[i - 1] as SimEvent).team, "the same team attacks twice")
		var out: Shootout = sim.shootout
		check(turns.size() == out.taken() and out.taken() == seen[SimEvent.TURN_DONE].size(), "a turn went missing")
		check(sim.score == [out.made(0), out.made(1)] and sim.score[0] != sim.score[1], "score %s" % [sim.score])
		check(seen.get(SimEvent.GOAL, []).size() == sim.score[0] + sim.score[1], "goals that do not count")


func test_duel_waits_and_then_runs_out() -> void:
	var sim: MatchSim = _sim("duel", 3)
	var still: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		still.append(SkaterInput.new())
	while sim.phase != MatchSim.Phase.PLAY:
		sim.tick(still)
	var man: int = sim.puck.carrier
	check(man >= 0 and sim.count_of(0) == 1 and sim.count_of(1) == 1, "one each, and one has the puck")
	check(sim.skaters[man].team == Duel.attackers(sim), "the wrong one has it")
	var from: Vector2 = sim.skaters[man].pos
	for i: int in 30:
		for input: SkaterInput in still:
			input.move = Vector2(1, 0)
		sim.tick(still)
	check(sim.skaters[man].pos == from, "he left too early")
	for input: SkaterInput in still:
		input.move = Vector2.ZERO
	var clock: float = 0.0
	while sim.phase == MatchSim.Phase.PLAY and clock < 40.0:
		sim.tick(still)
		clock += MatchSim.DT
	check(absf(clock - 21.1) < 0.5, "the turn took %.1f s" % clock)
	check(sim.events.any(func(e: SimEvent) -> bool: return e.type == SimEvent.TURN_DONE and e.detail == "time"), "time was not called")


func test_duel_ends_when_it_is_cleared() -> void:
	var sim: MatchSim = _sim("duel", 5)
	var still: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		still.append(SkaterInput.new())
	while sim.phase != MatchSim.Phase.PLAY or Duel.is_waiting(sim):
		sim.tick(still)
	var team: int = Duel.attackers(sim)
	var dir: float = MatchSim.attack_dir(team)
	var guard: int = 0 if team == 1 else 4
	sim.release_puck(sim.skaters[sim.puck.carrier])
	sim.skaters[guard].pos = Vector2(4.0, dir * (sim.rink.blue_line_z() + 6.0))
	sim._give_puck(sim.skaters[guard])
	sim.tick(still)
	check(sim.phase == MatchSim.Phase.PLAY, "he has it in the zone, and that is not over yet")
	sim.release_puck(sim.skaters[guard])
	sim.puck.vel = Vector3(0.0, 0.0, -dir * 15.0)
	for i: int in 60:
		sim.tick(still)
	check(sim.phase == MatchSim.Phase.DEAD and sim.shootout.tries[team].size() == 1 and sim.score == [0, 0], "clearing it does not end the turn")


func test_shootout_by_itself() -> void:
	for seed_value: int in 4:
		var sim: MatchSim = _sim("shootout", seed_value)
		var seen: Dictionary[StringName, Array] = _play(sim)
		check(sim.phase == MatchSim.Phase.OVER, "it never ends")
		var out: Shootout = sim.shootout
		check(sim.score == [out.made(0), out.made(1)] and sim.score[0] != sim.score[1], "score %s" % [sim.score])
		check(seen[SimEvent.SOLO_SET].size() == out.taken(), "tries that do not count")
		for team: int in 2:
			var men: PackedInt32Array = out.men[team]
			for i: int in mini(men.size(), 5):
				check(men.find(men[i]) == i, "somebody went twice: %s" % men)


func test_you_pick_the_shooter() -> void:
	var sim: MatchSim = _sim("shootout", 2)
	sim.shootout.first = 0
	var skills: Array[Array] = [[], []]
	for man: int in 18:
		for team: int in 2:
			skills[team].append(PackedInt32Array([75, 60 + man, 75, 75, 75, 75]))
	var keepers: Array[PackedInt32Array] = [PackedInt32Array([75, 75, 75]), PackedInt32Array([75, 75, 75])]
	sim.set_skills(skills, keepers)
	var inputs: Array[SkaterInput] = _nobody(sim)
	inputs[0] = SkaterInput.new()
	while not ShooterPick.is_open(sim):
		sim.tick(inputs)
	check(ShooterPick.cards(sim, 0) == [17, 16, 15, 14], "the best ones: %s" % [ShooterPick.cards(sim, 0)])
	for i: int in 90:
		sim.tick(inputs)
	check(ShooterPick.is_open(sim), "nobody waited for you")
	inputs[0].celly = 3
	sim.tick(inputs)
	check(sim.solo != null and sim.skaters[sim.solo.shooter].man == 15, "the third card did not go")
	inputs[0].celly = 0
	while sim.shootout.tries[1].is_empty():
		sim.tick(inputs)
	while not ShooterPick.is_open(sim):
		sim.tick(inputs)
	check(ShooterPick.cards(sim, 0) == [17, 16, 14, 13], "he can go again: %s" % [ShooterPick.cards(sim, 0)])
	var waited: float = 0.0
	while ShooterPick.is_open(sim):
		sim.tick(inputs)
		waited += MatchSim.DT
	check(absf(waited - sim.tuning.pick_time) < 0.1 and sim.skaters[sim.solo.shooter].man == 17, "the best one goes by himself")


func test_first_to_two_on_the_pond() -> void:
	for men: int in [3, 1]:
		var sim: MatchSim = _sim("pond", 7, func(c: MatchConfig) -> void:
			c.skaters_team_0 = men
			c.skaters_team_1 = men
			c.dressed = men
			c.first_to = 2)
		var seen: Dictionary[StringName, Array] = _play(sim, 60.0)
		check(sim.phase == MatchSim.Phase.OVER and maxi(sim.score[0], sim.score[1]) == 2, "%d a side: %s after %d ticks" % [men, sim.score, sim.tick_count])
		for never: StringName in [SimEvent.PENALTY, SimEvent.GLASS_BREAK, SimEvent.INJURY, SimEvent.PERIOD_END, SimEvent.GOALIE_CALL, SimEvent.FIGHT_START]:
			check(not seen.has(never), "%s on the pond" % never)
		check(not seen.get(SimEvent.WHISTLE, []).any(func(e: SimEvent) -> bool: return e.detail in ["icing", "offside"]), "icing or offside")


## What the menu picks is what gets played, and one length per mode is kept.
func test_menu_makes_the_right_game() -> void:
	var s := GameSettings.new()
	check(s.config_of().periods == 3, "a match")
	s.kind = GameSettings.Kind.DUEL
	s.turn_length(1)
	check(s.config_of().mode == MatchConfig.Mode.DUEL and s.config_of().turns == s.lengths[GameSettings.Kind.DUEL], "one against one")
	s.kind = GameSettings.Kind.SHOOTOUT
	check(s.config_of().shootout_rounds == s.lengths[GameSettings.Kind.SHOOTOUT], "the shootout")
	s.kind = GameSettings.Kind.POND_ONE
	check(s.config_of(1).skaters_team_0 == 1 and s.config_of(2).skaters_team_0 == 3, "two friends do not fit into one against one")
	for kind: int in GameSettings.Kind.size():
		check(not GameSettings.good_kind(kind, -4), "a length from nowhere")
		for length: int in GameSettings.LENGTHS[kind]:
			check(GameSettings.good_kind(kind, length), "one of its own")
	check(s.config().periods == 3, "a season is always real matches")


func test_referee_counts_him_out() -> void:
	var up: float = 0.0
	for at: float in Officials.SLAPS:
		check(Officials.slap_at(at) == 1.0, "no slap at %.2f" % at)
		up = maxf(up, Officials.slap_at(at + 0.3))
	check(up == 0.0, "his hand stays down")
	var t: SimTuning = load("res://tuning/sim.tres") as SimTuning
	check(Officials.COUNT_ENDS <= t.fight_pause + t.knockout_count, "he is done before they come for the man on the ice")
