class_name SkaterView
extends Node3D
## Draws one skater out of plain shapes and moves him with code: skating
## strides, crouching, stick work, falls. Reads the sim, never changes it.
## Local axes: -z is forward, +x is the skater's right, y = 0 is the ice.

const TEAM_COLOURS: Array[Color] = [Color(0.07, 0.24, 0.78), Color(0.82, 0.13, 0.10)]
const NUMBERS: Array[int] = [9, 27, 14, 71, 88, 4]
const STRIDE_RATE: float = 0.85
const MAX_LEAN: float = 0.42
const THIGH: float = 0.47
const SHIN: float = 0.46
const UPPER_ARM: float = 0.33
const FOREARM: float = 0.32
const FOLLOW_TIME: float = 0.4

## Set for one frame each time a skate digs in.
var stride_landed: bool = false

## Everything that tips over in a fall.
var _body: Node3D
var _torso: Node3D
var _head: Node3D
var _pants: MeshInstance3D
var _thighs: Array[MeshInstance3D] = []
var _shins: Array[MeshInstance3D] = []
var _stripes: Array[MeshInstance3D] = []
var _knees: Array[MeshInstance3D] = []
var _skates: Array[Node3D] = []
var _uppers: Array[MeshInstance3D] = []
var _forearms: Array[MeshInstance3D] = []
var _gloves: Array[MeshInstance3D] = []
var _shaft: MeshInstance3D
var _blade: MeshInstance3D
var _you: MeshInstance3D
var _target: MeshInstance3D

var _stride: float = 0.0
var _effort: float = 0.0
var _roll: float = 0.0
var _last_heading: float = 0.0
var _crouch: float = 0.0
var _stop: float = 0.0
var _charge: float = 0.0
var _lunge: float = 0.0
## 0 upright, 1 flat on the ice.
var _fall: float = 0.0
## +1 falls on his face, -1 on his back.
var _fall_way: float = -1.0
var _follow_left: float = 0.0
var _follow_size: float = 0.0
var _cheering: bool = false
var _cheer: float = 0.0
var _feet: Array[Vector3] = [Vector3(-0.16, 0, 0), Vector3(0.16, 0, 0)]


