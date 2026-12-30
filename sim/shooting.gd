class_name Shooting
extends RefCounted
## Turns a release of the shoot button into a puck velocity.


static func is_slap(s: SkaterState, t: SimTuning) -> bool:
	return s.windup > t.slap_hold_time


## 0 to 1 charge of a slap shot. 0 while still a wrist shot.
static func slap_charge(s: SkaterState, t: SimTuning) -> float:
	return clampf(inverse_lerp(t.slap_hold_time, t.slap_full_time, s.windup), 0.0, 1.0)


static func kind_of(s: SkaterState, t: SimTuning) -> String:
	return "slap" if is_slap(s, t) else "wrist"


static func release(s: SkaterState, from: Vector3, aim: Vector3, kind: String, pressure: float, t: SimTuning,
		rng: RandomNumberGenerator, assist: bool = false, boost: float = 1.0) -> Vector3:
	var flat := Vector2(aim.x - from.x, aim.z - from.z)
	if flat.length() < 0.5:
		flat = s.facing_dir()
	var pace: float = clampf(s.vel.length() / t.sprint_speed, 0.0, 1.0)
	var turned: float = rad_to_deg(absf(angle_difference(s.facing, flat.angle())))
	var twist: float = clampf(inverse_lerp(t.free_shot_angle, 180.0, turned), 0.0, 1.0)

	var speed: float
	var error: float
	if kind == "one_timer":
		speed = t.one_timer_speed
		error = t.one_timer_error
	elif kind == "slap":
		speed = lerpf(t.slap_speed_min, t.slap_speed_max, slap_charge(s, t))
		error = t.slap_error
	else:
		# Skating into a wrist shot puts more on it.
		var drive: float = clampf(s.vel.dot(flat.normalized()) / t.cruise_speed, 0.0, 1.0)
		speed = lerpf(t.wrist_speed_min, t.wrist_speed_max, drive)
		error = t.wrist_error
	if boost > 1.0:
		# However he shot it.
		speed = maxf(speed, t.slap_speed_max) * boost
	error += t.moving_error * pace + t.twisted_error * twist + t.pressure_error * pressure
	speed *= 1.0 - t.twisted_power_loss * twist
	var edge: float = Skills.edge(s.skills, Skills.Skater.SHOOTING, t)
	error *= 1.0 - edge * t.skill_aim
	speed *= 1.0 + edge * t.skill_power
	if assist:
		error *= t.assist_error

	var loft: float = loft_for(flat.length(), aim.y - from.y, speed, t)
	var yaw: float = flat.angle() + deg_to_rad(rng.randfn(0.0, error))
	if loft > 0.0:
		loft = maxf(loft + deg_to_rad(rng.randfn(0.0, error * 0.5)), 0.0)
	var level: float = cos(loft) * speed
	return Vector3(cos(yaw) * level, sin(loft) * speed, sin(yaw) * level)


## Launch angle that carries the puck to a height at a distance. 0 along the ice.
static func loft_for(distance: float, height: float, speed: float, t: SimTuning) -> float:
	if height <= t.puck_half_height:
		return 0.0
	var angle: float = 0.0
	for i: int in 4:
		var time: float = distance / (cos(angle) * speed)
		var rise: float = height / time + 0.5 * t.gravity * time
		angle = atan2(rise, cos(angle) * speed)
		angle = clampf(angle, 0.0, deg_to_rad(t.max_loft))
	return angle
