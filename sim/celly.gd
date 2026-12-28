class_name Celly
extends RefCounted
## After a goal the scorer picks how he celebrates, or it is picked for him, and
## his teammates skate over and mob him while he does it. Then the whole team does
## something together.

enum Kind { NONE, PUMP, GUITAR, DANCE, FLIP, CHICKEN, YMCA, MACARENA, SILLY, ROBOT, MOONWALK, SALUTE, FLEX }
## Everybody round him jumping, on top of him, or along the bench in a line for fist bumps.
enum Together { NONE, HUG, PILE, BENCH }
const COUNT: int = 12
## Metres from one man to the next along the bench.
const LINE_GAP: float = 1.5
## For the Kinds after NONE.
const NAMES: Array[String] = ["Fist pump", "Air guitar", "Dance", "Flip", "Chicken", "YMCA", "Macarena", "Silly dance", "Robot", "Moonwalk", "Salute", "Flex"]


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
	sim.together = Together.NONE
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
		sim.celly_clock = 0.0
		sim.together = _choose(sim, star)
		sim.dead_timer = sim.tuning.celly_show + together_time(sim, sim.together) + sim.mend_time()
		sim.emit(SimEvent.CELLY, sim.on_ice(star.pos), star.id, float(sim.celly), "", star.team)
	elif sim.celly != Kind.NONE and sim.celly_clock >= sim.tuning.celly_show and sim.celly_clock - MatchSim.DT < sim.tuning.celly_show:
		sim.emit(SimEvent.TOGETHER, sim.on_ice(star.pos), star.id, float(sim.together), "", star.team)
	inputs[star.id] = SkaterInput.new()
	var mates: Array[SkaterState] = _mates(sim, star)
	if is_together(sim) and sim.together == Together.BENCH:
		_pass_bench(sim, star, mates, inputs)
		return
	for i: int in mates.size():
		var s: SkaterState = mates[i]
		var input := SkaterInput.new()
		var spot: Vector2 = _place(sim, star, i, mates.size())
		var away: Vector2 = IceSense.route(sim, s.pos, spot) - s.pos - s.vel * 0.3
		input.move = (away / sim.tuning.celly_gap * (2.0 if is_together(sim) else 1.0)).limit_length(1.0)
		input.sprint = away.length() > sim.tuning.celly_gap * 3.0
		inputs[s.id] = input


## The whole team has started on theirs.
static func is_together(sim: MatchSim) -> bool:
	return sim.celly != Kind.NONE and sim.celly_clock >= sim.tuning.celly_show


static func together_time(sim: MatchSim, which: int) -> float:
	return [0.0, sim.tuning.celly_hug, sim.tuning.celly_pile, sim.tuning.celly_bench][which]


static func _choose(sim: MatchSim, star: SkaterState) -> int:
	var far: bool = star.pos.distance_to(_bench_end(sim, star, true)) > sim.tuning.celly_bench_far
	return sim.rng.randi_range(Together.HUG, Together.PILE if far else Together.BENCH)


## Where the line along his bench begins, or ends: a stick's length off the boards. It
## runs from the end nearest the middle of the ice.
static func _bench_end(sim: MatchSim, s: SkaterState, first: bool) -> Vector2:
	var side: float = -sim.attack_dir(s.team)
	return Vector2(sim.rink.bench_x(-sim.tuning.celly_bench_off), side * (0.6 if first else sim.rink.bench_half() - 0.8))


## He leads them past the bench, and everybody follows the man in front.
static func _pass_bench(sim: MatchSim, star: SkaterState, mates: Array[SkaterState], inputs: Array[SkaterInput]) -> void:
	var from: Vector2 = _bench_end(sim, star, true)
	var to: Vector2 = _bench_end(sim, star, false)
	var way: Vector2 = (to - from).normalized()
	mates.sort_custom(func(a: SkaterState, b: SkaterState) -> bool: return a.pos.distance_to(from) < b.pos.distance_to(from) if a.pos.distance_to(from) != b.pos.distance_to(from) else a.id < b.id)
	var ahead: SkaterState = null
	var line: Array[SkaterState] = [star]
	line.append_array(mates)
	for i: int in line.size():
		var s: SkaterState = line[i]
		# The others wait their turn behind the start of it.
		var start: Vector2 = from - way * LINE_GAP * i
		var along: float = (s.pos - from).dot(way)
		var input := SkaterInput.new()
		if absf(s.pos.x - from.x) < 0.8 and along > -LINE_GAP * i - 0.6:
			var pace: float = minf(sim.tuning.celly_bench_pace, ((to + way * LINE_GAP * (line.size() - 1 - i) - s.pos).dot(way) + 0.2) * 1.5)
			if ahead != null:
				# Not onto the heels of the man in front.
				pace = minf(pace, ((ahead.pos - s.pos).dot(way) - LINE_GAP * 0.8) * 3.0)
			var wanted := Vector2((from.x - s.pos.x) * 2.0, way.y * maxf(pace, 0.0))
			input.move = ((wanted - s.vel) * 0.6).limit_length(1.0)
		else:
			var away: Vector2 = IceSense.route(sim, s.pos, start) - s.pos
			input.move = ((away - s.vel * 0.35) / 1.2).limit_length(1.0)
			input.sprint = away.length() > 5.0
		inputs[s.id] = input
		ahead = s


## How long he glides before it is picked for him. In a career you only pick your own.
static func wait(sim: MatchSim) -> float:
	for s: SkaterState in sim.skaters:
		if s.team == sim.skaters[sim.star].team and s.id < sim.played.size() and sim.played[s.id] and (sim.shifts == null or s.id == sim.star):
			return sim.tuning.celly_wait
	return sim.tuning.celly_wait_computer


## Slows the scorer down and turns him round, and turns whoever has reached him to face him.
static func settle(sim: MatchSim) -> void:
	var star: SkaterState = sim.skaters[sim.star]
	if is_together(sim) and sim.together == Together.BENCH:
		return
	star.vel = star.vel.move_toward(Vector2.ZERO, (sim.tuning.celly_glide if sim.celly == Kind.NONE else sim.tuning.celly_brake) * MatchSim.DT)
	if sim.celly == Kind.MOONWALK and not is_together(sim) and star.stun_left == 0.0:
		star.vel = -star.facing_dir() * sim.tuning.celly_moonwalk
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


## Beside and behind him, so the picture of him from the front stays open. Close in for a hug.
static func _place(sim: MatchSim, star: SkaterState, i: int, count: int) -> Vector2:
	var round: float = lerpf(0.55, 1.45, 0.5 if count == 1 else float(i) / (count - 1)) * PI
	var gap: float = sim.tuning.celly_hug_gap if is_together(sim) and sim.together != Together.BENCH else sim.tuning.celly_gap
	var spot: Vector2 = star.pos + Vector2.from_angle(star.facing + round) * gap
	var over: float = sim.rink.boards_distance(spot) + sim.tuning.skater_radius
	return spot - sim.rink.boards_normal(spot) * over if over > 0.0 else spot