func build(team: int, id: int) -> void:
	var colour: Color = TEAM_COLOURS[team % TEAM_COLOURS.size()]
	var jersey: StandardMaterial3D = Materials.flat(colour)
	var white: StandardMaterial3D = Materials.flat(Color(0.94, 0.94, 0.96))
	var dark: StandardMaterial3D = Materials.flat(Color(0.08, 0.09, 0.12))
	var skin: StandardMaterial3D = Materials.flat(Color(0.84, 0.65, 0.52))
	var steel: StandardMaterial3D = Materials.flat(Color(0.75, 0.78, 0.82), 0.25)
	var helmet: StandardMaterial3D = Materials.flat(colour.darkened(0.25), 0.35)

	_body = Node3D.new()
	add_child(_body)
	_pants = Materials.add(_body, Materials.capsule(0.19, 0.50), dark)
	for i: int in 2:
		_thighs.append(Materials.add(_body, Materials.capsule(0.125, 1.0), dark))
		_knees.append(Materials.add(_body, Materials.sphere(0.10), jersey))
		_shins.append(Materials.add(_body, Materials.capsule(0.092, 1.0), jersey))
		_stripes.append(Materials.add(_body, Materials.cylinder(0.097, 0.09), white))
		var skate := Node3D.new()
		_body.add_child(skate)
		Materials.add(skate, Materials.box(Vector3(0.11, 0.13, 0.27)), dark, Vector3(0, 0.12, -0.03))
		Materials.add(skate, Materials.box(Vector3(0.02, 0.06, 0.31)), steel, Vector3(0, 0.03, -0.03))
		_skates.append(skate)

	_torso = Node3D.new()
	_body.add_child(_torso)
	Materials.add(_torso, Materials.capsule(0.225, 0.66), jersey, Vector3(0, 0.26, 0))
	Materials.add(_torso, Materials.cylinder(0.234, 0.07), white, Vector3(0, 0.10, 0))
	var shoulders: MeshInstance3D = Materials.add(_torso, Materials.capsule(0.135, 0.62), jersey, Vector3(0, 0.50, 0))
	shoulders.rotation.z = PI * 0.5
	var number := Label3D.new()
	number.text = str(NUMBERS[id % NUMBERS.size()])
	number.font_size = 120
	number.outline_size = 0
	number.pixel_size = 0.0031
	number.modulate = Color.WHITE
	number.position = Vector3(0, 0.34, 0.236)
	_torso.add_child(number)

	_head = Node3D.new()
	_body.add_child(_head)
	Materials.add(_head, Materials.sphere(0.115), skin, Vector3(0, -0.02, -0.03))
	var shell: MeshInstance3D = Materials.add(_head, Materials.sphere(0.145), helmet, Vector3(0, 0.045, 0.01))
	shell.scale = Vector3(0.95, 0.90, 1.12)
	Materials.add(_head, Materials.box(Vector3(0.19, 0.06, 0.03)),
		Materials.flat(Color(0.55, 0.70, 0.85), 0.1), Vector3(0, 0.0, -0.135))

	for i: int in 2:
		_uppers.append(Materials.add(_body, Materials.capsule(0.088, 1.0), jersey))
		_forearms.append(Materials.add(_body, Materials.capsule(0.078, 1.0), jersey))
		_gloves.append(Materials.add(_body, Materials.sphere(0.092), dark))
	_shaft = Materials.add(_body, Materials.cylinder(0.02, 1.0), Materials.flat(Color(0.88, 0.70, 0.34)))
	_blade = Materials.add(_body, Materials.box(Vector3(0.05, 0.10, 0.36)), Materials.flat(Color(0.06, 0.06, 0.07)))

	_you = _ground_ring(0.62, 0.74, Color(0.10, 0.80, 0.35, 0.95))
	_target = _ground_ring(0.50, 0.58, Color(1.0, 0.80, 0.10, 0.95))


func _ground_ring(inner: float, outer: float, colour: Color) -> MeshInstance3D:
	var ring: MeshInstance3D = Materials.add(self, Materials.ring(inner, outer),
		Materials.marker(colour), Vector3(0, 0.012, 0))
	ring.scale.y = 0.05
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	return ring


## Green ring: this is you. Yellow ring: a pass now would go here.
func show_marks(is_you: bool, is_target: bool) -> void:
	_you.visible = is_you
	_target.visible = is_target


## Swing through after a shot (1) or a pass (less).
func follow_through(size: float) -> void:
	_follow_left = FOLLOW_TIME
	_follow_size = size


func celebrate(on: bool) -> void:
	_cheering = on


## Which way the hit threw him decides whether he lands on his face or back.
func knocked(push: Vector2, facing: float) -> void:
	_fall_way = 1.0 if push.dot(Vector2.from_angle(facing)) > 0.0 else -1.0


func show_state(before: SkaterState, now: SkaterState, blend: float, t: SimTuning, dt: float) -> void:
	var at: Vector2 = before.pos.lerp(now.pos, blend)
	position = Vector3(at.x, 0, at.y)
	# Sim angle 0 is +x. A node facing -z has yaw 0.
	rotation.y = -lerp_angle(before.facing, now.facing, blend) - PI * 0.5
	_update_mood(before, now, t, dt)
	var stick: float = lerpf(before.stick_angle, now.stick_angle, blend)
	_pose_legs(now, t, dt)
	_pose_top(stick)
	_pose_stick(stick, now, t)


