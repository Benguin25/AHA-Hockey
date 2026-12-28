extends TestCase
## One press does one whole move, and the puck stays with him.


func _blank(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for i: int in sim.skaters.size():
		inputs.append(SkaterInput.new())
	return inputs


func _rush(speed: float) -> MatchSim:
	var sim: MatchSim = practice_sim()
	var s: SkaterState = sim.skaters[0]
	s.pos = Vector2(0, 14)
	s.facing = -PI * 0.5
	s.vel = Vector2(0, -speed)
	var inputs: Array[SkaterInput] = _blank(sim)
	inputs[0].call_puck = true
	inputs[0].aim = Vector3(0, 0, -27)
	inputs[0].move = Vector2(0, -1)
	sim.tick(inputs)
	inputs[0].call_puck = false
	for i: int in 20:
		sim.tick(inputs)
	return sim


func test_every_move_keeps_the_puck_at_any_speed_and_side() -> void:
	for kind: int in 4:
		for speed: float in [0.0, 5.0, 8.0]:
			for side: float in [-1.0, 1.0]:
				var sim: MatchSim = _rush(speed)
				var s: SkaterState = sim.skaters[0]
				var inputs: Array[SkaterInput] = _blank(sim)
				inputs[0].aim = Vector3(0, 0, -27)
				inputs[0].move = Vector2(side, -1).normalized()
				inputs[0].deke = kind == Dekes.Kind.DEKE
				inputs[0].toe_drag = kind == Dekes.Kind.TOE_DRAG
				inputs[0].spin = kind == Dekes.Kind.SPIN
				inputs[0].one_hand = kind == Dekes.Kind.ONE_HAND
				var turned: float = 0.0
				var last: float = s.facing
				var moves: int = 0
				for i: int in 60:
					sim.tick(inputs)
					if s.deke_left > 0.0:
						turned += angle_difference(last, s.facing)
					last = s.facing
					for e: SimEvent in sim.events:
						moves += int(e.type == SimEvent.DEKE and e.detail == Dekes.NAMES[kind])
				var name: String = "%s at %.0f m/s, side %.0f" % [Dekes.NAMES[kind], speed, side]
				check(sim.puck.carrier == 0, "%s lost the puck" % name)
				check(moves == 1, "%s happened %d times from one press" % [name, moves])
				check(s.deke_side == side, "%s went the wrong way" % name)
				if kind == Dekes.Kind.SPIN:
					check(absf(turned) > 5.5, "%s only turned %.1f" % [name, turned])


func test_moves_make_the_puck_harder_to_poke() -> void:
	var lost: Array[int] = [0, 0]
	for moving: int in 2:
		for i: int in 200:
			var sim: MatchSim = match_sim(i)
			sim.phase = MatchSim.Phase.PLAY
			for s: SkaterState in sim.skaters:
				s.pos = Vector2(-10 + s.id * 4, 20)
			sim.skaters[0].pos = Vector2.ZERO
			sim.skaters[0].facing = -PI * 0.5
			sim.skaters[3].pos = Vector2(0, -2.3)
			sim.skaters[3].facing = PI * 0.5
			var inputs: Array[SkaterInput] = _blank(sim)
			inputs[0].aim = Vector3(0, 0, -20)
			inputs[0].call_puck = true
			sim.tick(inputs)
			inputs[0].call_puck = false
			inputs[0].toe_drag = moving == 1
			sim.tick(inputs)
			inputs[3].deke = true
			for k: int in 20:
				sim.tick(inputs)
			lost[moving] += int(sim.puck.carrier != 0)
	print("      pokes that worked: standing %d, during a toe drag %d of 200" % lost)
	check(lost[1] < lost[0] * 0.6, "a toe drag does not protect the puck")


func test_holding_backwards_skates_backwards() -> void:
	for with_puck: bool in [false, true]:
		var sim: MatchSim = practice_sim()
		var s: SkaterState = sim.skaters[0]
		s.pos = Vector2(2.5, -5)
		s.facing = -PI * 0.5
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[0].call_puck = with_puck
		inputs[0].aim = Vector3(0, 0, -27)
		sim.tick(inputs)
		inputs[0].call_puck = false
		inputs[0].backward = true
		inputs[0].sprint = true
		inputs[0].move = Vector2(0, 1)
		for i: int in 90:
			sim.tick(inputs)
		check(s.vel.y > 5.0 and s.facing_dir().y < -0.9, "puck %s: going %s, facing %s" % [with_puck, s.vel, s.facing_dir()])
		check(sim.puck.carrier == (0 if with_puck else PuckState.NOBODY), "puck %s changed hands" % with_puck)
