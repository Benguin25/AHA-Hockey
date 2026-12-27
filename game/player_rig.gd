class_name PlayerRig
extends RefCounted
## The jointed model shared by skaters and goalies, and the maths that poses it:
## put a bone somewhere, bend an arm or leg to a point, close a glove on a stick.

## Where the shaft runs through a closed glove, in hand space (see tools/models/skater.py).
const GRIP := Vector3(0.0, -0.034, 0.078)
## As far as an open hand bends back from the arm.
const WRIST_FOLD: float = 1.0
## Holding the stick, a wrist bent more than this lets the shaft lie aslant in the hand, up to so far.
const GRIP_FOLD: float = 0.35
const GRIP_SLANT: float = 0.35
## How many different men there are, and the skin of each for bare hands (see tools/models/faces.py).
const TONES: Array[Color] = [Color8(205, 156, 130), Color8(222, 172, 148), Color8(182, 130, 100), Color8(134, 92, 69), Color8(206, 160, 126), Color8(218, 164, 140)]

static var _skins: Dictionary[int, ShaderMaterial] = {}

var skeleton: Skeleton3D
## Joint positions in the resting pose. The resting pose has no turns in it.
var rest: Dictionary[StringName, Vector3] = {}
var paint: ShaderMaterial
var _cloth := Cloth.new()
## Which of the men he is.
var face: int = 0
var body: MeshInstance3D
## How far each elbow is swung out to the side, 0 to 1.
var elbow_out := Vector2.ZERO
var _heads: Array[MeshInstance3D] = []
var _bone: Dictionary[StringName, int] = {}


func _init(parent: Node3D, file: String, team: TeamData, player: int, p_face: int) -> void:
	var model: Node3D = (load(file) as PackedScene).instantiate() as Node3D
	parent.add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for i: int in skeleton.get_bone_count():
		var bone: StringName = StringName(skeleton.get_bone_name(i))
		_bone[bone] = i
		rest[bone] = skeleton.get_bone_global_rest(i).origin
	paint = ShaderMaterial.new()
	paint.shader = load("res://game/shaders/kit.gdshader") as Shader
	paint.set_shader_parameter("cloth_page", load("res://assets/textures/cloth.png"))
	paint.set_shader_parameter("knit_page", load("res://assets/textures/knit.png"))
	wear(team, player, parent)
	# The pose can reach well outside the resting shape.
	var room := AABB(Vector3(-2, -0.2, -2), Vector3(4, 3.4, 4))
	for node: Node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		mesh.custom_aabb = room
		if String(mesh.name).begins_with("Head"):
			_heads.append(mesh)
		elif mesh.skin != null:
			body = mesh
	body.set_surface_override_material(0, paint)
	if body.mesh.get_surface_count() > 1:
		body.set_surface_override_material(1, Materials.visor())
	be(p_face)


## Puts him in a team's colours, with his own name and number.
func wear(team: TeamData, player: int, host: Node) -> void:
	paint.set_shader_parameter("main_colour", team.main_colour)
	paint.set_shader_parameter("trim_colour", team.trim_colour)
	paint.set_shader_parameter("accent_colour", team.accent_colour)
	paint.set_shader_parameter("pants_colour", team.pants_colour)
	paint.set_shader_parameter("helmet_colour", team.helmet_colour)
	paint.set_shader_parameter("glove_colour", team.glove_colour)
	paint.set_shader_parameter("crest", team.crest)
	paint.set_shader_parameter("design", team.design)
	paint.set_shader_parameter("second_colour", team.second_colour)
	KitPrint.put_on(paint, host, team, player)


## His sweater swings after him. Call it once the pose is done.
func swing_cloth(dt: float) -> void:
	_cloth.step(paint, skeleton.global_transform * place_of(&"hips"), body.global_basis, dt)


## Puts another man in the same kit.
func be(who: int) -> void:
	face = posmod(who, TONES.size())
	for i: int in _heads.size():
		_heads[i].visible = i == face % _heads.size()
		if _heads[i].visible:
			_heads[i].set_surface_override_material(0, _skin(i))


## Off in a fight, and after some hits.
func wear_helmet(on: bool) -> void:
	paint.set_shader_parameter("bare_head", 0.0 if on else 1.0)
	if body.mesh.get_surface_count() > 1:
		body.set_surface_override_material(1, Materials.visor() if on else Materials.unseen())


static func _skin(which: int) -> ShaderMaterial:
	if not _skins.has(which):
		var m := ShaderMaterial.new()
		m.shader = load("res://game/shaders/skin.gdshader") as Shader
		m.set_shader_parameter("face", load("res://assets/textures/faces/face_%d.webp" % which))
		_skins[which] = m
	return _skins[which]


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


