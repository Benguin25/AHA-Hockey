class_name SkaterGait
extends RefCounted
## Where a skater's feet go. A skate on the ice always points the way it is
## travelling, so it never slides sideways, except in a hard stop.
## Same space as SkaterPose. Yaw is positive to the left.

## Share of a stride each skate spends on the ice.
const ON_ICE: float = 0.62
## Slower than this he stands on planted skates and takes small steps.
const STANDING: float = 1.2
const STEP_TIME: float = 0.2
## No skate moves faster than this against the rest of him, in m/s.
const FASTEST: float = 10.0

var foot: Array[Vector3] = [Vector3(-0.17, 0, 0), Vector3(0.17, 0, 0)]
## Toe down, turn left, tip left.
var skate: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## How far each skate is off the ice, 0 to 1.
var lifted: Array[float] = [0.0, 0.0]
var hips_yaw: float = 0.0
## Which leg carries him: -1 left, +1 right.
var weight: float = 0.0
## Counts strides. Each whole number is one push of the left leg.
var phase: float = 0.0
var landed: bool = false

var _planted: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _planted_yaw: Array[float] = [0.0, 0.0]
var _step_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _step: Array[float] = [0.0, 0.0]
var _stop_yaw: float = -0.3
var _started: bool = false
## Which way he faced last time.
var _was := Basis.IDENTITY


## Travel is his velocity in his own space (right, back). Cross is how hard he
## is turning, -1 left to +1 right.
func move(here: Transform3D, travel: Vector2, effort: float, cross: float, stop: float, backwards: bool, wide: float, dt: float) -> void:
	var speed: float = travel.length()
	var course: float = atan2(-travel.x, -travel.y) if speed > 0.3 else 0.0
	var wanted_yaw: float = clampf(course, -1.1, 1.1) * 0.75
	if backwards:
		wanted_yaw = clampf(wrapf(course - PI, -PI, PI), -1.1, 1.1) * 0.75
	if speed < STANDING:
		wanted_yaw = 0.0
	# In a stop both skates go across the way he is moving.
	_stop_yaw = _nearest_line(course + PI * 0.5, clampf(_stop_yaw, -1.2, 1.2)) if stop > 0.05 else -0.3
	wanted_yaw = lerpf(wanted_yaw, _stop_yaw * 0.8, stop)
	hips_yaw = lerp_angle(hips_yaw, wanted_yaw, 1.0 - exp(-12.0 * dt))

	var beat: float = lerpf(1.95, 1.05, smoothstep(1.0, 7.0, speed)) + 0.35 * smoothstep(8.5, 11.0, speed)
	if backwards:
		beat = 0.9
	var before: float = phase
	phase += beat * dt * smoothstep(0.02, 0.35, effort)
	landed = floori(phase * 2.0) != floori(before * 2.0) and effort > 0.4
	weight = lerpf(weight, -cos(phase * TAU - 0.9) * effort, 1.0 - exp(-14.0 * dt))

	var turn := Basis(Vector3.UP, hips_yaw)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		# When he turns, his skates stay where they were and then catch up.
		var old: Vector3 = here.basis.inverse() * (_was * foot[i]) if _started else foot[i]
		var p: float = fposmod(phase + 0.5 * i, 1.0)
		# At rest one skate glides a little ahead of the other.
		var spot := Vector3(side * (0.15 + 0.12 * wide), 0.0, 0.06 * side - 0.02)
		var toe: float = 0.0
		if effort > 0.01 and not backwards:
			var plain: Vector4 = _stride(p, side, effort)
			if absf(cross) > 0.01:
				plain = plain.lerp(_crossover(p, side, signf(cross)), absf(cross))
			var skated := Vector3(plain.x, plain.y, plain.z)
			spot = spot.lerp(skated, smoothstep(0.0, 0.4, effort))
			toe = plain.w * effort
		elif effort > 0.01:
			var curve: float = sin(p * PI)
			spot = spot.lerp(Vector3(side * (0.13 + 0.34 * curve * curve), 0.0, 0.02 + 0.20 * cos(p * TAU)), effort)
		spot = turn * spot
		var stopped: Vector3 = Basis(Vector3.UP, _stop_yaw) * Vector3(side * 0.10, 0, side * 0.24)
		spot = spot.lerp(stopped, stop)
		if speed < STANDING and stop < 0.3:
			_stand(i, here, spot, dt)
			continue
		_step[i] = 0.0
		foot[i] = old + ((spot - old) * (1.0 - exp(-38.0 * dt))).limit_length(FASTEST * dt) if _started else spot
		lifted[i] = clampf(foot[i].y / 0.05, 0.0, 1.0)
		var drift: Vector3 = (foot[i] - old) / maxf(dt, 0.001) * 1.2
		var way := Vector2(travel.x + drift.x, travel.y + drift.z)
		var yaw: float = _nearest_line(atan2(-way.x, -way.y), hips_yaw) if way.length() > 0.8 else hips_yaw
		yaw = clampf(yaw, hips_yaw - 1.0, hips_yaw + 1.0)
		yaw = lerpf(yaw, _stop_yaw, stop)
		yaw = lerpf(yaw, hips_yaw - side * 0.12, lifted[i] * 0.7)
		skate[i] = Vector3(toe, lerp_angle(skate[i].y, yaw, 1.0 - exp(-45.0 * dt)), 0.0)
		_planted[i] = here * foot[i]
		_planted_yaw[i] = here.basis.get_euler().y + skate[i].y
	_started = true
	_was = here.basis


