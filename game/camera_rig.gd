class_name CameraRig
extends Camera3D
## End-to-end camera: behind and above your own end, always looking up the ice.

## How quickly a shake dies down, per second, and how fast it wobbles.
const SHAKE_FADE: float = 2.6
const SHAKE_RATE: float = 34.0
## Metres from centre ice, about.
const BLUE_LINE: float = 8.0
## Metres it stays off the boards.
const INSIDE: float = 0.5

var tuning: CameraTuning
## True in Be a Pro.
var one_man: bool = false
## How many people look at it. With more than one it stays further back.
var people: int = 1
## They play against each other, so some of them attack towards the camera.
var versus: bool = false
## +1 when attacking -z. The other team sees the same view from its own end.
var _behind: float = 1.0
var _focus := Vector2.ZERO
## Which way it looks behind the referee.
var _yaw: float = PI
## 0 still, 1 the strongest shake.
var _shake: float = 0.0
var _shake_clock: float = 0.0
## 0 the normal view, 1 moved in on a faceoff.
var _close: float = 0.0
## How much further away than for one.
var _back: float = 1.0


func setup(p_tuning: CameraTuning, attack_dir: float, start: Vector2) -> void:
	tuning = p_tuning
	_behind = -attack_dir
	_focus = start
	_shake = 0.0
	_close = 0.0
	_back = tuning.two_back if people > 1 else 1.0
	_place()


## Follows the puck. Your skater only pulls the view a little, and just enough
## to stay on screen when the puck gets well ahead of him.
func follow(puck: Vector3, puck_vel: Vector3, skater: Vector2, dt: float, others: Array[Vector2] = []) -> void:
	var puck_flat := Vector2(puck.x + puck_vel.x * tuning.lead_time, puck.z + puck_vel.z * tuning.lead_time)
	var middle: Vector2 = skater
	for other: Vector2 in others:
		middle += other
	middle /= others.size() + 1
	var target: Vector2 = puck_flat.lerp(middle, 1.0 - (tuning.pro_puck_share if one_man else tuning.puck_share))
	# Bigger is closer to the camera from here on.
	var near: float = maxf(target.y * _behind, skater.y * _behind - tuning.skater_margin)
	for other: Vector2 in others:
		near = maxf(near, other.y * _behind - tuning.skater_margin)
	target.y = minf(near, puck.z * _behind + tuning.puck_margin) * _behind
	if versus:
		# Only the puck counts: pulling towards one of them would take ice from the other.
		var at: float = puck_flat.y * _behind
		target = Vector2(puck_flat.x, (at + tuning.versus_shift * smoothstep(-BLUE_LINE, BLUE_LINE, at)) * _behind)
		if people > 2:
			# Further back there is ice to spare beyond the puck, for whoever is far behind it.
			target.y = maxf(target.y * _behind, minf(near, at + tuning.crowd_margin)) * _behind
	_focus = _focus.lerp(target, 1.0 - exp(-tuning.follow_speed * dt))
	var back: float = tuning.two_back if people > 1 else 1.0
	if people > 2:
		var gap: float = skater.distance_to(Vector2(puck.x, puck.z))
		for other: Vector2 in others:
			gap = maxf(gap, other.distance_to(Vector2(puck.x, puck.z)))
		back = lerpf(back, tuning.crowd_back, smoothstep(tuning.crowd_near, tuning.crowd_far, gap))
	# Slower than it follows, so the picture breathes instead of pumping.
	_back = lerpf(_back, back, 1.0 - exp(-tuning.follow_speed * 0.3 * dt))
	hold(dt)


## Behind the referee, with the puck beyond him. Never outside the rink, where it would see nothing.
func behind(man: Vector2, puck: Vector2, rink: RinkSpec, dt: float) -> void:
	var way: Vector2 = puck - man
	if way.length() > 0.5:
		# Close to him the puck changes sides quickly, and the picture should not.
		_yaw = lerp_angle(_yaw, way.angle(), 1.0 - exp(-tuning.ref_turn * smoothstep(0.5, 6.0, way.length()) * dt))
	var look := Vector2.from_angle(_yaw)
	var at: Vector2 = man - look * tuning.ref_distance
	var over: float = rink.boards_distance(at) + INSIDE
	if over > 0.0:
		at -= rink.boards_normal(at) * over
	var close: float = 1.0 - clampf(at.distance_to(man) / tuning.ref_distance, 0.0, 1.0)
	_shake = maxf(_shake - SHAKE_FADE * dt, 0.0)
	_shake_clock += dt * SHAKE_RATE
	fov = tuning.ref_view
	position = Vector3(at.x, tuning.ref_height + close * 1.2, at.y)
	var target: Vector2 = man + look * 7.0
	look_at(Vector3(target.x, 0.6, target.y))
	var size: float = _shake * _shake * tuning.shake_size
	h_offset = size * (sin(_shake_clock) + sin(_shake_clock * 1.7 + 1.0)) * 0.5
	v_offset = size * (sin(_shake_clock * 1.3 + 2.0) + sin(_shake_clock * 2.1)) * 0.5


## Which way is up on the screen, on the ice.
func ahead() -> float:
	return _yaw


## Stays where it is, but still shakes.
func hold(dt: float) -> void:
	_shake = maxf(_shake - SHAKE_FADE * dt, 0.0)
	_shake_clock += dt * SHAKE_RATE
	_place()


## Moves in while two players wait for the drop, and back out once it is down.
func frame_faceoff(waiting: bool, dt: float) -> void:
	_close = move_toward(_close, 1.0 if waiting else 0.0, dt * (1.4 if waiting else 2.2))


func shake(strength: float) -> void:
	_shake = clampf(maxf(_shake, strength), 0.0, 1.0)


func _place() -> void:
	var close: float = smoothstep(0.0, 1.0, _close)
	fov = lerpf(tuning.field_of_view, tuning.faceoff_view, close)
	var stop: float = tuning.furthest_back + tuning.height * (_back - 1.0) * tuning.back_per_height
	var z: float = clampf(_focus.y * _behind + tuning.distance * _back, tuning.furthest_forward, stop)
	var x: float = _focus.x * tuning.side_follow
	position = Vector3(x, tuning.height * _back, z * _behind)
	var look_z: float = z - tuning.distance * _back - tuning.look_ahead
	look_z = lerpf(look_z, _focus.y * _behind, close)
	look_at(Vector3(x, 0.0, look_z * _behind))
	# Two sine waves that never line up: smooth, but not a visible pattern.
	var size: float = _shake * _shake * tuning.shake_size
	h_offset = size * (sin(_shake_clock) + sin(_shake_clock * 1.7 + 1.0)) * 0.5
	v_offset = size * (sin(_shake_clock * 1.3 + 2.0) + sin(_shake_clock * 2.1)) * 0.5
