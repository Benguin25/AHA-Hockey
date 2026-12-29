extends TestCase
## Offside, icing and the 5-on-5 rink and lineup.


func _five(change: Callable = Callable()) -> MatchSim:
	var config: MatchConfig = (load("res://tuning/match_5.tres") as MatchConfig).duplicate() as MatchConfig
	if change.is_valid():
		change.call(config)
	var sim: MatchSim = match_sim(1, config, load(config.rink_file) as RinkSpec)
	sim.phase = MatchSim.Phase.PLAY
	# Everyone out of the way in his own half, team 0 attacking -z.
	for s: SkaterState in sim.skaters:
		s.pos = Vector2(-10 + (s.id % 5) * 5, 12.0 if s.team == 0 else 5.0)
	return sim


func _blank(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		inputs.append(SkaterInput.new())
	return inputs


## Runs until something is whistled. Returns why, or "".
func _whistle(sim: MatchSim, inputs: Array[SkaterInput], seconds: float) -> String:
	for i: int in roundi(seconds * 60.0):
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.WHISTLE:
				return e.detail
	return ""


func _carry_in(sim: MatchSim, mate_at: Vector2) -> String:
	var line: float = sim.rink.blue_line_z()
	sim.skaters[0].pos = Vector2(0, -line + 3.0)
	sim.skaters[1].pos = mate_at
	var inputs: Array[SkaterInput] = _blank(sim)
	inputs[0].call_puck = true
	inputs[0].move = Vector2(0, -1)
	sim.tick(inputs)
	inputs[0].call_puck = false
	return _whistle(sim, inputs, 1.5)


func test_offside_only_with_a_teammate_ahead_and_only_when_on() -> void:
	check(_carry_in(_five(), Vector2(6, -16)) == "offside", "a teammate waiting in there was fine")
	check(_carry_in(_five(), Vector2(6, 0)) == "", "called with nobody ahead")
	check(_carry_in(_five(func(c: MatchConfig) -> void: c.offside = false), Vector2(6, -16)) == "", "called while it is off")


func test_dumping_it_in_waits_for_them_to_come_out() -> void:
	for leaves: bool in [false, true]:
		var sim: MatchSim = _five()
		sim.skaters[1].pos = Vector2(6, -11)
		sim.puck.pos = sim.on_ice(Vector2(-4, -6))
		sim.puck.vel = Vector3(0, 0, -15)
		sim.puck.last_touch = 0
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[1].move = Vector2(0, 1) if leaves else Vector2.ZERO
		check(_whistle(sim, inputs, 0.9) == "", "whistled a dump-in at once")
		check(sim.ref.offside[0] != leaves, "delayed offside is %s with him gone %s" % [sim.ref.offside[0], leaves])
		inputs[1].move = Vector2.ZERO
		inputs[0].call_puck = true
		sim.skaters[0].pos = Vector2(-4, -14)
		check((_whistle(sim, inputs, 0.1) == "offside") != leaves, "touching it with him gone %s" % leaves)


func test_icing_and_the_ways_out_of_it() -> void:
	for how: String in ["icing", "past centre", "race won", "short-handed", "off"]:
		var sim: MatchSim = _five(func(c: MatchConfig) -> void: c.icing = how != "off")
		if how == "short-handed":
			sim.ref.penalties.append(Penalty.new(4, 0, "tripping", 60.0, false))
			sim.skaters[4].place = SkaterState.Place.BOX
			sim.count_players()
		sim.skaters[6].pos = Vector2(-3, -15)
		if how == "race won":
			sim.skaters[1].pos = Vector2(5, -26)
		sim.skaters[0].pos = Vector2(8, -3 if how == "past centre" else 4)
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[0].call_puck = true
		inputs[0].aim = Vector3(9, 0, -40)
		sim.tick(inputs)
		inputs[0].call_puck = false
		inputs[0].shoot = true
		sim.tick(inputs)
		sim.tick(inputs)
		inputs[0].shoot = false
		var got: String = _whistle(sim, inputs, 4.0)
		check(got == ("icing" if how == "icing" else ""), "%s: whistle '%s'" % [how, got])
		if how == "icing":
			check(sim.faceoff_spot.y > 15.0, "the faceoff should be in his own end: %s" % sim.faceoff_spot)


func test_five_line_up_on_every_dot_without_touching() -> void:
	var sim: MatchSim = _five()
	check(sim.rink.width > 29.0 and sim.rink.length == rink().length, "not the wide rink")
	for spot: Vector2 in [Vector2.ZERO, sim.rink.nearest_dot(Vector2(9, 26)), sim.rink.nearest_dot(Vector2(-9, -26)), sim.rink.nearest_dot(Vector2(9, 5))]:
		sim._set_faceoff(spot)
		for a: SkaterState in sim.active:
			check(sim.rink.boards_distance(a.pos) < -sim.tuning.skater_radius + 0.01, "in the boards at %s" % spot)
			for b: SkaterState in sim.active:
				if a.id < b.id:
					check(a.pos.distance_to(b.pos) > sim.tuning.skater_radius * 2.0, "%d and %d overlap at %s" % [a.id, b.id, spot])


func test_winning_a_draw_in_their_zone_is_not_offside() -> void:
	for team: int in 2:
		for real: bool in [false, true]:
			var sim: MatchSim = _five()
			var spot: Vector2 = sim.rink.nearest_dot(Vector2(7, 20 * MatchSim.attack_dir(team)))
			sim.blow(0.1, spot, "test")
			var inputs: Array[SkaterInput] = _blank(sim)
			for i: int in 30:
				sim.tick(inputs)
			check(sim.phase == MatchSim.Phase.FACEOFF, "no faceoff was set")
			var centre: int = sim.centre_of(team).id
			for i: int in 200:
				inputs[centre].shoot = sim.faceoff_timer <= 0.0
				sim.tick(inputs)
				if sim.phase == MatchSim.Phase.PLAY:
					break
			# The draw goes back to a teammate, who holds it with everyone in there.
			inputs = _blank(sim)
			if real:
				inputs[centre + 1].call_puck = true
			check(_whistle(sim, inputs, 1.0) == "", "team %d was offside off its own draw" % team)
