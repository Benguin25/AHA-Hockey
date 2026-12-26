class_name SkaterView
extends Node3D
## Draws one skater: a rigged model in full gear, posed by code from the sim
## state (strides, crouch, lean, stick work, falls). Never changes the sim.
## Local axes: -z is forward, +x is the skater's right, y = 0 is the ice.

const TEAMS: Array[String] = ["res://data/teams/breakers.tres", "res://data/teams/stags.tres"]
const STRIDE_RATE: float = 0.85
const MAX_LEAN: float = 0.42
const FOLLOW_TIME: float = 0.4
## How the stick is held.
const SHAFT_LENGTH: float = 1.42
const HANDS_APART: float = 0.42
## Shoulder to the middle of a closed glove, just short of a locked elbow.
const ARM_REACH: float = 0.60
const BLADE_HALF: float = 0.15
## The puck sits against the front of the blade, not inside it.
const BLADE_BACK: float = 0.075
const SKINS: Array[Vector3] = [Vector3(1, 1, 1), Vector3(0.94, 0.9, 0.86), Vector3(1.04, 1.02, 1.0),
	Vector3(0.42, 0.36, 0.34), Vector3(0.72, 0.66, 0.6), Vector3(1.0, 0.96, 0.92)]

## Set for one frame each time a skate digs in.
var stride_landed: bool = false

## Everything that tips over in a fall.
var _body: Node3D
var _rig: PlayerRig
var _shaft: MeshInstance3D
var _blade: MeshInstance3D
var _marks: MeshInstance3D
var _marks_paint: ShaderMaterial
var _hip := Vector3.ZERO
var _chest := Transform3D.IDENTITY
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



static func team_data(team: int) -> TeamData:
	return load(TEAMS[team % TEAMS.size()]) as TeamData


func build(team: int, id: int) -> void:
	var kit: TeamData = team_data(team)
	_body = Node3D.new()
	add_child(_body)
	# Players of the second team start again at the top of their own roster.
	_rig = PlayerRig.new(_body, "res://assets/models/skater.glb", kit, id % 3, SKINS[id % SKINS.size()])

	var stick: Node3D = (load("res://assets/models/stick.glb") as PackedScene).instantiate() as Node3D
	_shaft = stick.get_node("Shaft") as MeshInstance3D
	_blade = stick.get_node("Blade") as MeshInstance3D
	for piece: MeshInstance3D in [_shaft, _blade]:
		piece.owner = null
		stick.remove_child(piece)
		_body.add_child(piece)
		piece.material_override = Materials.painted(0.42)
	stick.free()

	var ground := PlaneMesh.new()
	ground.size = Vector2(1.9, 1.9)
	_marks_paint = ShaderMaterial.new()
	_marks_paint.shader = load("res://game/shaders/player_mark.gdshader") as Shader
	_marks = Materials.add(self, ground, _marks_paint, Vector3(0, 0.012, 0))
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks.visible = false


## Bright ring: this is you. Broken ring: a pass now would go here.
func show_marks(is_you: bool, is_target: bool) -> void:
	_marks.visible = is_you or is_target
	_marks_paint.set_shader_parameter("target", 0.0 if is_you else 1.0)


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
	_marks.rotation.y = -rotation.y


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

	_hip = _lean(Vector3(0, 0.93 - 0.14 * _crouch - 0.10 * _stop - 0.08 * _lunge + 0.06 * _cheer, 0.08 + 0.05 * _crouch))
	var tilt: float = _hunch() * 0.45
	var pelvis := Basis(Vector3.BACK, _roll) * Basis(Vector3.RIGHT, -tilt)
	_rig.set_bone(&"hips", pelvis, _hip)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var word: String = "_L" if i == 0 else "_R"
		var phase: float = fposmod(_stride + 0.5 * i, 1.0)
		# First half: push out and back. Second half: bring the foot home.
		var push: float = sin(minf(phase * 2.0, 1.0) * PI * 0.5) if phase < 0.5 else 0.5 + 0.5 * cos((phase - 0.5) * TAU)
		var lift: float = sin((phase - 0.5) * TAU) if phase > 0.5 else 0.0
		push *= _effort
		var foot := Vector3(side * (0.17 + 0.36 * push), 0.13 * lift * _effort, -0.06 - 0.05 * side * (1.0 - _effort) + 0.58 * push)
		if now.backskating:
			# Backwards: skates stay on the ice and carve wide half circles.
			foot = Vector3(side * (0.22 + 0.26 * push), 0.0, 0.10 - 0.30 * push)
		var yaw: float = -side * (0.12 + 0.55 * push)
		# Hard stop: both skates sideways, one ahead of the other.
		foot = foot.lerp(Vector3(side * 0.13, 0.0, -0.30 + 0.26 * side), _stop)
		yaw = lerpf(yaw, -1.25, _stop)
		_feet[i] = _feet[i].lerp(foot, 1.0 - exp(-22.0 * dt))
		var skate := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, _roll * 0.7) * Basis(Vector3.RIGHT, -0.5 * lift * _effort)
		var ankle: Vector3 = _feet[i] + skate * Vector3(0, 0.15, 0.03)
		var top: Vector3 = _hip + pelvis * (_rig.rest[StringName("thigh" + word)] - _rig.rest[&"hips"])
		var pole: Vector3 = Vector3(side * 0.30, 0, -1).lerp(skate * Vector3.FORWARD, 0.35)
		_rig.pose_limb(StringName("thigh" + word), StringName("shin" + word), StringName("foot" + word), top, ankle, pole, Vector3.FORWARD)
		_rig.set_bone(StringName("foot" + word), skate, ankle)


