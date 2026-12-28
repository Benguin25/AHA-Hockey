class_name Passing
extends RefCounted
## Picks who a pass is for and turns it into a puck velocity.


## The teammate closest to where the cursor points, or null for open ice.
static func pick_receiver(sim: MatchSim, from: SkaterState, aim: Vector3) -> SkaterState:
	return pick(sim, from.pos, from.team, from.id, aim)


## The same from any spot, leaving out one man.
static func pick(sim: MatchSim, from: Vector2, team: int, but: int, aim: Vector3) -> SkaterState:
	var want: Vector2 = Vector2(aim.x, aim.z) - from
	var best: SkaterState = null
	var best_angle: float = deg_to_rad(sim.tuning.pass_assist_angle)
	for mate: SkaterState in sim.active:
		if mate.team != team or mate.id == but or mate.stickless:
			continue
		var angle: float = absf(want.angle_to(mate.pos - from))
		if angle < best_angle:
			best_angle = angle
			best = mate
	return best


static func speed_for(charge: float, t: SimTuning) -> float:
	return lerpf(t.pass_speed_min, t.pass_speed_max, clampf(charge / t.pass_full_time, 0.0, 1.0))


static func saucer_speed_for(charge: float, t: SimTuning) -> float:
	return lerpf(t.saucer_speed, t.saucer_speed_max, clampf(charge / t.pass_full_time, 0.0, 1.0))


## Where the receiver's blade will be when the puck gets there.
static func lead(from: Vector2, mate: SkaterState, speed: float, sim: MatchSim) -> Vector2:
	var blade: Vector2 = Skating.blade(mate, sim.tuning)
	var target: Vector2 = blade
	var t: SimTuning = sim.tuning
	for i: int in 3:
		var time: float = from.distance_to(target) / speed
		# The ice slows the puck on the way.
		var pace: float = maxf(speed - (t.ice_friction + t.ice_drag * speed) * time * 0.5, speed * 0.5)
		target = blade + mate.vel * (from.distance_to(target) / pace)
	var over: float = sim.rink.boards_distance(target) + sim.tuning.skater_radius
	if over > 0.0:
		target -= sim.rink.boards_normal(target) * over
	return target


static func release(from: Vector3, target: Vector2, speed: float, saucer: bool, t: SimTuning,
		rng: RandomNumberGenerator, edge: float = 0.0) -> Vector3:
	var path: Vector2 = target - Vector2(from.x, from.z)
	var level: Vector2 = path.normalized().rotated(deg_to_rad(rng.randfn(0.0, t.pass_error * (1.0 - edge * t.skill_pass)))) * speed
	var up: float = 0.0
	if saucer:
		var air_time: float = path.length() * t.saucer_flight / speed
		up = minf(t.gravity * air_time * 0.5, sqrt(2.0 * t.gravity * t.saucer_max_height))
	return Vector3(level.x, up, level.y)
