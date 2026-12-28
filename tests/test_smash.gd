extends TestCase
## The biggest hits: over the boards, through the glass, out of the game, and
## shots that flatten the goalie.


## Play is on, nobody presses anything, and every chance is certain or off.
func _calm(seed_value: int = 1, spare: int = 9) -> MatchSim:
	var config: MatchConfig = (load("res://tuning/match.tres") as MatchConfig).duplicate() as MatchConfig
	config.dressed = spare
	config.ref_strictness = 0.0
	var sim: MatchSim = match_sim(seed_value, config)
	sim.phase = MatchSim.Phase.PLAY
	for s: SkaterState in sim.skaters:
		s.pos = Vector2(-10 + s.id * 4, 15)
	sim.puck.pos = sim.on_ice(Vector2(0, 10))
	sim.tuning.over_chance = 1.0
	sim.tuning.over_glass_chance = 1.0
	sim.tuning.glass_break_chance = 1.0
	sim.tuning.injury_chance = 0.0
	return sim


func _idle(sim: MatchSim) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for i: int in sim.skaters.size():
		inputs.append(SkaterInput.new())
	return inputs


## Skater 0 flattens skater 3 at a spot, straight at a direction.
func _smash(sim: MatchSim, at: Vector2, way: Vector2, force: float) -> SkaterState:
	var victim: SkaterState = sim.skaters[3]
	victim.pos = at
	victim.vel = Vector2.ZERO
	victim.facing = (-way).angle()
	sim.skaters[0].pos = at - way * 0.95
	Contact._hit(sim, sim.skaters[0], victim, force)
	return victim


func _run(sim: MatchSim, ticks: int, wanted: StringName = &"") -> SimEvent:
	var inputs: Array[SkaterInput] = _idle(sim)
	for i: int in ticks:
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			if e.type == wanted:
				return e
	return null


func test_a_huge_hit_at_the_bench_sends_him_over_and_he_climbs_back() -> void:
	var sim: MatchSim = _calm()
	var man: SkaterState = _smash(sim, Vector2(-sim.rink.half_width() + 1.5, 3.0), Vector2.LEFT, 13.0)
	var over: SimEvent = _run(sim, 60, SimEvent.OVER_BOARDS)
	check(over != null and over.skater == 3 and over.detail == "bench", "he never went over")
	check(sim.count_of(1) == 2, "his team should be a man short, has %d" % sim.count_of(1))
	_run(sim, 30)
	check(sim.rink.boards_distance(man.pos) > 0.3, "he is not on the other side of the boards")
	var back: SimEvent = _run(sim, 600, SimEvent.BACK_ON)
	check(back != null and man.place == SkaterState.Place.ICE and sim.count_of(1) == 3, "he never came back")
	check(sim.rink.boards_distance(man.pos) <= 0.0, "he came back inside the boards")
	check(sim.phase == MatchSim.Phase.PLAY, "going into the bench should not stop play")


func test_broken_glass_stops_play_a_moment_later() -> void:
	var sim: MatchSim = _calm()
	_smash(sim, Vector2(sim.rink.half_width() - 1.5, -8.0), Vector2.RIGHT, 13.0)
	check(_run(sim, 60, SimEvent.GLASS_BREAK) != null, "the glass held")
	check(sim.phase == MatchSim.Phase.PLAY, "play stopped before anyone could see it")
	var whistle: SimEvent = _run(sim, 200, SimEvent.WHISTLE)
	check(whistle != null and whistle.detail == "glass", "no whistle for the glass")
	check(_run(sim, 700, SimEvent.FACEOFF_SET) != null, "no faceoff afterwards")
	check(sim.count_of(1) == 3 and sim.skaters[3].place == SkaterState.Place.ICE, "he missed the faceoff")


func test_a_hit_in_open_ice_breaks_nothing() -> void:
	var sim: MatchSim = _calm()
	var man: SkaterState = _smash(sim, Vector2(0, -5), Vector2.RIGHT, 13.0)
	check(man.down and man.flying, "he should be on his back")
	check(_run(sim, 200, SimEvent.GLASS_BREAK) == null and man.place == SkaterState.Place.ICE and not man.down, "he should just get up")