func _hunch() -> float:
	return 0.56 + 0.34 * _crouch + 0.25 * _lunge - 0.42 * _stop - 0.55 * _cheer


func _pose_top(stick_angle: float) -> void:
	var hunch: float = _hunch()
	var twist: float = -stick_angle * 0.42 - 0.6 * _charge + 0.5 * _swing()
	var lean := Basis(Vector3.BACK, _roll)
	var pelvis: Basis = lean * Basis(Vector3.RIGHT, -hunch * 0.45)
	var waist: Basis = lean * Basis(Vector3.UP, twist * 0.4) * Basis(Vector3.RIGHT, -hunch * 0.75)
	var ribs: Basis = lean * Basis(Vector3.UP, twist) * Basis(Vector3.RIGHT, -hunch)
	var at: Vector3 = _hip + pelvis * (_rig.rest[&"spine"] - _rig.rest[&"hips"])
	_rig.set_bone(&"spine", waist, at)
	at += waist * (_rig.rest[&"chest"] - _rig.rest[&"spine"])
	_rig.set_bone(&"chest", ribs, at)
	_chest = Transform3D(ribs, at)
	at += ribs * (_rig.rest[&"neck"] - _rig.rest[&"chest"])
	# Eyes stay up the ice however bent over he is.
	var look := Basis(Vector3.UP, -stick_angle * 0.5) * Basis(Vector3.RIGHT, -0.10 + 0.25 * _cheer) * Basis(Vector3.BACK, _roll * 0.4)
	var neck := Basis(ribs.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), 0.5))
	_rig.set_bone(&"neck", neck, at)
	at += neck * (_rig.rest[&"head"] - _rig.rest[&"neck"])
	_rig.set_bone(&"head", look, at)


func _pose_stick(stick_angle: float, now: SkaterState, t: SimTuning) -> void:
	var swing := Basis(Vector3.UP, -stick_angle)
	var tip: Vector3 = swing * Vector3(t.stick_side + BLADE_BACK * 0.4, 0.0, -Skating.reach_of(now, t) + BLADE_BACK)
	# Blade up and back for a slap shot, then through and up after it.
	tip = tip.lerp(Vector3(t.stick_side + 0.70, 1.45, 0.75), _charge)
	tip = tip.lerp(Vector3(-0.45, 1.15, -1.25), _swing())
	tip = tip.lerp(Vector3(0.05, 2.75, -0.75), _cheer)
	# The top hand sits by the far hip, the shaft runs from the blade through it.
	var top: Vector3 = _chest * Vector3(-0.15, -0.24, -0.38)
	top = top.lerp(Vector3(-0.30, 1.72, -0.30), _cheer)
	var flat: Vector3 = Vector3(tip.x - top.x, 0, tip.z - top.z).normalized()
	var air: float = clampf(tip.y * 4.0, 0.0, 1.0)
	var heel: Vector3 = tip - flat * BLADE_HALF * (1.0 - air)
	var up: Vector3 = (top - heel).normalized()
	# On the ice the blade lies flat. In the air it follows the shaft.
	var toe: Vector3 = flat
	if air > 0.0:
		var across: Vector3 = (flat - up * flat.dot(up)).normalized()
		toe = flat.slerp((across - up).normalized(), air)
	var blade_side: Vector3 = toe.cross(Vector3.UP.slerp(up, air * 0.5)).normalized()
	_blade.transform = Transform3D(Basis(blade_side, blade_side.cross(toe), -toe), heel)
	var start: Vector3 = _blade.transform * Vector3(0, 0.135, 0.09)
	up = (top - start).normalized()
	_shaft.transform = Transform3D(Basis(up.cross(blade_side.cross(up)), up * SHAFT_LENGTH, -blade_side.cross(up)).orthonormalized().scaled_local(Vector3(1, SHAFT_LENGTH, 1)), start)
	var high: float = _reachable(0, start, up, minf(start.distance_to(top), SHAFT_LENGTH - 0.07))
	_rig.hold(0, _chest, start + up * high, -up)
	_rig.hold(1, _chest, start + up * _reachable(1, start, up, high - lerpf(HANDS_APART, 0.34, _cheer)), -up)


## Slides a hand along the shaft from the wanted spot to one his arm can reach.
func _reachable(i: int, start: Vector3, up: Vector3, wanted: float) -> float:
	var shoulder: Vector3 = _chest * (_rig.rest[&"upper_arm_L" if i == 0 else &"upper_arm_R"] - _rig.rest[&"chest"])
	var nearest: float = (shoulder - start).dot(up)
	var off: float = shoulder.distance_to(start + up * nearest)
	var room: float = sqrt(maxf(ARM_REACH * ARM_REACH - off * off, 0.0))
	return clampf(wanted, maxf(nearest - room, 0.25), minf(nearest + room, SHAFT_LENGTH - 0.05))


## 0 to 1 and back over the follow-through.
func _swing() -> float:
	return sin(_follow_left / FOLLOW_TIME * PI) * _follow_size


## Tips a point sideways into a turn, and back against a hard stop.
func _lean(p: Vector3) -> Vector3:
	return p.rotated(Vector3.BACK, _roll) + Vector3(0, 0, 0.22 * _stop - 0.14 * _lunge)


static func _ease(value: float, target: float, rate: float, dt: float) -> float:
	return lerpf(value, target, 1.0 - exp(-rate * dt))
