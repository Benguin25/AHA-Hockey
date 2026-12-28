extends TestCase
## The scorer picks his celebration and his teammates come to him.


func _blank(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	return inputs


## Skater 0 has just scored at the far end.
func _scored(seed_value: int = 1) -> MatchSim:
	var sim: MatchSim = match_sim(seed_value)
	sim.arrange(PackedVector2Array([Vector2(3, -17), Vector2(-5, -8), Vector2(6, 2), Vector2(-3, -20), Vector2(2, -13), Vector2(-1, -10)]), PuckState.NOBODY)
	sim.skaters[0].vel = Vector2(-3, -5)
	sim.puck.last_touch = 0
	sim.puck.pos = Vector3(0.3, 0.3, -sim.rink.goal_line_z() - 0.4)
	sim.events.clear()
	sim._score_goal(-1)
	return sim


func _picked(sim: MatchSim, inputs: Array[SkaterInput], ticks: int) -> int:
	for i: int in ticks:
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.CELLY:
				check(e.skater == sim.star, "somebody else celebrates")
				return int(e.power)
	return 0


func test_the_number_pressed_is_the_one_he_does() -> void:
	for kind: int in range(1, Celly.COUNT + 1):
		# From any seat on his team.
		var sim: MatchSim = _scored()
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[kind % 3] = SkaterInput.new()
		inputs[kind % 3].celly = kind
		check(_picked(sim, inputs, 5) == kind, "pressed %d, got %d" % [kind, sim.celly])


func test_the_other_team_cannot_pick_and_nothing_pressed_is_random() -> void:
	var seen: Dictionary[int, bool] = {}
	for seed_value: int in 24:
		var sim: MatchSim = _scored(seed_value + 1)
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[4] = SkaterInput.new()
		inputs[4].celly = 2
		inputs[1] = SkaterInput.new() if seed_value % 2 == 0 else null
		var wait: float = sim.tuning.celly_wait if seed_value % 2 == 0 else sim.tuning.celly_wait_computer
		var early: int = _picked(sim, inputs, int(wait * 60.0) - 2)
		check(early == 0, "picked before the time was up")
		var got: int = _picked(sim, inputs, 5)
		check(got >= 1 and got <= Celly.COUNT, "nothing was picked")
		seen[got] = true
	check(seen.size() == Celly.COUNT, "only %s ever came up" % [seen.keys()])


func test_teammates_mob_him_and_the_game_goes_on() -> void:
	var sim: MatchSim = _scored()
	var inputs: Array[SkaterInput] = _blank(sim)
	for i: int in 600:
		sim.tick(inputs)
		if sim.dead_timer < 0.6:
			break
	var star: SkaterState = sim.skaters[0]
	check(star.vel.length() < 0.5, "he never stopped")
	for id: int in [1, 2]:
		check(sim.skaters[id].pos.distance_to(star.pos) < 2.2, "teammate %d is %.1f m away" % [id, sim.skaters[id].pos.distance_to(star.pos)])
	for i: int in 60:
		sim.tick(inputs)
	check(sim.phase == MatchSim.Phase.FACEOFF and sim.star == -1, "no faceoff after it")


func test_an_early_pick_does_not_make_the_stop_longer() -> void:
	for wait: int in [5, 200]:
		var sim: MatchSim = _scored()
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[0] = SkaterInput.new()
		_picked(sim, inputs, wait)
		inputs[0].celly = 3
		check(_picked(sim, inputs, 3) == 3, "the pick did not count after %d ticks" % wait)
		check(absf(sim.dead_timer - sim.tuning.celly_show) < 0.1, "%.1f s left after picking" % sim.dead_timer)


func test_the_pick_crosses_the_network() -> void:
	var input := SkaterInput.new()
	input.celly = 4
	input.shoot = true
	input.spin = true
	var p := Packet.new()
	var side := Side.new(false, [3, 3])
	InputFrame.take(input, false, InputFrame.new()).write(p, side)
	var back: InputFrame = InputFrame.read(Packet.from(p.bytes), 1)
	check(back.celly == 4 and back.down[InputFrame.Press.SHOOT] and back.down[InputFrame.Press.SPIN], "came out as %d" % back.celly)


## The captured movements are not in the public repo.
func test_everything_plays_without_the_captured_files() -> void:
	var kept: Dictionary[String, Mocap] = Mocap._loaded.duplicate()
	for title: String in ["cheering", "victory", "guitar_playing", "gangnam_style", "stylish_flip", "rallying", "excited", "defeat", "defeated",
			"fighting_idle", "knocked_out", "getting_up_from_back"]:
		Mocap._loaded[title] = null
	check(ClipPlayer.take("cheering") == null, "a missing clip was found")
	var clips := ClipPlayer.new()
	check(not clips.start([ClipPlayer.take("cheering")]) and not clips.playing(), "started a missing clip")
	Mocap._loaded = kept