## Smooths everything that would otherwise snap from one pose to the next.
func _update_mood(before: SkaterState, now: SkaterState, t: SimTuning, dt: float) -> void:
	var speed: float = now.vel.length()
	# Losing speed means coasting: he only strides while he is pushing.
	var pushing: bool = speed > 0.8 and speed > before.vel.length() - 0.004 and not now.stopping and now.stun_left == 0.0
	_effort = move_toward(_effort, clampf(speed / 5.0, 0.45, 1.0) if pushing else 0.0, dt * 5.0)
	_crouch = _ease(_crouch, 1.0 if now.sprinting else 0.55 if speed > 2.0 else 0.3, 6.0, dt)
	_stop = _ease(_stop, 1.0 if now.stopping else 0.0, 14.0, dt)
	_lunge = _ease(_lunge, 1.0 if now.check_left > 0.0 else 0.0, 20.0, dt)
	_cheer = _ease(_cheer, 1.0 if _cheering and not now.down else 0.0, 7.0, dt)
	_follow_left = maxf(_follow_left - dt, 0.0)

	var back: float = Shooting.slap_charge(now, t) if Shooting.is_slap(now, t) else 0.0
	if now.one_timer_ready:
		back = 0.7
	_charge = _ease(_charge, sqrt(back), 18.0 if back > 0.0 else 40.0, dt)

	var heading: float = now.vel.angle() if speed > 1.0 else _last_heading
	var turn_rate: float = angle_difference(_last_heading, heading) / maxf(dt, 0.001)
	_last_heading = heading
	var side: float = -1.0 if now.backskating else 1.0
	_roll = _ease(_roll, clampf(-turn_rate * speed * 0.014 * side, -MAX_LEAN, MAX_LEAN), 8.0, dt)

	var wanted: float = 1.0 if now.down else 0.3 if now.stun_left > 0.0 else 0.0
	_fall = move_toward(_fall, wanted, dt * (5.5 if wanted > _fall else 2.6))
	_body.rotation.x = -_fall_way * _fall * PI * 0.47
	_body.position.y = 0.16 * _fall


func _pose_legs(now: SkaterState, t: SimTuning, dt: float) -> void:
	var speed: float = now.vel.length()
	var before: float = _stride
	_stride += lerpf(0.9, STRIDE_RATE * (0.9 + speed / t.sprint_speed), minf(speed / 4.0, 1.0)) * dt * (1.0 if _effort > 0.05 else 0.0)
	stride_landed = floori(_stride * 2.0) != floori(before * 2.0) and _effort > 0.4

	var hip := _lean(Vector3(0, 0.90 - 0.13 * _crouch - 0.10 * _stop - 0.08 * _lunge, 0.08))
	_pants.position = hip
	_pants.rotation = Vector3(0, 0, PI * 0.5 + _roll)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var phase: float = fposmod(_stride + 0.5 * i, 1.0)
		# First half: push out and back. Second half: bring the foot home.
		var push: float = sin(minf(phase * 2.0, 1.0) * PI * 0.5) if phase < 0.5 else 0.5 + 0.5 * cos((phase - 0.5) * TAU)
		var lift: float = sin((phase - 0.5) * TAU) if phase > 0.5 else 0.0
		push *= _effort
		var foot := Vector3(side * (0.15 + 0.34 * push), 0.13 * lift * _effort, -0.10 + 0.55 * push)
		if now.backskating:
			# Backwards: skates stay on the ice and carve wide half circles.
			foot = Vector3(side * (0.20 + 0.26 * push), 0.0, 0.10 - 0.30 * push)
		var yaw: float = -side * 0.55 * push
		# Hard stop: both skates sideways, one ahead of the other.
		foot = foot.lerp(Vector3(side * 0.13, 0.0, -0.30 + 0.26 * side), _stop)
		yaw = lerpf(yaw, -1.25, _stop)
		_feet[i] = _feet[i].lerp(foot, 1.0 - exp(-22.0 * dt))
		var ankle: Vector3 = _feet[i] + Vector3(0, 0.16, 0.02)
		var top: Vector3 = hip + Vector3(side * 0.11, -0.03, 0).rotated(Vector3.BACK, _roll)
		var knee: Vector3 = _joint(top, ankle, THIGH, SHIN, Vector3(side * 0.25, 0, -1))
		Materials.span(_thighs[i], top, knee)
		Materials.span(_shins[i], knee, ankle)
		_knees[i].position = knee
		_stripes[i].transform = Transform3D(_shins[i].transform.basis.orthonormalized(), knee.lerp(ankle, 0.55))
		_skates[i].position = _feet[i]
		_skates[i].rotation = Vector3(0.0, yaw, _roll * 0.7)


