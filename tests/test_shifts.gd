extends TestCase
## Line changes: who is on, who rests, and that nobody is ever on twice.


func lines_sim(size: int, seed_value: int = 1) -> MatchSim:
	var config: MatchConfig = ProLines.fit((load(GameSettings.CONFIGS[0 if size == 3 else 1]) as MatchConfig).duplicate() as MatchConfig)
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var sim := MatchSim.new(load(config.rink_file) as RinkSpec, tuning(), config, seed_value, [pro, pro] as Array[AiLevel], load(config.ai_file) as AiTuning)
	var men: Array[PackedInt32Array] = []
	for man: int in config.dressed:
		men.append(PackedInt32Array([75, 75, 75, 75, 75, 75]))
	sim.set_skills([men, men], [PackedInt32Array([75, 75, 75]), PackedInt32Array([75, 75, 75])])
	var backs := PackedInt32Array([12, 13, 14, 15, 16, 17])
	sim.set_lines([ProLines.draw_up(men, backs, size), ProLines.draw_up(men, backs, size)])
	return sim


func nobody(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	return inputs


func test_whole_games_with_lines_3() -> void:
	_whole_games(3)


func test_whole_games_with_lines_5() -> void:
	_whole_games(5)


## Who plays how much is judged over both games: in one, two pairs can come out level.
func _whole_games(size: int) -> void:
	var played: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	for seed_value: int in [3, 4]:
		var sim: MatchSim = lines_sim(size, seed_value)
		if size == 5:
			# A pair with a hurt man hardly plays. The other size has injuries.
			sim.tuning.injury_chance = 0.0
		var inputs: Array[SkaterInput] = nobody(sim)
		var ice: Dictionary[Vector2i, float] = {}
		var changes: int = 0
		var flying: int = 0
		while sim.phase != MatchSim.Phase.OVER and sim.tick_count < 60 * 60 * 40:
			sim.tick(inputs)
			var seen: Dictionary[Vector2i, bool] = {}
			for s: SkaterState in sim.skaters:
				if s.id in sim.extras and s.place == SkaterState.Place.BENCH:
					# Nobody is him until his goalie goes off.
					continue
				var who := Vector2i(s.team, s.man)
				check(not seen.has(who), "man %s is on twice" % who)
				seen[who] = true
				if s.place == SkaterState.Place.ICE and sim.phase == MatchSim.Phase.PLAY:
					ice[who] = ice.get(who, 0.0) + MatchSim.DT
			for e: SimEvent in sim.events:
				if e.type == SimEvent.LINE_CHANGE:
					changes += 1
					flying += int(e.detail == "")
		check(sim.phase == MatchSim.Phase.OVER, "the game never ended")
		var regulars: int = (4 * 2 + 3) if size == 3 else 18
		check(ice.size() >= regulars * 2, "only %d men played" % ice.size())
		check(flying > 10, "%d of %d changes were during play" % [flying, changes])
		for unit: int in sim.shifts.benches[0].units.size():
			var u: Shifts.Unit = sim.shifts.benches[0].units[unit]
			var share: Array[int] = []
			for line: PackedInt32Array in u.lines:
				var sum: float = 0.0
				for man: int in line:
					sum += ice.get(Vector2i(0, man), 0.0)
				share.append(roundi(sum / line.size()))
			check(share[-1] > 70, "the last line hardly played: %s" % [share])
			print("      %d a side: %d changes, %d during play, seconds a man by line %s" % [size, changes, flying, share])
			if Array(u.lines[0]).any(func(man: int) -> bool: return Vector2i(0, man) in sim.unfit):
				# Without one of its men the first line hardly plays, so this game says nothing.
				continue
			if played[unit].is_empty():
				played[unit] = PackedInt32Array(share)
			else:
				for i: int in share.size():
					played[unit][i] += share[i]
	for share: PackedInt32Array in played:
		check(not share.is_empty() and share[0] > share[-1], "the first line did not play most: %s" % [share])


func test_he_goes_off_when_he_wants_to() -> void:
	var sim: MatchSim = lines_sim(3)
	var inputs: Array[SkaterInput] = nobody(sim)
	while sim.phase != MatchSim.Phase.PLAY:
		sim.tick(inputs)
	var me: SkaterState = sim.skaters[1]
	var was: int = me.man
	for i: int in 900:
		var input := SkaterInput.new()
		input.change = i < 5
		input.move = (sim.bench_spot(me) - me.pos).limit_length(1.0)
		inputs[1] = input
		sim.tick(inputs)
		if me.man != was:
			break
	check(me.man != was, "he never got off")
	check(sim.shifts.benches[0].energy[was] < 1.0, "he did not get tired")
	inputs[1] = null
	var now: int = me.man
	for i: int in 120:
		sim.tick(inputs)
	check(me.man == now or sim.phase != MatchSim.Phase.PLAY, "his man was called straight back")


## One press and he skates there without any help. Another press and he stays.
func test_he_skates_off_by_himself() -> void:
	for again: bool in [false, true]:
		var sim: MatchSim = lines_sim(3)
		var inputs: Array[SkaterInput] = nobody(sim)
		while sim.phase != MatchSim.Phase.PLAY:
			sim.tick(inputs)
		var me: SkaterState = sim.skaters[1]
		var was: int = me.man
		var off: bool = false
		for i: int in 900:
			var input := SkaterInput.new()
			input.change = i < 5 or again and i in [20, 21]
			inputs[1] = input
			sim.tick(inputs)
			off = off or me.man != was
			if off or again and i > 200:
				break
		check(off != again, "pressed again %s: off %s" % [again, off])


func test_staying_out_makes_you_slow() -> void:
	var sim: MatchSim = lines_sim(3)
	var me: SkaterState = sim.skaters[0]
	var input := SkaterInput.new()
	input.move = Vector2.RIGHT
	var fresh: float = _top_speed(me, input, sim)
	me.energy = 0.0
	check(_top_speed(me, input, sim) < fresh * 0.9, "a tired man is as fast as ever")
	check(me.stamina <= sim.tuning.tired_stamina + 0.001, "a tired man can sprint on")


func _top_speed(s: SkaterState, input: SkaterInput, sim: MatchSim) -> float:
	s.vel = Vector2.ZERO
	for i: int in 240:
		Skating.step(s, input, sim.puck, sim.tuning, MatchSim.DT)
	return s.vel.length()


func test_a_shout_is_heard() -> void:
	var with: int = 0
	var without: int = 0
	for calls: bool in [true, false]:
		for seed_value: int in 6:
			var sim: MatchSim = lines_sim(5, seed_value + 20)
			var inputs: Array[SkaterInput] = nobody(sim)
			for i: int in 60 * 150:
				sim.skaters[1].wants_puck = 1.0 if calls else 0.0
				sim.tick(inputs)
				for e: SimEvent in sim.events:
					if e.type == SimEvent.PASS and e.other == 1:
						with += int(calls)
						without += int(not calls)
	print("      passes to him: %d with shouting, %d without" % [with, without])
	check(with > without, "shouting did not help: %d and %d" % [with, without])
