class_name GoalieHold
extends RefCounted
## A goalie with the puck in his glove. Whoever plays for his team passes with the
## same button as always. He covers it if they wait too long. Without anybody
## playing he decides himself.


## He has it, and play goes on.
static func start(sim: MatchSim, g: GoalieState) -> void:
	sim.held_by = g.team
	g.hold_clock = 0.0
	g.pass_charge = 0.0
	g.look_wait = sim.tuning.goalie_look_time
	sim.puck.last_touch = PuckState.NOBODY
	sim.puck.clear_pass()
	sim.emit(SimEvent.GOALIE_HOLD, sim.puck.pos, -1, 0.0, "", g.team)


static func step(sim: MatchSim, inputs: Array[SkaterInput]) -> void:
	var t: SimTuning = sim.tuning
	var g: GoalieState = sim.goalies[sim.held_by]
	g.hold_clock += MatchSim.DT
	if _is_stripped(sim, g, inputs):
		return
	var asked: bool = false
	var down: bool = false
	var aim := Vector3.ZERO
	var has_boss: bool = false
	for s: SkaterState in sim.skaters:
		if s.team != g.team or not sim.played[s.id] or sim.shifts != null:
			continue
		has_boss = true
		var input: SkaterInput = inputs[s.id]
		if input.pass_puck and (not s.pass_was_down or g.pass_charge > 0.0):
			down = true
		if input.pass_puck or s.pass_was_down:
			asked = true
			aim = input.aim
	if down:
		g.pass_charge += MatchSim.DT
		g.pass_aim = Vector2(aim.x, aim.z)
	elif g.pass_charge > 0.0:
		if asked:
			g.pass_aim = Vector2(aim.x, aim.z)
		_throw(sim, g, Passing.pick(sim, g.pos, g.team, PuckState.NOBODY, Vector3(g.pass_aim.x, 0.0, g.pass_aim.y)), Passing.speed_for(g.pass_charge, t))
		return
	if not has_boss and _decide(sim, g):
		return
	if g.hold_clock >= t.goalie_hold_time and g.pass_charge == 0.0 or g.hold_clock >= t.goalie_hold_time + t.pass_full_time:
		sim.cover(g)


## Somebody poked at his glove and got lucky.
static func _is_stripped(sim: MatchSim, g: GoalieState, inputs: Array[SkaterInput]) -> bool:
	var t: SimTuning = sim.tuning
	for s: SkaterState in sim.active:
		var pokes: bool = s.team != g.team and inputs[s.id].deke and not s.deke_was_down and s.stun_left == 0.0
		if pokes and s.pos.distance_to(g.pos) < t.goalie_strip_reach and sim.rng.randf() < t.goalie_strip_chance:
			_let_go(sim, g, Vector2(sim.rng.randf_range(-1.0, 1.0), -g.end).normalized() * t.poke_speed)
			sim.emit(SimEvent.POKE, sim.puck.pos, s.id, t.poke_speed, "won", s.team)
			return true
	return false


## The computer's goalie: covers it with somebody on top of him, and passes to
## whoever is wide open. True when it is out of his hands.
static func _decide(sim: MatchSim, g: GoalieState) -> bool:
	var t: SimTuning = sim.tuning
	g.look_wait -= MatchSim.DT
	if g.look_wait > 0.0:
		return false
	g.look_wait = t.goalie_look_time
	if IceSense.opponent_gap(sim, g.pos, g.team) < t.goalie_cover_gap:
		sim.cover(g)
		return true
	var best: SkaterState = null
	var best_room: float = t.goalie_pass_room
	for mate: SkaterState in sim.active:
		if mate.team != g.team or mate.stun_left > 0.0 or mate.stickless or mate.pos.y * g.end > sim.rink.goal_line_z() - 1.0:
			continue
		var speed: float = _speed_to(sim, g, mate)
		var to: Vector2 = Passing.lead(g.pos, mate, speed, sim)
		var room: float = minf(IceSense.lane_room(sim, g.pos, to, speed, g.team), IceSense.opponent_gap(sim, to, g.team) * 0.5)
		if g.pos.distance_to(to) > 3.0 and g.pos.distance_to(to) < sim.ai.longest_pass and room > best_room:
			best_room = room
			best = mate
	if best == null:
		return false
	g.pass_aim = best.pos
	_throw(sim, g, best, _speed_to(sim, g, best))
	return true


static func _speed_to(sim: MatchSim, g: GoalieState, mate: SkaterState) -> float:
	return lerpf(sim.tuning.pass_speed_min, sim.tuning.pass_speed_max, clampf(mate.pos.distance_to(g.pos) / sim.ai.longest_pass, 0.0, 1.0))


## Down on the ice and off his stick. Once in a while it goes wrong.
static func _throw(sim: MatchSim, g: GoalieState, mate: SkaterState, speed: float) -> void:
	var t: SimTuning = sim.tuning
	var target: Vector2 = g.pass_aim
	if mate != null:
		target = Passing.lead(g.pos, mate, speed, sim)
	# Never across his own goal line.
	target.y = minf(target.y * g.end, sim.rink.goal_line_z() - 1.0) * g.end
	var way: Vector2 = target - g.pos
	if way.y * g.end > -0.4:
		way.y = -0.4 * g.end
	way = way.normalized()
	var bad: bool = sim.rng.randf() < t.goalie_bad_pass_chance
	if bad:
		way = way.rotated(deg_to_rad(t.goalie_bad_pass_angle) * (1.0 if sim.rng.randf() < 0.5 else -1.0))
		way = Vector2(way.x, minf(way.y * g.end, -0.1) * g.end).normalized()
	_let_go(sim, g, way * speed)
	var from: Vector3 = sim.puck.pos
	if not bad:
		sim.puck.vel = Passing.release(from, target if (target - Vector2(from.x, from.z)).dot(way) > 0.5 else Vector2(from.x, from.z) + way, speed, false, t, sim.rng)
	sim.puck.pass_team = g.team
	sim.puck.pass_target = mate.id if mate != null and not bad else PuckState.NOBODY
	sim.emit(SimEvent.PASS, from, -1, speed, "pass", g.team, mate.id if mate != null else -1)


## The puck is loose on the ice in front of him.
static func _let_go(sim: MatchSim, g: GoalieState, vel: Vector2) -> void:
	sim.held_by = -1
	g.hold_clock = 0.0
	g.pass_charge = 0.0
	sim.puck.clear_pass()
	sim.puck.pos = sim.on_ice(g.pos + vel.normalized() * sim.tuning.goalie_let_go)
	sim.puck.vel = Vector3(vel.x, 0.0, vel.y)
	g.forget(sim.puck)