func _pose_top(stick_angle: float) -> void:
	var hunch: float = 0.32 + 0.42 * _crouch + 0.25 * _lunge - 0.45 * _stop - 0.45 * _cheer
	var twist: float = -stick_angle * 0.35 - 0.6 * _charge + 0.5 * _swing()
	_torso.position = _pants.position + Vector3(0, 0.05, 0)
	_torso.basis = (Basis(Vector3.BACK, _roll) * Basis(Vector3.RIGHT, -hunch) * Basis(Vector3.UP, twist)).orthonormalized()
	_head.position = _torso.transform * Vector3(0, 0.76, -0.05)
	_head.rotation = Vector3(-0.12 + 0.2 * _cheer, -stick_angle * 0.45, _roll * 0.5)


func _pose_stick(stick_angle: float, now: SkaterState, t: SimTuning) -> void:
	var tip: Vector3 = Vector3(t.stick_side, 0.05, -Skating.reach_of(now, t)).rotated(Vector3.UP, -stick_angle)
	# Blade up and back for a slap shot, then through and up after it.
	tip = tip.lerp(Vector3(t.stick_side + 0.70, 1.45, 0.75), _charge)
	tip = tip.lerp(Vector3(-0.45, 1.15, -1.25), _swing())
	var butt: Vector3 = _torso.transform * Vector3(-0.16, 0.16, -0.46)
	if _cheer > 0.01:
		butt = butt.lerp(Vector3(-0.38, 1.98, -0.12), _cheer)
		tip = tip.lerp(Vector3(-0.15, 3.05, -0.55), _cheer)
	var grip: Vector3 = butt.lerp(tip, 0.40)
	grip = grip.lerp(Vector3(0.42, 1.95, -0.15), _cheer)
	Materials.span(_shaft, butt, tip)
	_blade.position = tip
	_blade.rotation = Vector3(0, -stick_angle + 0.25, 0)
	var hands: Array[Vector3] = [butt, grip]
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var shoulder: Vector3 = _torso.transform * Vector3(side * 0.27, 0.50, 0)
		var elbow: Vector3 = _joint(shoulder, hands[i], UPPER_ARM, FOREARM, Vector3(side, -0.5, 0.5))
		Materials.span(_uppers[i], shoulder, elbow)
		Materials.span(_forearms[i], elbow, hands[i])
		_gloves[i].position = hands[i]


## 0 to 1 and back over the follow-through.
func _swing() -> float:
	return sin(_follow_left / FOLLOW_TIME * PI) * _follow_size


## Tips a point sideways into a turn, and back against a hard stop.
func _lean(p: Vector3) -> Vector3:
	return p.rotated(Vector3.BACK, _roll) + Vector3(0, 0, 0.22 * _stop - 0.14 * _lunge)


## Where a knee or elbow goes so both halves keep their length.
static func _joint(from: Vector3, to: Vector3, first: float, second: float, bend: Vector3) -> Vector3:
	var along: Vector3 = to - from
	var length: float = clampf(along.length(), 0.05, first + second)
	var way: Vector3 = along.normalized()
	var reach: float = (first * first - second * second + length * length) / (2.0 * length)
	var out: Vector3 = (bend - way * bend.dot(way)).normalized()
	return from + way * reach + out * sqrt(maxf(first * first - reach * reach, 0.0))


static func _ease(value: float, target: float, rate: float, dt: float) -> float:
	return lerpf(value, target, 1.0 - exp(-rate * dt))
