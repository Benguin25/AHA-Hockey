class_name SkaterView
extends Node3D
## Draws one skater out of plain shapes. Reads the sim, never changes it.

const TEAM_COLOURS: Array[Color] = [Color(0.10, 0.30, 0.85), Color(0.85, 0.20, 0.12)]
const STRIDE_RATE: float = 1.1
const MAX_LEAN: float = 0.35

var _lean: Node3D
var _legs: Array[Node3D] = []
var _torso: Node3D
var _shaft: MeshInstance3D
var _blade: MeshInstance3D
var _arms: Array[MeshInstance3D] = []
var _stride: float = 0.0
var _roll: float = 0.0
var _last_heading: float = 0.0
## 0 upright, 1 flat on the ice.
var _fall: float = 0.0
var _you: MeshInstance3D
var _target: MeshInstance3D


func build(team: int) -> void:
	var jersey: StandardMaterial3D = Materials.flat(TEAM_COLOURS[team % TEAM_COLOURS.size()])
	var white: StandardMaterial3D = Materials.flat(Color(0.95, 0.95, 0.97))
	var dark: StandardMaterial3D = Materials.flat(Color(0.10, 0.11, 0.14))
	var skin: StandardMaterial3D = Materials.flat(Color(0.86, 0.68, 0.55))
	var wood: StandardMaterial3D = Materials.flat(Color(0.86, 0.66, 0.30))

	# Local axes: -z is forward, +x is the skater's right.
	_lean = Node3D.new()
	add_child(_lean)
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0.17 * side, 0.85, 0.05)
		_lean.add_child(leg)
		Materials.add(leg, Materials.capsule(0.13, 0.75), dark, Vector3(0, -0.36, 0))
		Materials.add(leg, Materials.capsule(0.115, 0.3), white, Vector3(0, -0.55, -0.01))
		Materials.add(leg, Materials.box(Vector3(0.12, 0.12, 0.34)), dark, Vector3(0, -0.76, -0.04))
		_legs.append(leg)
	_torso = Node3D.new()
	_torso.position = Vector3(0, 0.85, 0.05)
	_torso.rotation.x = -0.35
	_lean.add_child(_torso)
	Materials.add(_torso, Materials.capsule(0.27, 0.80), jersey, Vector3(0, 0.33, 0))
	Materials.add(_torso, Materials.box(Vector3(0.62, 0.20, 0.32)), jersey, Vector3(0, 0.52, 0))
	Materials.add(_torso, Materials.cylinder(0.278, 0.09), white, Vector3(0, 0.12, 0))
	Materials.add(_torso, Materials.sphere(0.13), skin, Vector3(0, 0.80, -0.05))
	Materials.add(_torso, Materials.sphere(0.16), white, Vector3(0, 0.86, -0.01))
	for i: int in 2:
		_arms.append(Materials.add(self, Materials.capsule(0.085, 1.0), jersey))
	_shaft = Materials.add(self, Materials.cylinder(0.022, 1.0), wood)
	_blade = Materials.add(self, Materials.box(Vector3(0.05, 0.09, 0.34)), dark)

	_you = _ground_ring(0.62, 0.74, Color(0.10, 0.80, 0.35, 0.9))
	_target = _ground_ring(0.50, 0.56, Color(1.0, 0.80, 0.10, 0.9))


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


func show_state(before: SkaterState, now: SkaterState, blend: float, t: SimTuning, dt: float) -> void:
	var at: Vector2 = before.pos.lerp(now.pos, blend)
	var facing: float = lerp_angle(before.facing, now.facing, blend)
	position = Vector3(at.x, 0, at.y)
	# Sim angle 0 is +x. A node facing -z has yaw 0.
	rotation.y = -facing - PI * 0.5

	var speed: float = now.vel.length()
	_stride += speed * STRIDE_RATE * dt
	var swing: float = sin(_stride) * clampf(speed / 6.0, 0.0, 1.0) * 0.55
	if now.stopping:
		swing = 0.0
	_legs[0].rotation.x = swing
	_legs[1].rotation.x = -swing
	_legs[0].rotation.z = -absf(swing) * 0.3
	_legs[1].rotation.z = absf(swing) * 0.3

	# Lean into turns, and sit back sideways on a hard stop.
	var heading: float = now.vel.angle() if speed > 1.0 else _last_heading
	var turn_rate: float = angle_difference(_last_heading, heading) / maxf(dt, 0.001)
	_last_heading = heading
	var roll: float = clampf(-turn_rate * speed * 0.012, -MAX_LEAN, MAX_LEAN)
	_roll = lerpf(_roll, roll, 1.0 - exp(-8.0 * dt))
	_fall = move_toward(_fall, 1.0 if now.down else 0.35 if now.stun_left > 0.0 else 0.0, dt * 5.0)
	_lean.position.y = 0.15 * _fall
	_lean.rotation = Vector3(0.25 if now.stopping else -0.10 * clampf(speed / t.sprint_speed, 0.0, 1.0), 0.0, _roll)
	_lean.rotation.x += _fall * PI * 0.45
	_shaft.visible = _fall < 0.5
	_blade.visible = _fall < 0.5
	for arm: MeshInstance3D in _arms:
		arm.visible = _fall < 0.5

	_pose_stick(lerpf(before.stick_angle, now.stick_angle, blend), now, t)


func _pose_stick(stick_angle: float, now: SkaterState, t: SimTuning) -> void:
	var reach := Vector3(t.stick_side, 0.05, -Skating.reach_of(now, t))
	var tip: Vector3 = reach.rotated(Vector3.UP, -stick_angle)
	var charge: float = Shooting.slap_charge(now, t) if Shooting.is_slap(now, t) else 0.0
	if now.one_timer_ready:
		charge = 0.7
	if charge > 0.0:
		# Pull the blade up and back for the slap shot.
		tip = tip.lerp(Vector3(t.stick_side + 0.75, 1.25, 0.75), sqrt(charge))
	var butt := Vector3(-0.12, 1.12, -0.30)
	var grip: Vector3 = butt.lerp(tip, 0.42)
	Materials.span(_shaft, butt, tip)
	Materials.span(_arms[0], Vector3(-0.27, 1.32, -0.18), butt)
	Materials.span(_arms[1], Vector3(0.27, 1.32, -0.18), grip)
	_blade.position = tip
	_blade.rotation = Vector3(0, -stick_angle + 0.25, 0)