## Glide on it, push it out and back, then bring it home low over the ice.
## x, height, z, toe down.
static func _stride(p: float, side: float, effort: float) -> Vector4:
	var out: float = 0.14 + 0.50 * effort
	var back: float = 0.36 * effort
	if p < ON_ICE:
		var s: float = p / ON_ICE
		return Vector4(side * lerpf(0.05, out, pow(s, 1.7)), 0.0, lerpf(-0.16, back, pow(s, 1.3)), 0.12 * smoothstep(0.75, 1.0, s))
	var r: float = (p - ON_ICE) / (1.0 - ON_ICE)
	var home: float = smoothstep(0.0, 1.0, r)
	return Vector4(side * lerpf(out, 0.05, home), 0.13 * sin(pow(r, 0.8) * PI) * effort, lerpf(back, -0.16, home), 0.75 * sin(pow(r, 0.6) * PI))


## Turning hard: the outside skate steps over the inside one, which pushes under him.
static func _crossover(p: float, side: float, way: float) -> Vector4:
	var outside: bool = side != way
	var land: Vector2 = Vector2(way * 0.22, -0.26) if outside else Vector2(way * 0.44, -0.08)
	var leave: Vector2 = Vector2(-way * 0.42, 0.10) if outside else Vector2(-way * 0.16, 0.34)
	if p < ON_ICE:
		var at: Vector2 = land.lerp(leave, pow(p / ON_ICE, 1.2))
		return Vector4(at.x, 0.0, at.y, 0.0)
	var r: float = (p - ON_ICE) / (1.0 - ON_ICE)
	var at: Vector2 = leave.lerp(land, smoothstep(0.0, 1.0, r))
	# Over the front of the other skate, or back out from behind it.
	at.y += sin(r * PI) * (-0.10 if outside else 0.12)
	return Vector4(at.x, (0.20 if outside else 0.10) * sin(r * PI), at.y, 0.45 * sin(r * PI))


## Skates stay where they are on the ice until he has turned too far, then step.
func _stand(i: int, here: Transform3D, spot: Vector3, dt: float) -> void:
	var facing: float = here.basis.get_euler().y
	var side: float = -1.0 if i == 0 else 1.0
	var goal: Vector3 = here * Vector3(spot.x, 0, spot.z)
	var goal_yaw: float = facing - side * 0.22
	if not _started or _planted[i].distance_to(goal) > 0.9:
		_planted[i] = goal
		_planted_yaw[i] = goal_yaw
	var twisted: bool = absf(angle_difference(_planted_yaw[i], goal_yaw)) > 0.4
	if _step[i] <= 0.0 and _step[1 - i] <= 0.0 and (_planted[i].distance_to(goal) > 0.13 or twisted):
		_step[i] = STEP_TIME
		_step_from[i] = _planted[i]
	var up: float = 0.0
	if _step[i] > 0.0:
		_step[i] = maxf(_step[i] - dt, 0.0)
		var done: float = 1.0 - _step[i] / STEP_TIME
		_planted[i] = _step_from[i].lerp(goal, smoothstep(0.0, 1.0, done))
		_planted_yaw[i] = lerp_angle(_planted_yaw[i], goal_yaw, done)
		up = sin(done * PI) * 0.06
	var at: Vector3 = here.affine_inverse() * Vector3(_planted[i].x, 0, _planted[i].z)
	foot[i] = Vector3(at.x, up, at.z)
	lifted[i] = clampf(up / 0.05, 0.0, 1.0)
	skate[i] = Vector3(0.0, angle_difference(facing, _planted_yaw[i]), 0.0)


## A blade runs both ways, so turn it the short way round to line up.
static func _nearest_line(angle: float, near: float) -> float:
	return near + wrapf(angle - near, -PI * 0.5, PI * 0.5)
