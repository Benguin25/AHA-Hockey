@warning_ignore_start("untyped_declaration")
extends TestCase
## Powerups: how they are earned, who gets them and what each one does.


func _sim(kind: int = Powers.Kind.NONE) -> MatchSim:
	var config: MatchConfig = (load("res://tuning/match.tres") as MatchConfig).duplicate() as MatchConfig
	config.powerups = true
	var sim: MatchSim = match_sim(3, config)
	sim.phase = MatchSim.Phase.PLAY
	var places := PackedVector2Array()
	for s: SkaterState in sim.skaters:
		places.append(Vector2(-9.0 + s.id * 2.5, 9.0))
	sim.arrange(places, PuckState.NOBODY)
	sim.powers.ready[0] = kind
	return sim


func _idle(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		inputs.append(SkaterInput.new())
	return inputs


func _press(sim: MatchSim, id: int = 0) -> void:
	var inputs: Array[SkaterInput] = _idle(sim)
	inputs[id].power = true
	sim.tick(inputs)


func test_nobody_has_them_unless_they_are_on() -> void:
	check(match_sim().powers == null, "powerups without asking")


func test_a_full_meter_gives_one_and_the_button_uses_it() -> void:
	var sim: MatchSim = _sim()
	sim.powers.meter[0] = 0.99
	sim.tick(_idle(sim))
	check(sim.powers.ready[0] == Powers.Kind.NONE, "it came by itself")
	sim.events.clear()
	sim.emit(SimEvent.SAVE, Vector3.ZERO, -1, 10.0, "pads", 0)
	sim.powers.step(sim, _idle(sim))
	check(sim.powers.ready[0] != Powers.Kind.NONE, "a full meter gave nothing")
	check(sim.powers.ready[1] == Powers.Kind.NONE, "the other team got one too")
	sim.powers.ready[0] = Powers.Kind.SPEED
	_press(sim, 1)
	check(Powers.has(sim.skaters[1], Powers.Kind.SPEED), "he pressed it and nothing happened")
	check(sim.powers.ready[0] == Powers.Kind.NONE and sim.powers.meter[0] < 0.1, "it is still there")
	for i: int in ceili(sim.tuning.power_speed_time / MatchSim.DT) + 1:
		sim.tick(_idle(sim))
	check(sim.skaters[1].power == Powers.Kind.NONE, "it never ends")


func test_speed_is_faster() -> void:
	var fastest: Array[float] = [0.0, 0.0]
	for turn: int in 2:
		var sim: MatchSim = _sim(Powers.Kind.SPEED if turn == 1 else Powers.Kind.NONE)
		_press(sim)
		for i: int in 150:
			var inputs: Array[SkaterInput] = _idle(sim)
			inputs[0].move = Vector2(0, -1)
			inputs[0].sprint = true
			sim.tick(inputs)
			fastest[turn] = maxf(fastest[turn], sim.skaters[0].vel.length())
	check(fastest[1] > fastest[0] * 1.2, "%f against %f" % [fastest[1], fastest[0]])


func _run_into(kind: int) -> MatchSim:
	var sim: MatchSim = _sim(kind)
	if kind != Powers.Kind.NONE:
		_press(sim)
	var me: SkaterState = sim.skaters[0]
	var foe: SkaterState = sim.skaters[3]
	me.pos = Vector2(0, 0)
	foe.pos = Vector2(0, -1.2)
	foe.vel = Vector2(0, 7.5)
	foe.check_left = 0.4
	sim._give_puck(me)
	for i: int in 20:
		sim.tick(_idle(sim))
	return sim


func test_nobody_knocks_over_an_invincible_man() -> void:
	check(_run_into(Powers.Kind.NONE).skaters[0].stun_left > 0.0, "the check did nothing to an ordinary man")
	for kind: int in [Powers.Kind.INVINCIBLE, Powers.Kind.GIANT]:
		var sim: MatchSim = _run_into(kind)
		check(sim.skaters[0].stun_left == 0.0, "%s went down" % Powers.NAMES[kind])
		check(sim.puck.carrier == 0, "%s lost the puck" % Powers.NAMES[kind])
		check(sim.skaters[3].stun_left > 0.0, "whoever ran into %s stayed up" % Powers.NAMES[kind])
		check(sim.ref.delayed.is_empty() and sim.ref.penalties.is_empty(), "%s got a penalty" % Powers.NAMES[kind])


func test_a_mega_shot_takes_the_goalie_with_it() -> void:
	var sim: MatchSim = _sim(Powers.Kind.SHOT)
	_press(sim)
	var me: SkaterState = sim.skaters[0]
	var line: float = sim.rink.goal_line_z() * MatchSim.attack_dir(0)
	me.pos = Vector2(0, line * 0.6)
	sim.puck.carrier = me.id
	sim.tick(_idle(sim))
	sim._shoot(me, Vector3(sim.goalies[1].pos.x, 0.3, line), "wrist")
	check(sim.puck.vel.length() > sim.tuning.slap_speed_max * 1.2, "only %f" % sim.puck.vel.length())
	check(me.power == Powers.Kind.NONE, "he has another one")
	var down: bool = false
	for i: int in 60:
		sim.tick(_idle(sim))
		down = down or sim.goalies[1].knocked_left > 0.0 or sim.score[0] > 0
	check(down, "the goalie just stood there")


func test_a_tiny_goalie_covers_less_until_a_goal() -> void:
	var sim: MatchSim = _sim(Powers.Kind.TINY)
	var before: float = sim.goalies[1].parts[0].b.y
	_press(sim)
	sim.tick(_idle(sim))
	check(sim.goalies[1].parts[0].b.y < before * 0.7, "he is still %f tall" % sim.goalies[1].parts[0].b.y)
	check(sim.goalies[0].tiny_left == 0.0, "his own goalie shrank")
	sim.events.clear()
	sim.emit(SimEvent.GOAL, Vector3.ZERO, 0, 20.0, "", 0)
	sim.powers.step(sim, _idle(sim))
	check(sim.goalies[1].tiny_left == 0.0, "still tiny after a goal")


func test_the_computer_leaves_it_to_the_person_on_its_team() -> void:
	var sim: MatchSim = _sim(Powers.Kind.SPEED)
	sim.powers.ready[1] = Powers.Kind.SPEED
	for id: int in [1, 4]:
		sim.puck.carrier = id
		sim.played.assign([true, false, false, false, false, false])
		check(Powers.wants(sim, sim.skaters[id]) == (id == 4), "%d is wrong" % id)


func test_a_friend_sees_it() -> void:
	var sim: MatchSim = _sim(Powers.Kind.GIANT)
	_press(sim)
	sim.powers.ready[1] = Powers.Kind.TINY
	sim.powers.meter[0] = 0.4
	sim.goalies[0].tiny_left = 5.0
	var p := Packet.new()
	Snapshot.write(p, sim, [0] as Array[int], 0, 0)
	for turned: bool in [false, true]:
		var side := Side.new(turned, [3, 3])
		var n: Snapshot = Snapshot.read(Packet.from(p.bytes), side, sim.tuning)
		check(n != null, "it did not arrive")
		if n == null:
			return
		check(n.skaters[side.skater(0)].power == Powers.Kind.GIANT and n.skaters[side.skater(0)].power_left > 5.0, "the giant is lost")
		check(n.powers.ready[side.team(1)] == Powers.Kind.TINY and absf(n.powers.meter[side.team(0)] - 0.4) < 0.01, "the meters are lost")
		check(n.goalies[side.team(0)].tiny_left > 4.9, "the goalie is his own size")