func test_only_hits_near_the_boards_send_him_over_or_break_glass() -> void:
	for set_up: Array in [[1.5, 13.0, true, true], [3.5, 13.0, false, true], [5.0, 15.0, false, true], [9.0, 15.0, false, false], [12.5, 18.0, false, false]]:
		var sim: MatchSim = _calm()
		var man: SkaterState = _smash(sim, Vector2(sim.rink.half_width() - float(set_up[0]), -8.0), Vector2.RIGHT, set_up[1])
		var broke: bool = false
		var over: bool = false
		for i: int in 150:
			sim.tick(_idle(sim))
			for e: SimEvent in sim.events:
				broke = broke or e.type == SimEvent.GLASS_BREAK
				over = over or e.type == SimEvent.OVER_BOARDS
		check(over == set_up[2] and broke == set_up[3], "hit %.1f m out: over %s, glass %s, slid %.1f m" % [set_up[0], over, broke, man.flew])


func test_an_injury_stops_play_only_when_his_team_has_the_puck() -> void:
	var sim: MatchSim = _calm()
	sim.tuning.injury_chance = 1.0
	_smash(sim, Vector2(0, -5), Vector2.RIGHT, 13.0)
	sim._give_puck(sim.skaters[1])
	check(_run(sim, 300, SimEvent.WHISTLE) == null, "the other team has the puck, so play goes on")
	sim.release_puck(sim.skaters[1])
	sim._give_puck(sim.skaters[4])
	var whistle: SimEvent = _run(sim, 5, SimEvent.WHISTLE)
	check(whistle != null and whistle.detail == "injury", "his team has it now")


func test_broken_glass_is_mended_before_the_faceoff() -> void:
	var sim: MatchSim = _calm()
	Smash._break_glass(sim, Vector2(sim.rink.half_width() - 0.5, 0.0), 10.0, 0)
	sim.blow(1.5, Vector2.ZERO, "offside")
	check(sim.dead_timer >= 1.5 + sim.tuning.glass_fix_time, "only %.1f s to put a pane in" % sim.dead_timer)
	sim._set_faceoff(Vector2.ZERO)
	sim.phase = MatchSim.Phase.PLAY
	sim.blow(1.5, Vector2.ZERO, "offside")
	check(sim.dead_timer < 2.0, "it is mended already")


func test_nobody_is_on_the_ice_while_they_mend_it() -> void:
	var sim: MatchSim = _calm()
	Smash._break_glass(sim, Vector2(sim.rink.half_width() - 0.5, 0.0), 10.0, 0)
	sim.blow(1.5, Vector2(6.7, 20.0), "glass")
	_run(sim, 60)
	check(sim.active.size() == 6, "they left before the crew came")
	_run(sim, 60)
	check(sim.active.is_empty(), "%d are still on the ice" % sim.active.size())
	check(_run(sim, 600, SimEvent.FACEOFF_SET) != null, "no faceoff afterwards")
	check(sim.active.size() == 6, "only %d came back" % sim.active.size())
	for s: SkaterState in sim.active:
		check(sim.rink.boards_distance(s.pos) < 0.0, "%d lines up outside the boards" % s.id)


func test_an_injured_man_stays_down_and_a_new_one_comes_on() -> void:
	for spare: int in [9, 3]:
		var sim: MatchSim = _calm(1, spare)
		sim.tuning.injury_chance = 1.0
		var man: SkaterState = _smash(sim, Vector2(0, -5), Vector2.RIGHT, 13.0)
		if spare == 3:
			check(not man.hurt, "nobody is left to replace him, so he cannot be hurt")
			continue
		check(man.hurt, "he should be hurt")
		sim._give_puck(sim.skaters[4])
		var whistle: SimEvent = _run(sim, 400, SimEvent.WHISTLE)
		check(whistle != null and whistle.detail == "injury" and man.down, "play should stop with him still down")
		check(_run(sim, 700, SimEvent.SUBSTITUTE) != null and man.man == 3, "the fourth name should have his spot, not %d" % man.man)
		check(not man.hurt and not man.down, "the new man should be on his feet")


