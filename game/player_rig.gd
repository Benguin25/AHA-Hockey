class_name PlayerRig
extends RefCounted
## The jointed model shared by skaters and goalies, and the maths that poses it:
## put a bone somewhere, bend an arm or leg to a point, close a glove on a stick.

## Where the shaft runs through a closed glove, in hand space (see tools/models/skater.py).
const GRIP := Vector3(0.0, -0.034, 0.078)

var skeleton: Skeleton3D
## Joint positions in the resting pose. The resting pose has no turns in it.
var rest: Dictionary[StringName, Vector3] = {}
var paint: ShaderMaterial
var _bone: Dictionary[StringName, int] = {}


func _init(parent: Node3D, file: String, team: TeamData, player: int, skin_tint: Vector3) -> void:
	var model: Node3D = (load(file) as PackedScene).instantiate() as Node3D
	parent.add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for i: int in skeleton.get_bone_count():
		var bone: StringName = StringName(skeleton.get_bone_name(i))
		_bone[bone] = i
		rest[bone] = skeleton.get_bone_global_rest(i).origin
	paint = ShaderMaterial.new()
	paint.shader = load("res://game/shaders/kit.gdshader") as Shader
	paint.set_shader_parameter("main_colour", team.main_colour)
	paint.set_shader_parameter("trim_colour", team.trim_colour)
	paint.set_shader_parameter("accent_colour", team.accent_colour)
	paint.set_shader_parameter("pants_colour", team.pants_colour)
	paint.set_shader_parameter("helmet_colour", team.helmet_colour)
	paint.set_shader_parameter("glove_colour", team.glove_colour)
	paint.set_shader_parameter("skin_tint", skin_tint)
	paint.set_shader_parameter("crest", team.crest)
	KitPrint.put_on(paint, parent, team, player)
	var body: MeshInstance3D = skeleton.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	body.set_surface_override_material(0, paint)
	if body.mesh.get_surface_count() > 1:
		body.set_surface_override_material(1, Materials.visor())
	# The pose can reach well outside the resting shape.
	body.custom_aabb = AABB(Vector3(-2, -0.2, -2), Vector3(4, 3.4, 4))


func set_bone(bone: StringName, turn: Basis, at: Vector3) -> void:
	skeleton.set_bone_global_pose(_bone[bone], Transform3D(turn, at))


func place_of(bone: StringName) -> Vector3:
	return skeleton.get_bone_global_pose(_bone[bone]).origin


## The whole pose, and laying an old one over the new one, for a smooth change.
func snapshot() -> Array[Transform3D]:
	var all: Array[Transform3D] = []
	for i: int in skeleton.get_bone_count():
		all.append(skeleton.get_bone_global_pose(i))
	return all


func blend_from(old: Array[Transform3D], amount: float) -> void:
	var now: Array[Transform3D] = snapshot()
	for i: int in now.size():
		skeleton.set_bone_global_pose(i, now[i].interpolate_with(old[i], amount))


func pose_of(bone: StringName) -> Basis:
	return skeleton.get_bone_global_pose(_bone[bone]).basis


func offset(from: StringName, to: StringName) -> Vector3:
	return rest[to] - rest[from]


## Where the wrist goes, and how the hand is turned, to hold the shaft at a point.
func grip(i: int, chest: Transform3D, at: Vector3, to_blade: Vector3) -> Transform3D:
	var side: float = -1.0 if i == 0 else 1.0
	var word: String = "_L" if i == 0 else "_R"
	var upper := StringName("upper_arm" + word)
	var fore := StringName("forearm" + word)
	var hand := StringName("hand" + word)
	var shoulder: Vector3 = chest * (rest[upper] - rest[&"chest"])
	var rest_hand: Basis = _hand_frame(rest[hand] - rest[fore], Vector3(-0.25 * side, 0.45, -1.0), side)
	var pole: Vector3 = chest.basis * Vector3(side * 0.9, -0.45, 0.75)
	var fingers: Vector3 = at - shoulder
	var turn := Basis.IDENTITY
	var wrist: Vector3 = at
	for pass_number: int in 3:
		var frame: Basis = _hand_frame(fingers, to_blade, side, true)
		turn = frame * rest_hand.transposed()
		wrist = at - frame * GRIP
		var elbow: Vector3 = joint(shoulder, wrist, rest[upper].distance_to(rest[fore]), rest[fore].distance_to(rest[hand]), pole)
		fingers = wrist - elbow
	return Transform3D(turn, wrist)


