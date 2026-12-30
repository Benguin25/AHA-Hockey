extends TestCase
## A person is the referee: what he calls counts, and what he does not is not called.


## A game between computers with a referee who is a person.
static func game(style: Whistle.Style, lines: bool, seed_value: int, file: String = "match", minutes: float = 3.0) -> MatchSim:
	var config: MatchConfig = (load("res://tuning/%s.tres" % file) as MatchConfig).duplicate() as MatchConfig
	config.period_seconds = minutes * 60.0
	config.ref_strictness = 1.0
	config.late_hits = MatchConfig.LateHits.FREE
	config.offside = lines
	config.icing = lines
	var level: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var rules: RefTuning = load("res://tuning/ref.tres") as RefTuning
	var loose: SimTuning = (load("res://tuning/sim.tres") as SimTuning).duplicate() as SimTuning
	Whistle.loosen(loose, rules)
	var sim := MatchSim.new(load(config.rink_file) as RinkSpec, loose, config, seed_value, [level, level], load(config.ai_file) as AiTuning)
	sim.whistle = Whistle.new(style, lines, rules)
	return sim


static func nobody(sim: MatchSim) -> Array[SkaterInput]:
	var none: Array[SkaterInput] = []
	none.resize(sim.skaters.size())
	return none


func until(sim: MatchSim, phase: MatchSim.Phase, most: int = 2000) -> void:
	while sim.phase != phase and most > 0:
		sim.tick(nobody(sim))
		most -= 1


func hit(sim: MatchSim) -> SkaterState:
	var by: SkaterState = sim.active[0]
	var on: SkaterState = null
	for s: SkaterState in sim.active:
		if s.team != by.team:
			on = s
	sim.ref.foul(sim, "tripping", by, on, false)
	return by


func test_nothing_is_called_unless_he_does() -> void:
	var sim: MatchSim = game(Whistle.Style.SKATE, true, 3)
	until(sim, MatchSim.Phase.PLAY)
	hit(sim)
	check(sim.ref.delayed.is_empty() and sim.whistle.open.size() == 1, "the computer called it")
	while sim.whistle.missed == 0 and sim.tick_count < 4000:
		sim.tick(nobody(sim))
		check(sim.ref.penalties.is_empty(), "somebody sits for it")
	check(sim.whistle.missed >= 1 and sim.whistle.percent() < 75, "he missed it and nobody noticed")


func test_a_right_call() -> void:
	var sim: MatchSim = game(Whistle.Style.SKATE, true, 3)
	until(sim, MatchSim.Phase.PLAY)
	var by: SkaterState = hit(sim)
	var input := RefInput.new()
	input.whistle = true
	sim.tick(nobody(sim), input)
	check(sim.phase == MatchSim.Phase.DEAD and sim.whistle.asking, "the whistle does not stop play")
	for i: int in 30:
		sim.tick(nobody(sim), RefInput.new())
	check(sim.phase == MatchSim.Phase.DEAD, "nobody waits for what it was")
	input = RefInput.new()
	input.choice = by.team + 1
	sim.tick(nobody(sim), input)
	sim.tick(nobody(sim), input)
	check(sim.whistle.right == 1 and sim.whistle.wrong == 0 and sim.ref.penalties.size() == 1 and sim.ref.penalties[0].skater == by.id, "it did not count")
	until(sim, MatchSim.Phase.FACEOFF)
	check(by.place == SkaterState.Place.BOX and sim.count_of(by.team) < sim.count_of(1 - by.team), "he is not in the box")


func test_a_wrong_call_counts_too_and_they_come_to_yell() -> void:
	var sim: MatchSim = game(Whistle.Style.SKATE, true, 5)
	until(sim, MatchSim.Phase.PLAY)
	sim.whistle.open.clear()
	var input := RefInput.new()
	input.whistle = true
	sim.tick(nobody(sim), input)
	var yelled: bool = false
	var near: float = 99.0
	input = RefInput.new()
	input.choice = 2
	for i: int in 400:
		sim.tick(nobody(sim), input)
		for e: SimEvent in sim.events:
			yelled = yelled or e.type == SimEvent.REF_YELL
		if sim.phase == MatchSim.Phase.DEAD:
			for s: SkaterState in sim.active:
				if s.team == 1:
					near = minf(near, s.pos.distance_to(sim.whistle.body.pos))
	check(sim.whistle.wrong == 1 and sim.ref.penalties.size() >= 1 and sim.ref.penalties[0].team == 1, "a wrong call has to count")
	check(yelled and near < 4.0, "nobody comes to yell at him: %.1f m" % near)


## He can flatten a player, and it costs him nothing.
func test_he_hits_a_player() -> void:
	var sim: MatchSim = game(Whistle.Style.SKATE, false, 5)
	until(sim, MatchSim.Phase.PLAY)
	var man: SkaterState = sim.active[1]
	man.vel = Vector2.ZERO
	sim.whistle.body.pos = man.pos + Vector2(0.0, 2.0)
	sim.whistle.body.vel = Vector2(0.0, -7.0)
	var before: Array[int] = [sim.whistle.right, sim.whistle.wrong]
	var input := RefInput.new()
	input.skate.move = Vector2.UP
	input.skate.shoot = true
	var hit: bool = false
	for i: int in 30:
		sim.tick(nobody(sim), input)
		hit = hit or sim.events.any(func(e: SimEvent) -> bool: return e.type == SimEvent.REF_HIT and e.skater == man.id)
		input.skate.shoot = i < 1
	check(hit, "he went right past him")
	check(sim.whistle.right == before[0] and sim.whistle.wrong == before[1] and sim.phase == MatchSim.Phase.PLAY, "it counted as a call")


func test_he_gets_knocked_over() -> void:
	var sim: MatchSim = game(Whistle.Style.SKATE, false, 5)
	until(sim, MatchSim.Phase.PLAY)
	var man: SkaterState = sim.active[1]
	sim.whistle.body.pos = man.pos + Vector2(0.0, 0.9)
	man.vel = Vector2(0.0, 9.0)
	sim.tick(nobody(sim))
	check(sim.whistle.body.down and sim.events.any(func(e: SimEvent) -> bool: return e.type == SimEvent.REF_DOWN), "he stands like a tree")
	for i: int in 150:
		sim.tick(nobody(sim))
	check(not sim.whistle.body.down, "he never gets up")


## Whole games with somebody who always answers something. They have to end, and the same
## seed and answers have to give the same game.
func test_whole_games() -> void:
	for style: Whistle.Style in [Whistle.Style.SKATE, Whistle.Style.ASK]:
		var before: String = ""
		for turn: int in 2:
			var sim: MatchSim = game(style, true, 11, "match", 0.5)
			var guard: int = 0
			while sim.phase != MatchSim.Phase.OVER and guard < 90000:
				guard += 1
				var input := RefInput.new()
				input.skate.move = Vector2.from_angle(guard * 0.01)
				input.whistle = guard % 900 < 5
				input.choice = 1 + guard / 100 % 4 if guard % 100 < 10 else 0
				sim.tick(nobody(sim), input)
				if sim.whistle.body != null:
					check(sim.whistle.body.pos.is_finite() and sim.rink.boards_distance(sim.whistle.body.pos) < 0.1, "he left the rink")
			check(sim.phase == MatchSim.Phase.OVER, "the game never ends")
			var after: String = "%s %d %d %d %s" % [sim.score, sim.whistle.right, sim.whistle.wrong, sim.whistle.missed, sim.puck.pos]
			check(before == "" or before == after, "%s is not %s" % [after, before])
			before = after
		print("      %s: %s" % [Whistle.Style.keys()[style], before])