## The stop waits for the two men, and the play goes on right after them.
func test_whoever_is_hurt_is_carried_or_helped_off() -> void:
	for share: float in [0.0, 1.0]:
		var sim: MatchSim = _calm()
		sim.tuning.injury_chance = 1.0
		sim.tuning.injury_stretcher = share
		sim.tuning.carry_drop_chance = 1.0
		sim.tuning.carry_thumb_chance = 0.0
		var man: SkaterState = _smash(sim, Vector2(0, -5), Vector2.RIGHT, 13.0)
		sim._give_puck(sim.skaters[4])
		var carry: SimEvent = _run(sim, 400, SimEvent.CARRY)
		if carry == null:
			check(false, "nobody came for him")
			continue
		check(carry.skater == man.id and carry.detail == (Carry.STRETCHER if share > 0.0 else Carry.WALK), "wrong man or way: %s" % carry.detail)
		check(int(carry.power) == Carry.DROPPED, "what happens on the way should be in the event")
		var wait: float = sim.tuning.trouble_pause + sim.tuning.carry_time
		check(absf(sim.dead_timer - wait) < 0.05, "the stop is %.1f s, not %.1f" % [sim.dead_timer, wait])
		check(_run(sim, ceili(wait * 60.0) + 5, SimEvent.FACEOFF_SET) != null and sim.carried < 0, "play never went on")


func test_a_big_shot_flattens_the_goalie_and_he_gets_up() -> void:
	var sim: MatchSim = _calm()
	sim.tuning.goalie_knock_chance = 1.0
	var line: float = -sim.rink.goal_line_z()
	sim.puck.pos = Vector3(0, 0.1, line + 8.0)
	sim.puck.vel = Vector3(0, 1.2, -40.0)
	sim.puck.last_touch = 0
	sim._shot_live = true
	var down: SimEvent = _run(sim, 60, SimEvent.GOALIE_DOWN)
	check(down != null and down.team == 1, "he kept his feet")
	check(sim.puck.vel.length() < 20.0, "the puck should drop, not fly off at %.1f" % sim.puck.vel.length())
	var g: GoalieState = sim.goalies[1]
	_run(sim, 60)
	check(g.pos.y < line, "he should be in his net, not at %.1f" % g.pos.y)
	for i: int in 240:
		sim.tick(_idle(sim))
	check(g.knocked_left == 0.0 and g.pos.y > line, "he should be back in his crease")


func test_a_weak_shot_never_does() -> void:
	var sim: MatchSim = _calm()
	sim.tuning.goalie_knock_chance = 1.0
	check(not Smash.shot_at_goalie(sim, sim.goalies[1], 25.0), "25 m/s should not knock him over")


func test_practice_never_stops_for_glass_or_injuries() -> void:
	var sim: MatchSim = practice_sim()
	Smash._break_glass(sim, Vector2(sim.rink.half_width() - 0.5, 0.0), 10.0, 0)
	check(sim.trouble_left == 0.0, "practice has no whistles")


func test_a_slow_check_in_the_back_is_a_cross_check() -> void:
	for behind: bool in [true, false]:
		var sim: MatchSim = _calm()
		sim.config.ref_strictness = 1.0
		var victim: SkaterState = sim.skaters[3]
		victim.pos = Vector2(0, -5)
		victim.facing = 0.0 if behind else PI
		sim.skaters[0].pos = Vector2(-0.95, -5)
		sim._give_puck(victim)
		sim.events.clear()
		Contact._hit(sim, sim.skaters[0], victim, 5.0)
		var said: Array = sim.events.map(func(e: SimEvent) -> String: return e.detail)
		check(victim.down == behind and sim.puck.carrier != 3, "from behind %s: down %s" % [behind, victim.down])
		check(("cross" in said and "cross_checking" in said) == behind, "from behind %s: %s" % [behind, said])


func test_a_missed_poke_can_be_a_slash() -> void:
	for chance: float in [0.0, 1.0]:
		var sim: MatchSim = _calm()
		sim.config.ref_strictness = 1.0
		sim.tuning.slash_chance = chance
		sim.tuning.poke_chance = 0.0
		var foe: SkaterState = sim.skaters[3]
		foe.pos = Vector2(0, -5)
		foe.facing = PI
		sim._give_puck(foe)
		sim.skaters[0].pos = Vector2(sim.puck.pos.x - 1.2, sim.puck.pos.z)
		sim.skaters[0].facing = 0.0
		sim.events.clear()
		Contact._try_poke(sim, sim.skaters[0])
		var said: Array = sim.events.map(func(e: SimEvent) -> String: return e.detail)
		check(("slash" in said and "slashing" in said) == (chance == 1.0), "chance %.0f gave %s" % [chance, said])
		check((sim.puck.carrier == 3) == (chance == 0.0) and (foe.lifted_left > 0.0) == (chance == 1.0), "the puck and his stick at chance %.0f" % chance)
