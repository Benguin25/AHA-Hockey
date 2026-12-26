extends TestCase
## A stick touching the puck is not the same as having it.


func _blank(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for i: int in sim.skaters.size():
		inputs.append(SkaterInput.new())
	return inputs


## Skater 0 faces up the ice and a puck comes straight at his stick. Says what happened first.
func _send(seed_value: int, speed: float, meant: bool, at_body: bool = false) -> SimEvent:
	var sim: MatchSim = practice_sim(seed_value)
	sim.skaters[1].pos = Vector2(-9, 20)
	sim.skaters[2].pos = Vector2(9, 20)
	var me: SkaterState = sim.skaters[0]
	me.pos = Vector2.ZERO
	me.facing = -PI * 0.5
	var target: Vector2 = me.pos if at_body else Skating.blade(me, sim.tuning)
	sim.puck.pos = Vector3(target.x + (2.0 if at_body else 0.0), sim.tuning.puck_half_height, target.y - (0.0 if at_body else 8.0))
	sim.puck.vel = Vector3(-speed, 0, 0) if at_body else Vector3(0, 0, speed)
	if meant:
		sim.puck.pass_from = 1
		sim.puck.pass_team = 0
		sim.puck.pass_target = 0
	var inputs: Array[SkaterInput] = _blank(sim)
	for i: int in 60:
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			if e.skater == 0 and e.type in [SimEvent.PICKUP, SimEvent.TOUCH, SimEvent.BODY]:
				return e
	return null


func _shares(speed: float, meant: bool) -> Dictionary[String, float]:
	var seen: Dictionary[String, float] = {"held": 0.0, "touched": 0.0}
	for i: int in 150:
		var e: SimEvent = _send(i, speed, meant)
		if e != null:
			seen["held" if e.type == SimEvent.PICKUP else "touched"] += 1.0 / 150.0
	return seen


func test_good_passes_stick_and_hard_ones_can_bobble() -> void:
	var soft: Dictionary[String, float] = _shares(18.0, true)
	var hard: Dictionary[String, float] = _shares(33.0, true)
	print("      passes held: soft %.2f, very hard %.2f" % [soft["held"], hard["held"]])
	check(soft["held"] > 0.97, "soft passes held %f" % soft["held"])
	check(hard["held"] > 0.35 and hard["held"] < 0.85, "hard passes held %f" % hard["held"])


func test_a_stick_in_the_lane_tips_a_pass_more_often_than_it_steals_it() -> void:
	var seen: Dictionary[String, float] = _shares(23.0, false)
	print("      in the way of a pass: held %.2f, tipped %.2f" % [seen["held"], seen["touched"]])
	check(seen["held"] < 0.25, "stole %f" % seen["held"])
	check(seen["touched"] > seen["held"] * 1.5, "tipped %f" % seen["touched"])


func test_a_puck_off_the_body_drops_before_he_can_play_it() -> void:
	var sim: MatchSim = practice_sim(1)
	sim.skaters[1].pos = Vector2(-9, 20)
	sim.skaters[2].pos = Vector2(9, 20)
	var me: SkaterState = sim.skaters[0]
	me.pos = Vector2.ZERO
	me.facing = -PI * 0.5
	sim.puck.pos = Vector3(0.05, sim.tuning.puck_half_height, 4)
	sim.puck.vel = Vector3(0, 0, -22)
	var inputs: Array[SkaterInput] = _blank(sim)
	var hit_at: int = -1
	var got_at: int = -1
	for i: int in 90:
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.BODY and hit_at < 0:
				hit_at = i
				check(sim.puck.vel.length() < 8.0, "still going %f" % sim.puck.vel.length())
			elif e.type == SimEvent.PICKUP and got_at < 0:
				got_at = i
	check(hit_at >= 0, "it never hit him")
	check(got_at < 0 or got_at - hit_at >= int(sim.tuning.body_drop_wait * 60.0) - 1, "he had it %d ticks later" % (got_at - hit_at))


func test_a_poke_leaves_the_puck_loose_for_both() -> void:
	var won: int = 0
	for i: int in 40:
		var sim: MatchSim = match_sim(i)
		sim.phase = MatchSim.Phase.PLAY
		for s: SkaterState in sim.skaters:
			s.pos = Vector2(-10 + s.id * 4, 20)
		sim.skaters[0].pos = Vector2.ZERO
		sim.skaters[3].pos = Vector2(0, -2.3)
		sim.skaters[3].facing = PI * 0.5
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[0].aim = Vector3(0, 0, -20)
		inputs[0].call_puck = true
		sim.tick(inputs)
		inputs[0].call_puck = false
		inputs[3].deke = true
		var loose: int = -1
		for k: int in 60:
			sim.tick(inputs)
			for e: SimEvent in sim.events:
				if e.type == SimEvent.POKE and e.detail == "won":
					loose = k
					won += 1
				elif e.type == SimEvent.PICKUP and loose >= 0:
					check(k - loose >= int(sim.tuning.stripped_wait * 60.0) - 1, "taken %d ticks after the poke" % (k - loose))
					loose = -1
	check(won > 10, "only %d pokes worked" % won)


func test_a_puck_against_the_back_of_the_net_is_fetched_from_anywhere() -> void:
	for from: Vector2 in [Vector2(-1.6, 27.6), Vector2(1.6, 28.6), Vector2(-3, 20), Vector2(0.2, 25), Vector2(-1.7, 29.4)]:
		var sim: MatchSim = match_sim(2)
		var places := PackedVector2Array()
		for s: SkaterState in sim.skaters:
			places.append(Vector2(-6.0 + s.id * 2.0, -20.0))
		sim.arrange(places, PuckState.NOBODY)
		sim.skaters[0].pos = from
		sim.puck.pos = Vector3(0.18, sim.tuning.puck_half_height, 28.28)
		var inputs: Array[SkaterInput] = _blank(sim)
		inputs[0] = null
		var ticks: int = 0
		while sim.puck.carrier != 0 and ticks < 240:
			sim.tick(inputs)
			ticks += 1
		check(ticks < 240, "from %s he never got it" % from)
