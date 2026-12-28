class_name Celly
extends RefCounted
## After a goal the scorer picks how he celebrates, or it is picked for him, and
## his teammates skate over and mob him while he does it.

enum Kind { NONE, PUMP, GUITAR, DANCE, FLIP }
const COUNT: int = 4


## Who gets the goal: the last man to touch it, or if that was one of theirs the
## scoring team's man nearest to it.
static func scorer_of(sim: MatchSim, last: int, team: int, at: Vector3) -> int:
	if last >= 0 and sim.skaters[last].team == team:
		return last
	var best: int = -1
	var spot := Vector2(at.x, at.z)
	for s: SkaterState in sim.skaters:
		if s.team == team and (best < 0 or s.pos.distance_to(spot) < sim.skaters[best].pos.distance_to(spot)):
			best = s.id
	return best


static func begin(sim: MatchSim, team: int) -> void:
	if sim.config.periods == 0:
		return
	sim.star = scorer_of(sim, sim.puck.last_touch, team, sim.puck.pos)
	sim.celly = Kind.NONE
	sim.celly_clock = 0.0


static func is_on(sim: MatchSim) -> bool:
	return sim.star >= 0 and sim.phase == MatchSim.Phase.DEAD and sim.fight == null and not sim.ice_clear


## Anybody playing for the team can press the number. Nobody steers until it is over.
static func steer(sim: MatchSim, inputs: Array[SkaterInput]) -> void:
	var star: SkaterState = sim.skaters[sim.star]
	var asked: int = Kind.NONE
	for s: SkaterState in sim.skaters:
		if s.team == star.team and sim.played[s.id]:
			asked = maxi(asked, clampi(inputs[s.id].celly, 0, COUNT))
	sim.celly_clock += MatchSim.DT
	if sim.celly == Kind.NONE and star.stun_left == 0.0 and (asked != Kind.NONE or sim.celly_clock >= wait(sim)):
		sim.celly = asked if asked != Kind.NONE else sim.rng.randi_range(1, COUNT)
		sim.dead_timer = minf(sim.dead_timer, sim.tuning.celly_show + sim.mend_time())
		sim.emit(SimEvent.CELLY, sim.on_ice(star.pos), star.id, float(sim.celly), "", star.team)
	inputs[star.id] = SkaterInput.new()
	var mates: Array[SkaterState] = _mates(sim, star)
	for i: int in mates.size():
		var s: SkaterState = mates[i]
		var input := SkaterInput.new()
		var spot: Vector2 = _place(sim, star, i, mates.size())
		var away: Vector2 = IceSense.route(sim, s.pos, spot) - s.pos - s.vel * 0.3
		input.move = (away / sim.tuning.celly_gap).limit_length(1.0)
		input.sprint = away.length() > sim.tuning.celly_gap * 3.0
		inputs[s.id] = input


## How long he glides before it is picked for him. In a career you only pick your own.
static func wait(sim: MatchSim) -> float:
	for s: SkaterState in sim.skaters:
		if s.team == sim.skaters[sim.star].team and s.id < sim.played.size() and sim.played[s.id] and (sim.shifts == null or s.id == sim.star):
			return sim.tuning.celly_wait
	return sim.tuning.celly_wait_computer


## Slows the scorer down and turns him round, and turns whoever has reached him to face him.
static func settle(sim: MatchSim) -> void:
	var star: SkaterState = sim.skaters[sim.star]
	star.vel = star.vel.move_toward(Vector2.ZERO, (sim.tuning.celly_glide if sim.celly == Kind.NONE else sim.tuning.celly_brake) * MatchSim.DT)
	# Round to the open ice, where everybody can see him.
	var open := Vector2(-star.pos.x * 0.5, -star.pos.y)
	if open.length() > 1.0 and star.stun_left == 0.0:
		star.facing = rotate_toward(star.facing, open.angle(), deg_to_rad(sim.tuning.celly_turn) * MatchSim.DT)
	for s: SkaterState in _mates(sim, star):
		var to: Vector2 = star.pos - s.pos
		if to.length() < sim.tuning.celly_gap * 2.0 and s.stun_left == 0.0:
			s.facing = rotate_toward(s.facing, to.angle(), deg_to_rad(sim.tuning.body_turn_rate) * MatchSim.DT)


static func _mates(sim: MatchSim, star: SkaterState) -> Array[SkaterState]:
	var mates: Array[SkaterState] = []
	for s: SkaterState in sim.active:
		if s.team == star.team and s != star:
			mates.append(s)
	return mates


## Beside and behind him, so the picture of him from the front stays open.
static func _place(sim: MatchSim, star: SkaterState, i: int, count: int) -> Vector2:
	var round: float = lerpf(0.55, 1.45, 0.5 if count == 1 else float(i) / (count - 1)) * PI
	var spot: Vector2 = star.pos + Vector2.from_angle(star.facing + round) * sim.tuning.celly_gap
	var over: float = sim.rink.boards_distance(spot) + sim.tuning.skater_radius
	return spot - sim.rink.boards_normal(spot) * over if over > 0.0 else spot
