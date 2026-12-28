class_name GoaliePull
extends RefCounted
## A team takes its goalie off for one more skater. By hand, or by itself while a penalty
## on the other team is coming or one of theirs is hurt: the whistle goes as soon as they
## touch the puck, so the net is safe. He skates to the bench, and the extra man comes on
## when he gets there. The same the other way round.
##
## Each team's extra man has a slot of his own behind all the others in the sim. He sits
## on the bench until then, and never counts for power plays.


static func has(sim: MatchSim) -> bool:
	return sim.pulls and sim.extras.size() == 2 and not sim.goalies.is_empty()


static func extra_of(sim: MatchSim, team: int) -> SkaterState:
	return sim.skaters[sim.extras[team]]


## He has been told to come off, so nobody should be playing him any more.
static func is_leaving(sim: MatchSim, id: int) -> bool:
	if not has(sim) or id not in sim.extras:
		return false
	var s: SkaterState = sim.skaters[id]
	return s.place != SkaterState.Place.ICE or sim.phase == MatchSim.Phase.PLAY and sim.puck.carrier != id and not _is_wanted(sim, sim.goalies[s.team])


## Every tick: somebody presses the buttons. In a career that is up to the coach.
static func listen(sim: MatchSim, inputs: Array[SkaterInput]) -> void:
	# Somebody who switches players with the buttons still down has not pressed them again.
	var held: Array[bool] = [false, false]
	for s: SkaterState in sim.skaters:
		held[s.team] = held[s.team] or s.pull_was_down
	for s: SkaterState in sim.skaters:
		var pressed: bool = inputs[s.id].pull_goalie
		if pressed and not held[s.team] and has(sim) and sim.played[s.id] and sim.shifts == null and sim.solo == null \
				and sim.phase != MatchSim.Phase.OVER:
			held[s.team] = true
			var g: GoalieState = sim.goalies[s.team]
			g.by_hand = not g.by_hand
			sim.emit(SimEvent.GOALIE_CALL, sim.on_ice(g.pos), s.id, float(g.by_hand), "", s.team)
		s.pull_was_down = pressed


## The one who has to go skates to the gate, whoever plays him.
static func steer(sim: MatchSim, inputs: Array[SkaterInput]) -> void:
	if not has(sim):
		return
	for team: int in 2:
		var s: SkaterState = extra_of(sim, team)
		if s.place == SkaterState.Place.ICE and is_leaving(sim, s.id):
			var off := SkaterInput.new()
			off.move = (IceSense.route(sim, s.pos, gate(sim, team)) - s.pos).limit_length(1.0)
			off.sprint = true
			inputs[s.id] = off


## Once a tick, while play goes on.
static func step(sim: MatchSim) -> void:
	if not has(sim) or sim.solo != null:
		return
	for g: GoalieState in sim.goalies:
		var wanted: bool = _is_wanted(sim, g)
		var there: bool = g.pos.distance_to(gate(sim, g.team)) < sim.tuning.pull_reach
		match g.out:
			GoalieState.Out.IN, GoalieState.Out.COMING:
				if wanted and sim.held_by != g.team and g.knocked_left == 0.0:
					g.out = GoalieState.Out.LEAVING
					if not g.by_hand:
						sim.emit(SimEvent.GOALIE_CALL, sim.on_ice(g.pos), -1, 1.0, "auto", g.team)
			GoalieState.Out.LEAVING:
				if not wanted:
					g.out = GoalieState.Out.COMING
				elif there:
					_send_on(sim, g)
			GoalieState.Out.OUT:
				var s: SkaterState = extra_of(sim, g.team)
				if s.place == SkaterState.Place.BENCH:
					_bring_back(sim, g)
				elif s.place == SkaterState.Place.ICE and is_leaving(sim, s.id) and s.stun_left == 0.0 and not s.hurt \
						and s.pos.distance_to(gate(sim, g.team)) < sim.tuning.pull_reach:
					_sit(sim, s)
					_bring_back(sim, g)


static func _is_wanted(sim: MatchSim, g: GoalieState) -> bool:
	return g.by_hand or _is_safe(sim, g.team) and (g.out in [GoalieState.Out.LEAVING, GoalieState.Out.OUT] or sim.team_with_puck() == g.team)