## Bends an arm so the wrist gets there. Loose 1 leaves the hand in line with the forearm.
func pose_arm(i: int, chest: Transform3D, wrist: Transform3D, loose: float = 0.0) -> void:
	var side: float = -1.0 if i == 0 else 1.0
	var word: String = "_L" if i == 0 else "_R"
	var upper := StringName("upper_arm" + word)
	var fore := StringName("forearm" + word)
	var shoulder: Vector3 = chest * (rest[upper] - rest[&"chest"])
	# Never further than the arm is long, or the hand would come off.
	var longest: float = rest[upper].distance_to(rest[fore]) + rest[fore].distance_to(rest[StringName("hand" + word)]) - 0.005
	var at: Vector3 = shoulder + (wrist.origin - shoulder).limit_length(longest)
	var pole: Vector3 = chest.basis * Vector3(side * 0.9, -0.45, 0.75)
	pose_limb(upper, fore, StringName("hand" + word), shoulder, at, pole, Vector3(side * 0.9, -0.45, 0.75))
	var turn: Basis = wrist.basis.orthonormalized()
	if loose > 0.0:
		var arm: Basis = skeleton.get_bone_global_pose(_bone[fore]).basis.orthonormalized()
		turn = Basis(turn.get_rotation_quaternion().slerp(arm.get_rotation_quaternion(), loose))
	set_bone(StringName("hand" + word), turn, at)


## Puts a glove round the shaft at a point and bends the arm to reach it.
func hold(i: int, chest: Transform3D, at: Vector3, to_blade: Vector3) -> void:
	pose_arm(i, chest, grip(i, chest, at, to_blade))


## A hand that is not on a stick: reaches for a point with the palm facing a given way.
func open_hand(i: int, chest: Transform3D, at: Vector3, palm: Vector3) -> void:
	var side: float = -1.0 if i == 0 else 1.0
	var word: String = "_L" if i == 0 else "_R"
	var upper := StringName("upper_arm" + word)
	var fore := StringName("forearm" + word)
	var hand := StringName("hand" + word)
	var shoulder: Vector3 = chest * (rest[upper] - rest[&"chest"])
	var pole := Vector3(side * 0.8, -0.7, 0.3)
	var way: Vector3 = (at - shoulder).normalized()
	var wrist: Vector3 = at - way * 0.10
	pose_limb(upper, fore, hand, shoulder, wrist, pole, Vector3(side * 0.9, -0.45, 0.75))
	var fingers: Vector3 = (Vector3(side * 0.55, 0.75, -0.25)).normalized()
	var back: Vector3 = (-palm + fingers * fingers.dot(palm)).normalized()
	var frame := Basis(back.cross(fingers) * side, back, fingers)
	var rest_hand: Basis = _hand_frame(rest[hand] - rest[fore], Vector3(-0.25 * side, 0.45, -1.0), side)
	set_bone(hand, frame * rest_hand.transposed(), wrist)


## Columns: thumb side, back of the hand, along the fingers.
static func _hand_frame(fingers: Vector3, thumb: Vector3, side: float, thumb_first: bool = false) -> Basis:
	var f: Vector3 = fingers.normalized()
	var s: Vector3 = thumb.normalized()
	if thumb_first:
		f = (f - s * s.dot(f)).normalized()
	else:
		s = (s - f * f.dot(s)).normalized()
	return Basis(s, f.cross(s) * side, f)


## Two bones from a to c, bending towards the pole.
func pose_limb(first: StringName, second: StringName, end: StringName, a: Vector3, c: Vector3, pole: Vector3, rest_pole: Vector3) -> void:
	var l1: float = rest[first].distance_to(rest[second])
	var l2: float = rest[second].distance_to(rest[end])
	point_limb(first, second, end, a, joint(a, c, l1, l2, pole), c, pole, rest_pole)


## The same when the middle joint is already known. Front is the way the knee or elbow faces.
func point_limb(first: StringName, second: StringName, end: StringName, a: Vector3, b: Vector3, c: Vector3,
		pole: Vector3, rest_pole := Vector3.FORWARD) -> void:
	set_bone(first, _limb_frame(b - a, pole) * _limb_frame(rest[second] - rest[first], rest_pole).transposed(), a)
	set_bone(second, _limb_frame(c - b, pole) * _limb_frame(rest[end] - rest[second], rest_pole).transposed(), b)


static func _limb_frame(along: Vector3, pole: Vector3) -> Basis:
	var y: Vector3 = along.normalized()
	var x: Vector3 = (pole - y * y.dot(pole)).normalized()
	return Basis(x, y, x.cross(y))


## Where a knee or elbow goes so both halves keep their length.
static func joint(from: Vector3, to: Vector3, first: float, second: float, bend: Vector3) -> Vector3:
	var along: Vector3 = to - from
	var length: float = clampf(along.length(), 0.05, first + second)
	var way: Vector3 = along.normalized()
	var reach: float = (first * first - second * second + length * length) / (2.0 * length)
	var out: Vector3 = (bend - way * bend.dot(way)).normalized()
	return from + way * reach + out * sqrt(maxf(first * first - reach * reach, 0.0))