## Lays a captured movement over the pose. Travel 0 keeps him on the spot, and turn
## faces him another way. Part says how much of each bone it takes, all of it if empty.
func play_clip(move: Mocap, time: float, amount: float = 1.0, travel: float = 0.0, turn: float = 0.0, part: PackedFloat32Array = []) -> void:
	var round := Quaternion(Vector3.UP, turn)
	var places: Array[Vector3] = []
	var turned: Array[Basis] = []
	var start: Vector3 = move.hips[0]
	var hip: Vector3 = move.hip(time)
	hip = round * Vector3((hip.x - start.x) * travel, hip.y, (hip.z - start.z) * travel) + Vector3(0, 0, rest[&"hips"].z)
	for i: int in Mocap.BONES.size():
		var bone: StringName = Mocap.BONES[i]
		var w: float = amount if part.is_empty() else amount * part[i]
		var now: Transform3D = skeleton.get_bone_global_pose(_bone[bone])
		turned.append(Basis(now.basis.get_rotation_quaternion().slerp(round * move.turn(i, time), w)))
		var up: int = Mocap.PARENTS[i]
		places.append(now.origin.lerp(hip, w) if up < 0 else places[up] + turned[up] * offset(Mocap.BONES[up], bone))
	for i: int in places.size():
		set_bone(Mocap.BONES[i], turned[i], places[i])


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
	var rest_hand: Basis = hand_frame(rest[hand] - rest[fore], Vector3(-0.25 * side, 0.45, -1.0), side)
	var pole: Vector3 = chest.basis * Vector3(side * 0.9, -0.45, 0.75).lerp(Vector3(side * 1.25, 0.25, 0.05), elbow_out[i])
	var fingers: Vector3 = at - shoulder
	var turn := Basis.IDENTITY
	var wrist: Vector3 = at
	for pass_number: int in 3:
		var frame: Basis = hand_frame(fingers, to_blade, side, true)
		var fold: float = frame.z.angle_to(fingers)
		if fold > GRIP_FOLD:
			frame = hand_frame(frame.z.slerp(fingers.normalized(), minf(fold - GRIP_FOLD, GRIP_SLANT) / fold), to_blade, side)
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
	var pole: Vector3 = chest.basis * Vector3(side * 0.9, -0.45, 0.75).lerp(Vector3(side * 1.25, 0.25, 0.05), elbow_out[i])
	pose_limb(upper, fore, StringName("hand" + word), shoulder, at, pole, Vector3(side * 0.9, -0.45, 0.75))
	var turn: Basis = wrist.basis.orthonormalized()
	if loose > 0.0:
		var arm: Basis = skeleton.get_bone_global_pose(_bone[fore]).basis.orthonormalized()
		turn = Basis(turn.get_rotation_quaternion().slerp(arm.get_rotation_quaternion(), loose))
	set_bone(StringName("hand" + word), turn, at)


## Puts a glove round the shaft at a point and bends the arm to reach it.
func hold(i: int, chest: Transform3D, at: Vector3, to_blade: Vector3) -> void:
	pose_arm(i, chest, grip(i, chest, at, to_blade))


## The middle of the hole through a closed glove, where the shaft should be.
func held_point(i: int) -> Vector3:
	var side: float = -1.0 if i == 0 else 1.0
	var word: String = "_L" if i == 0 else "_R"
	var hand := StringName("hand" + word)
	var rest_hand: Basis = hand_frame(rest[hand] - rest[StringName("forearm" + word)], Vector3(-0.25 * side, 0.45, -1.0), side)
	return place_of(hand) + pose_of(hand) * rest_hand * GRIP


## A hand that is not on a stick: reaches for a point with the palm facing a given way.
func open_hand(i: int, chest: Transform3D, at: Vector3, palm: Vector3, point := Vector3.ZERO) -> void:
	var side: float = -1.0 if i == 0 else 1.0
	var word: String = "_L" if i == 0 else "_R"
	var upper := StringName("upper_arm" + word)
	var fore := StringName("forearm" + word)
	var hand := StringName("hand" + word)
	var shoulder: Vector3 = chest * (rest[upper] - rest[&"chest"])
	var pole := Vector3(side * 0.8, -0.7, 0.3)
	var way: Vector3 = (at - shoulder).normalized()
	var longest: float = rest[upper].distance_to(rest[fore]) + rest[fore].distance_to(rest[hand]) - 0.005
	var wrist: Vector3 = shoulder + (at - way * 0.10 - shoulder).limit_length(longest)
	pose_limb(upper, fore, hand, shoulder, wrist, pole, Vector3(side * 0.9, -0.45, 0.75))
	var fingers: Vector3 = (Vector3(side * 0.55, 0.75, -0.25) if point == Vector3.ZERO else point).normalized()
	# A wrist only folds so far, or his sleeve comes through the glove.
	var along: Vector3 = (wrist - place_of(fore)).normalized()
	var fold: float = along.angle_to(fingers)
	if fold > WRIST_FOLD:
		fingers = along.slerp(fingers, WRIST_FOLD / fold)
	var back: Vector3 = (-palm + fingers * fingers.dot(palm)).normalized()
	var frame := Basis(back.cross(fingers) * side, back, fingers)
	var rest_hand: Basis = hand_frame(rest[hand] - rest[fore], Vector3(-0.25 * side, 0.45, -1.0), side)
	set_bone(hand, frame * rest_hand.transposed(), wrist)


## Columns: thumb side, back of the hand, along the fingers.
static func hand_frame(fingers: Vector3, thumb: Vector3, side: float, thumb_first: bool = false) -> Basis:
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
	set_bone(first, limb_frame(b - a, pole) * limb_frame(rest[second] - rest[first], rest_pole).transposed(), a)
	set_bone(second, limb_frame(c - b, pole) * limb_frame(rest[end] - rest[second], rest_pole).transposed(), b)


static func limb_frame(along: Vector3, pole: Vector3) -> Basis:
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