## They cannot touch the puck without a whistle.
static func _is_safe(sim: MatchSim, team: int) -> bool:
	if sim.phase != MatchSim.Phase.PLAY:
		return false
	if sim.hurt_team == 1 - team and sim.hurt_wait <= 0.0:
		return true
	for p: Penalty in sim.ref.delayed:
		if p.team == team:
			return false
	return not sim.ref.delayed.is_empty()


## The gate of his own bench that is nearest to his net.
static func gate(sim: MatchSim, team: int) -> Vector2:
	return Vector2(sim.rink.bench_x(-sim.tuning.skater_radius - 0.2), -MatchSim.attack_dir(team) * (sim.rink.bench_half() - 1.5))


static func park(sim: MatchSim, g: GoalieState) -> void:
	g.out = GoalieState.Out.OUT
	g.pos = Vector2(sim.rink.bench_x(sim.rink.box_outside + 1.0), gate(sim, g.team).y)
	g.vel = Vector2.ZERO
	g.drop = 0.0
	g.reading = false
	g.cover_clock = 0.0
	GoalieBrain.place_parts(g, sim.tuning)


static func _send_on(sim: MatchSim, g: GoalieState) -> void:
	park(sim, g)
	var s: SkaterState = extra_of(sim, g.team)
	_dress(sim, s)
	s.pos = gate(sim, g.team)
	s.stand_ready(Vector2(-sim.rink.bench_side, 0.0).angle())
	s.place = SkaterState.Place.ICE
	sim.count_players()
	sim.emit(SimEvent.GOALIE_OUT, sim.on_ice(s.pos), s.id, 0.0, "", g.team)


static func _bring_back(sim: MatchSim, g: GoalieState) -> void:
	g.pos = gate(sim, g.team)
	g.vel = Vector2.ZERO
	g.out = GoalieState.Out.COMING
	g.forget(sim.puck)
	sim.emit(SimEvent.GOALIE_BACK, sim.on_ice(g.pos), -1, 0.0, "", g.team)


static func _sit(sim: MatchSim, s: SkaterState) -> void:
	s.place = SkaterState.Place.BENCH
	s.stand_ready(0.0)
	s.pos = Vector2(sim.rink.bench_x(sim.rink.box_outside), gate(sim, s.team).y)
	sim.count_players()


## Somebody fresh from the bench. Not the man you play in a career.
static func _dress(sim: MatchSim, s: SkaterState) -> void:
	var but: int = -1
	if sim.shifts != null:
		for who: Vector2i in sim.shifts.trusted:
			if who.x == s.team:
				but = who.y
	var man: int = Smash.next_man(sim, s.team, but)
	if man >= 0:
		sim.put_man(s, man)
	s.stamina = 1.0
	s.winded = false
	s.energy = 1.0


## After a goal, for a new period or for a penalty shot he goes back in his net.
static func forget(sim: MatchSim) -> void:
	for g: GoalieState in sim.goalies:
		g.by_hand = false


## Everybody is about to line up: he is in his net, or his extra man lines up with them.
static func at_stop(sim: MatchSim) -> void:
	if not has(sim):
		return
	for g: GoalieState in sim.goalies:
		var s: SkaterState = extra_of(sim, g.team)
		if g.by_hand:
			if g.out != GoalieState.Out.OUT or s.place == SkaterState.Place.BENCH:
				_dress(sim, s)
				s.pos = gate(sim, g.team)
			s.place = SkaterState.Place.ICE
			park(sim, g)
		else:
			_sit(sim, s)
			g.out = GoalieState.Out.IN
	sim.count_players()


## The extra man got a penalty: he trades slots with somebody, so that the box and the
## power play work as they always do.
static func hand_over(sim: MatchSim, p: Penalty) -> void:
	if p.skater not in sim.extras:
		return
	var s: SkaterState = sim.skaters[p.skater]
	for mate: SkaterState in sim.active:
		if mate.team != s.team or mate == s or Shifts._is_held(sim, mate):
			continue
		p.skater = mate.id
		if mate.hurt or s.hurt or mate.stun_left > 0.0 or s.stun_left > 0.0:
			return
		var man: int = mate.man
		sim.put_man(mate, s.man)
		sim.put_man(s, man)
		var at: Vector2 = mate.pos
		mate.pos = s.pos
		s.pos = at
		var facing: float = mate.facing
		mate.facing = s.facing
		s.facing = facing
		return
