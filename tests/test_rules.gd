extends TestCase
## Checks, pokes, faceoffs, clock, periods, overtime and full AI games.


func _match_sim(seed_value: int, change: Callable = Callable()) -> MatchSim:
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var levels: Array[AiLevel] = [pro, pro]
	var config: MatchConfig = (load("res://tuning/match.tres") as MatchConfig).duplicate() as MatchConfig
	if change.is_valid():
		change.call(config)
	return MatchSim.new(rink(), tuning(), config, seed_value, levels, load("res://tuning/ai.tres") as AiTuning)


func _blank(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for i: int in sim.skaters.size():
		inputs.append(SkaterInput.new())
	return inputs


## Skips the faceoff and puts skater 0 (blue) with the puck near skater 3 (red).
func _face_to_face(seed_value: int, gap: float) -> MatchSim:
	var sim: MatchSim = _match_sim(seed_value)
	sim.phase = MatchSim.Phase.PLAY
	for s: SkaterState in sim.skaters:
		s.pos = Vector2(-10 + s.id * 4, 15)
	sim.skaters[0].pos = Vector2(0, 0)
	sim.skaters[3].pos = Vector2(0, -gap)
	var inputs: Array[SkaterInput] = _blank(sim)
	inputs[0].call_puck = true
	inputs[0].aim = Vector3(0, 0, -20)
	sim.tick(inputs)
	return sim


func test_body_check_takes_the_puck_and_harder_hits_put_him_down() -> void:
	for fast: bool in [false, true]:
		var sim: MatchSim = _face_to_face(1, 3.0 if fast else 1.6)
		sim.skaters[0].vel = Vector2(0, -7 if fast else 0)
		sim.skaters[3].vel = Vector2(0, 8 if fast else 1)
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[0].aim = Vector3(0, 0, -20)
		inputs[3].move = Vector2(0, 1)
		inputs[3].shoot = true
		var hit: SimEvent = null
		for i: int in 50:
			sim.tick(inputs)
			for e: SimEvent in sim.events:
				if e.type == SimEvent.HIT:
					hit = e
		check(hit != null and hit.other == 0, "no hit, fast %s" % fast)
		if hit != null:
			check(hit.flattened() == fast, "fast %s gave %s (%.1f)" % [fast, hit.detail, hit.power])
		check(sim.puck.carrier != 0, "kept the puck through a check")


func test_skating_into_someone_without_checking_is_not_a_hit() -> void:
	var sim: MatchSim = _face_to_face(1, 3.0)
	var inputs: Array[SkaterInput] = _blank(sim)
	inputs[3].move = Vector2(0, 0.6)
	for i: int in 60:
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			check(e.type != SimEvent.HIT, "hit without pressing check")


## Share of tries that knock the puck loose.
func _steal_rate(use_lift: bool, protect: bool) -> float:
	var won: int = 0
	for i: int in 200:
		var sim: MatchSim = _face_to_face(i, 2.3 if not use_lift else 1.4)
		if protect:
			# He is behind and to the side, the puck shielded.
			sim.skaters[3].pos = Vector2(1.0, 1.3)
		sim.skaters[3].facing = (sim.puck.flat_pos() - sim.skaters[3].pos).angle()
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[0].aim = Vector3(0, 0, -20)
		inputs[0].protect = protect
		for k: int in 20:
			sim.tick(inputs)
		inputs[3].saucer = use_lift
		inputs[3].deke = not use_lift
		for k: int in 25:
			sim.tick(inputs)
		if sim.puck.carrier != 0:
			won += 1
	return won / 200.0


func test_pokes_and_stick_lifts_work_and_protecting_helps() -> void:
	var poke: float = _steal_rate(false, false)
	var lift: float = _steal_rate(true, false)
	var shielded: float = _steal_rate(false, true)
	print("      puck won: poke %.2f, stick lift %.2f, poke at a protected puck %.2f" % [poke, lift, shielded])
	check(poke > 0.3 and poke < 0.7, "poke %f" % poke)
	check(lift > 0.3 and lift < 0.6, "lift %f" % lift)
	check(shielded < poke * 0.6, "protecting did not help: %f" % shielded)


func test_first_press_after_the_drop_wins_and_jumping_early_loses() -> void:
	for early: bool in [false, true]:
		var sim: MatchSim = _match_sim(3)
		var inputs: Array[SkaterInput] = _blank(sim)
		var winner: int = -1
		for i: int in 60 * 5:
			# Team 0 presses 0.1 s after the drop, or too early. Team 1 at 0.25 s.
			inputs[0].shoot = sim.faceoff_timer < (0.3 if early else -0.1)
			inputs[3].shoot = sim.faceoff_timer < -0.25
			sim.tick(inputs)
			for e: SimEvent in sim.events:
				if e.type == SimEvent.FACEOFF_WON:
					winner = e.team
			if winner >= 0:
				break
		check(winner == (1 if early else 0), "early %s: team %d won" % [early, winner])


func test_they_skate_in_to_the_dot_and_it_is_quick() -> void:
	for spot: Vector2 in [Vector2.ZERO, Vector2(6.7, -20.1), Vector2(-6.7, 20.1)]:
		var sim: MatchSim = match_sim(4)
		for s: SkaterState in sim.skaters:
			s.pos = Vector2(-9 + s.id * 3.5, 8 - s.id * 3)
		sim._set_faceoff(spot)
		var homes: PackedVector2Array = sim._faceoff_homes()
		var moved: float = 0.0
		for s: SkaterState in sim.active:
			moved = maxf(moved, s.pos.distance_to(homes[s.id]))
		check(moved > 1.0 and moved <= sim.tuning.faceoff_glide + 0.01, "they start %.1f m out" % moved)
		var ticks: int = 0
		var fastest: float = 0.0
		var idle: Array[SkaterInput] = []
		for i: int in sim.skaters.size():
			idle.append(SkaterInput.new())
		while sim.faceoff_timer > 0.0 and ticks < 600:
			var was: Vector2 = sim.skaters[0].pos
			sim.tick(idle)
			fastest = maxf(fastest, sim.skaters[0].pos.distance_to(was) * 60.0)
			ticks += 1
		for s: SkaterState in sim.active:
			check(s.pos.distance_to(homes[s.id]) < 0.05, "skater %d is not in his place" % s.id)
			check(absf(angle_difference(s.facing, Vector2(0.0, MatchSim.attack_dir(s.team)).angle())) < 0.05, "skater %d looks the wrong way" % s.id)
		check(ticks < 180, "the drop took %.1f s" % (ticks / 60.0))
		check(fastest <= sim.tuning.faceoff_glide_speed + 0.1, "%.1f m/s is a jump" % fastest)


func test_shot_error_grows_under_pressure() -> void:
	var t: SimTuning = tuning()
	var s := SkaterState.new()
	s.facing = -PI * 0.5
	var spread: Array[float] = []
	for pressure: float in [0.0, 1.0]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1
		var total: float = 0.0
		for i: int in 300:
			total += absf(Shooting.release(s, Vector3.ZERO, Vector3(0, 0, -10), "wrist", pressure, t, rng).x)
		spread.append(total)
	check(spread[1] > spread[0] * 1.5, "spread %s" % [spread])


## Plays with nobody touching anything, so only the clock moves the game on.
func _run_out(sim: MatchSim, first_team_leads: bool) -> Dictionary[StringName, int]:
	var inputs: Array[SkaterInput] = _blank(sim)
	var seen: Dictionary[StringName, int] = {}
	if first_team_leads:
		sim.score[0] = 1
	for i: int in 60 * 120:
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			seen[e.type] = seen.get(e.type, 0) + 1
		if sim.phase == MatchSim.Phase.OVER:
			break
	return seen


func _short(config: MatchConfig) -> void:
	config.period_seconds = 6.0


func test_three_periods_then_the_leader_wins() -> void:
	var sim: MatchSim = _match_sim(5, _short)
	var seen: Dictionary[StringName, int] = _run_out(sim, true)
	check(sim.phase == MatchSim.Phase.OVER and seen.get(SimEvent.GAME_END, 0) == 1, "game did not end")
	check(seen.get(SimEvent.PERIOD_END, 0) == 3 and not sim.is_overtime(), "periods %s" % [seen])


func test_tie_goes_to_one_longer_overtime_and_can_end_tied() -> void:
	var sim: MatchSim = _match_sim(5, func(config: MatchConfig) -> void:
		_short.call(config)
		config.shootout_rounds = 0)
	var longest: float = 0.0
	var inputs: Array[SkaterInput] = _blank(sim)
	for i: int in 60 * 120:
		sim.tick(inputs)
		if sim.is_overtime():
			longest = maxf(longest, sim.clock)
		if sim.phase == MatchSim.Phase.OVER:
			break
	check(sim.phase == MatchSim.Phase.OVER and sim.is_overtime(), "no overtime")
	check(absf(longest - 9.0) < 0.1, "overtime lasted %f" % longest)
	check(sim.score[0] == sim.score[1], "score %s" % [sim.score])


func test_overtime_goal_ends_the_game() -> void:
	var sim: MatchSim = _match_sim(5, _short)
	var inputs: Array[SkaterInput] = _blank(sim)
	for i: int in 60 * 120:
		if sim.is_overtime() and sim.phase == MatchSim.Phase.PLAY and sim.score[0] == 0:
			sim.puck.pos = Vector3(0.6, 0.3, -sim.rink.goal_line_z() + 0.2)
			sim.puck.vel = Vector3(0, 0, -20)
			sim.puck.carrier = PuckState.NOBODY
		sim.tick(inputs)
		if sim.phase == MatchSim.Phase.OVER:
			break
	check(sim.phase == MatchSim.Phase.OVER and sim.score == [1, 0], "score %s phase %d" % [sim.score, sim.phase])


func test_nobody_can_carry_the_puck_into_his_own_net() -> void:
	var sim: MatchSim = _match_sim(5)
	sim.phase = MatchSim.Phase.PLAY
	sim.goalies[0].pos = Vector2(8, 20)
	var inputs: Array[SkaterInput] = _blank(sim)
	sim.skaters[0].pos = Vector2(0, 22)
	inputs[0].call_puck = true
	inputs[0].move = Vector2(0, 1)
	inputs[0].aim = Vector3(0, 0, 30)
	for i: int in 90:
		sim.tick(inputs)
		inputs[0].call_puck = false
	check(sim.score == [0, 0], "own goal: %s" % [sim.score])


func test_ai_games_repeat_exactly_from_their_seed() -> void:
	var ends: Array[Array] = []
	for run: int in 2:
		var sim: MatchSim = _match_sim(21)
		var inputs: Array[SkaterInput] = []
		inputs.resize(6)
		for i: int in 60 * 60:
			sim.tick(inputs)
		var end: Array = [sim.puck.pos, sim.puck.vel, sim.score.duplicate(), sim.clock]
		for s: SkaterState in sim.skaters:
			end.append(s.pos)
		ends.append(end)
	check(ends[0] == ends[1], "same seed gave two different games")


func test_a_won_draw_goes_back_to_the_defender_you_pick() -> void:
	for steer: float in [0.0, -1.0, 1.0]:
		var got: int = 0
		for seed_value: int in 12:
			var sim: MatchSim = match_sim(seed_value, load("res://tuning/match_5.tres") as MatchConfig)
			var inputs: Array[SkaterInput] = []
			inputs.resize(sim.skaters.size())
			inputs[0] = SkaterInput.new()
			var taker: int = -1
			var start: Vector2 = Vector2.ZERO
			for i: int in 60 * 8:
				inputs[0].shoot = sim.faceoff_timer < 0.0
				inputs[0].move = Vector2(steer, 0.0)
				sim.tick(inputs)
				for e: SimEvent in sim.events:
					if e.type == SimEvent.PASS and e.detail == "draw" and e.team == 0 and taker < 0:
						taker = e.other
						start = sim.skaters[taker].pos
						check(start.y > 5.0, "not a defender: %s" % start)
						check(steer == 0.0 or start.x * steer > 0.0, "the wrong side: %s" % start)
					elif e.type == SimEvent.PICKUP and taker >= 0:
						got += int(e.skater == taker)
						taker = 99
				if taker == 99:
					break
				if sim.phase == MatchSim.Phase.PLAY and taker < 0:
					taker = 99
		print("      stick %.0f: he got %d of 12 draws" % [steer, got])
		check(got >= 9, "he only got %d of 12" % got)
