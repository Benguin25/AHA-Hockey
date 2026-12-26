class_name GoalieView
extends Node3D
## Draws a goalie. Body, pads and arms sit on the exact shapes that stop pucks.

const PARTS: int = 4

const LEAN: float = 0.62

var _rig: PlayerRig
var _stick: MeshInstance3D
## Both ends of every part, last tick and this tick.
var _before := PackedVector3Array()
var _now := PackedVector3Array()
var _look := Vector2.ZERO
var _drops := Vector2.ZERO


func build(team: int) -> void:
	var kit: TeamData = SkaterView.team_data(team)
	# The last name on the roster is the goalie.
	_rig = PlayerRig.new(self, "res://assets/models/goalie.glb", kit, kit.player_names.size() - 1, Vector3.ONE)
	_stick = find_child("Stick", true, false) as MeshInstance3D
	_stick.material_override = Materials.painted(0.45)


## Call once per tick, so drawing can blend between ticks.
func remember(g: GoalieState) -> void:
	_before = _now
	_now = PackedVector3Array()
	for part: GoalieState.Part in g.parts:
		_now.append(part.a)
		_now.append(part.b)
	if _before.is_empty():
		_before = _now
		_look.y = g.facing
		_drops.y = g.drop
	_look = Vector2(_look.y, g.facing)
	_drops = Vector2(_drops.y, g.drop)


func show_state(blend: float) -> void:
	var at := PackedVector3Array()
	for i: int in PARTS * 2:
		at.append(_before[i].lerp(_now[i], blend))
	var yaw: float = -lerp_angle(_look.x, _look.y, blend) - PI * 0.5
	var drop: float = lerpf(_drops.x, _drops.y, blend)
	# Everything below is in his own space: -z towards the puck.
	var middle: Vector3 = (at[2] + at[3]) * 0.5
	transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(middle.x, 0, middle.z))
	var here: Transform3D = transform.affine_inverse()
	for i: int in at.size():
		at[i] = here * at[i]

	# Crouched and bent forward when standing, upright on his knees when down.
	var bend: float = lerpf(LEAN, 0.30, drop)
	var hip := Vector3(at[0].x, lerpf(0.86, 0.56, drop), lerpf(0.16, 0.12, drop))
	var tip: float = clampf((at[1].x - at[0].x) * -0.8, -0.4, 0.4)
	var pelvis := Basis(Vector3.BACK, tip * 0.5) * Basis(Vector3.RIGHT, -bend * 0.5)
	var ribs := Basis(Vector3.BACK, tip) * Basis(Vector3.RIGHT, -bend)
	_rig.set_bone(&"hips", pelvis, hip)
	var spot: Vector3 = hip + pelvis * _rig.offset(&"hips", &"spine")
	_rig.set_bone(&"spine", Basis(Vector3.BACK, tip * 0.8) * Basis(Vector3.RIGHT, -bend * 0.8), spot)
	spot += ribs * _rig.offset(&"spine", &"chest")
	_rig.set_bone(&"chest", ribs, spot)
	var chest := Transform3D(ribs, spot)
	spot += ribs * _rig.offset(&"chest", &"neck")
	var look := Basis(Vector3.RIGHT, -0.16)
	_rig.set_bone(&"neck", Basis(ribs.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), 0.5)), spot)
	spot += look * _rig.offset(&"neck", &"head")
	_rig.set_bone(&"head", look, spot)

	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var word: String = "_L" if i == 0 else "_R"
		var foot: Vector3 = at[2 + i]
		var top: Vector3 = hip + pelvis * _rig.offset(&"hips", StringName("thigh" + word))
		# Standing, he is on his edges with knees in. Down, the shins lie out along the ice.
		var stand := Vector3(foot.x + side * 0.05, 0.15, foot.z + 0.02)
		var out: float = maxf(absf(foot.x - top.x), 0.30)
		var lying := Vector3(top.x + side * (out + 0.16), 0.12, foot.z + 0.10)
		var ankle: Vector3 = stand.lerp(lying, drop)
		var knee_up: Vector3 = PlayerRig.joint(top, ankle, 0.43, 0.45, Vector3(-side * 0.25, 0, -1))
		var knee: Vector3 = knee_up.lerp(Vector3(top.x + side * 0.02, 0.13, foot.z - 0.04), drop)
		# Pads do not stretch: the skate goes where the shin ends.
		ankle = knee + (ankle - knee).normalized() * 0.45
		var front: Vector3 = Vector3(-side * 0.10, 0, -1).lerp(Vector3(0, 0.10, -1), drop)
		_rig.point_limb(StringName("thigh" + word), StringName("shin" + word), StringName("foot" + word), top, knee, ankle, front)
		# The skate stays in line with the pad when he is down.
		var flat := Basis(Vector3.UP, side * -0.25)
		var shin: Vector3 = (knee - ankle).normalized()
		var folded := Basis(shin.cross(Vector3.BACK).normalized(), shin, Vector3.BACK).orthonormalized() * Basis(Vector3.RIGHT, -0.8)
		_rig.set_bone(StringName("foot" + word), flat.slerp(folded, drop), ankle)

	# The sim says where the hands are. The blocker side also holds the stick.
	_rig.open_hand(0, chest, at[5], Vector3(0.15, 0.2, -1.0))
	# The blade lies flat across the ice in front of him. The shaft leans up to
	# the blocker at the angle the stick is made with, so that decides the spot.
	var grip: Vector3 = at[7]
	var lean: float = clampf((grip.z + 0.52) / maxf(grip.y, 0.2), 0.0, 0.9)
	var up: Vector3 = Vector3(0.60, 0.80 * cos(lean), 0.80 * sin(lean))
	var heel: Vector3 = grip - up * (grip.y / up.y)
	_stick.transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, lean), heel)
	_rig.hold(1, chest, grip, -up)
