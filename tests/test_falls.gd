extends TestCase
## Falls, flying helmets, the referee's signs and the goalie on top of the puck.


func _hit(tick: int, detail: String) -> SimEvent:
	return SimEvent.new(SimEvent.HIT, tick, Vector3(0.05 * tick, 0.0, 3.0), 0, 14.0, detail, 0, 3)


## The replay and the other player's game must see the same helmet fly.
func test_a_helmet_flies_for_everybody_or_nobody() -> void:
	var off: int = 0
	for i: int in 400:
		var live: int = SkaterView._roll(_hit(i, "smash"))
		check(live == SkaterView._roll(_hit(i, "smash")), "the same hit rolled two numbers")
		check(live >= 0 and live < 100, "rolled %d" % live)
		off += int(live < SkaterView.HELMET_SMASH)
	check(off > 160 and off < 320, "%d of 400 helmets came off" % off)


func test_every_call_has_its_own_sign() -> void:
	var plain: Array = OfficialView.sign_of("nothing", 0.3)
	for call: String in Penalty.KINDS:
		if call in ["fighting", "roughing"]:
			continue
		var hands: Array = OfficialView.sign_of(call, 0.3)
		check(hands.size() == 3 and hands != plain, "%s has no sign" % call)


func test_a_goalie_who_covers_it_stays_put_and_goes_down() -> void:
	var sim: MatchSim = match_sim()
	sim.arrange(PackedVector2Array([Vector2(-6, 14), Vector2(6, 9), Vector2(0, 2), Vector2(-3, 10), Vector2(3, 6), Vector2(1, -4)]), PuckState.NOBODY)
	var g: GoalieState = sim.goalies[0]
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	GoalieHold.start(sim, g)
	for i: int in 10:
		sim.tick(inputs)
	sim.cover(g)
	var spot: Vector2 = g.pos
	for i: int in 50:
		sim.tick(inputs)
		if sim.phase != MatchSim.Phase.DEAD:
			break
	check(g.pos.distance_to(spot) < 0.3, "he moved %.2f m with the puck under him" % g.pos.distance_to(spot))
	check(absf(angle_difference(g.facing, Vector2(0.0, -g.end).angle())) < 0.5, "he turned away")
	check(g.drop > 0.9, "he stayed up")


## Two men face to face lean into each other, and one on the ice is long.
func test_bodies_keep_their_distance() -> void:
	for down: bool in [false, true]:
		var sim: MatchSim = match_sim()
		sim.arrange(PackedVector2Array([Vector2(0, 0), Vector2(8, 20), Vector2(-8, 20), Vector2(0, -0.5), Vector2(8, -20), Vector2(-8, -20)]), PuckState.NOBODY)
		var a: SkaterState = sim.skaters[0]
		var b: SkaterState = sim.skaters[3]
		a.facing = -PI * 0.5
		b.facing = PI * 0.5
		b.down = down
		Skating.collide_pair(a, b, sim.tuning)
		var room: float = sim.tuning.skater_radius * 2.0 + sim.tuning.lean_room + (sim.tuning.down_room if down else sim.tuning.lean_room)
		check(absf(a.pos.distance_to(b.pos) - room) < 0.01, "they stand %.2f m apart, not %.2f" % [a.pos.distance_to(b.pos), room])



## It lies there through a replay, and is on his head again at the faceoff. In the real
## game: tools/two_look.gd.
func test_a_helmet_waits_for_the_replay_where_it_lay() -> void:
	var helmet := LooseHelmet.new()
	helmet.out = true
	helmet.position = Vector3(3, 1.5, 4)
	helmet._speed = Vector3(3, 2, 1)
	for i: int in 300:
		helmet.step(1.0 / 60.0, rink())
	var spot: Vector3 = helmet.position
	check(spot.y < 0.2, "it should lie on the ice: %s" % spot)
	helmet.remember()
	helmet.put_back()
	check(not helmet.out, "the replay starts before it came off")
	helmet.position = Vector3(9, 1, 9)
	check(helmet.recall() and helmet.out and helmet.visible and helmet.position.distance_to(spot) < 0.01, "after the replay it should lie where it was")
	helmet.put_back()
	helmet.remember()
	check(not helmet.recall(), "nothing came off, so nothing should lie there")
	helmet.free()
