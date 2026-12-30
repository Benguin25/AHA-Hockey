class_name MovingFan
extends Node3D
## Somebody in the stands with joints, for the few seats right by the camera.
## He takes the place of the frozen man who sits there, in the same clothes.

const MODEL: String = "res://assets/models/fans_moving.glb"
enum Pose { LAP, CLAP, GASP, HEAD, CHEER, DUCK, POINT }
## Seconds from one pose to the next, and how quickly a head turns.
const CHANGE: float = 0.30
const TURNS: float = 7.0
## His left arm is on his -x side.
const SIDES: Array[String] = ["L", "R"]


## Where his hands go (for his left, in the head's or the chest's frame), and the rest of him.
class Shape:
	var hand := Vector3.ZERO
	var on_head: bool = false
	var fingers := Vector3.UP
	var palm := Vector3.RIGHT
	## Where the elbow points.
	var elbow := Vector3(-1.0, -0.6, 0.0)
	var lean: float = 6.0
	var stands: float = 0.0
	var shock: float = 0.0

	static func make(p_hand: Vector3, p_on_head: bool, p_fingers: Vector3, p_palm: Vector3, p_elbow: Vector3, p_lean: float, p_stands: float, p_shock: float) -> Shape:
		var s := Shape.new()
		s.hand = p_hand
		s.on_head = p_on_head
		s.fingers = p_fingers
		s.palm = p_palm
		s.elbow = p_elbow
		s.lean = p_lean
		s.stands = p_stands
		s.shock = p_shock
		return s


## What he does from when on, by the clock of whoever moves him.
var plan: Array = [[0.0, Pose.LAP]]
## What he looks at, in the world. INF is straight ahead.
var watches := Vector3.INF
## Turns his whole upper body to it as well, 0 to 1.
var twists: float = 0.35
var _man: Skeleton3D
var _paint: ShaderMaterial
var _bones: Dictionary[String, int] = {}
var _rest: Dictionary[String, Vector3] = {}
var _turned: Dictionary[String, Basis] = {}
var _at: Dictionary[String, Vector3] = {}
var _look := Vector2.ZERO
var _beat: float = 0.0
var _shapes: Array[Shape] = []


func build(kind: String, dress: Color, paint: ShaderMaterial, where: Transform3D) -> void:
	transform = where
	var model: Node3D = (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child(model)
	for skin: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if String(skin.name) != kind:
			skin.visible = false
			continue
		_paint = paint.duplicate() as ShaderMaterial
		_paint.set_shader_parameter("own", Vector4(dress.r, dress.g, dress.b, dress.a))
		_paint.set_shader_parameter("standing", false)
		skin.material_override = _paint
		skin.layers = ArenaView.STANDS_LAYER
		skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skin.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 3.5, 3))
		_man = skin.get_node(skin.skeleton) as Skeleton3D
	for i: int in _man.get_bone_count():
		var called: String = _man.get_bone_name(i)
		if called.begins_with(kind + "_"):
			_bones[called.trim_prefix(kind + "_")] = i
	for bone: String in _bones:
		_rest[bone] = _man.get_bone_global_rest(_bones[bone]).origin
	_beat = dress.g * 40.0
	_shapes = [
		Shape.make(Vector3(-0.13, -0.36, -0.36), false, Vector3(0.25, -0.35, -1.0), Vector3(0.1, -1.0, 0.2), Vector3(-1.0, -0.5, 0.5), 6.0, 0.0, 0.0),
		Shape.make(Vector3(-0.045, -0.02, -0.34), false, Vector3(0.15, 0.8, -0.8), Vector3(1.0, 0.0, 0.0), Vector3(-1.0, -0.8, 0.2), 9.0, 0.0, 0.0),
		Shape.make(Vector3(-0.085, -0.17, -0.13), true, Vector3(0.25, 1.0, 0.0), Vector3(0.3, 0.0, 1.0), Vector3(-0.8, -1.0, -0.3), 2.0, 0.25, 0.8),
		Shape.make(Vector3(-0.150, 0.0, 0.0), true, Vector3(0.68, 0.85, 0.15), Vector3(0.85, -0.7, 0.0), Vector3(-1.0, 0.15, -0.25), 0.0, 0.55, 1.0),
		Shape.make(Vector3(-0.32, 0.36, -0.10), true, Vector3(-0.1, 1.0, 0.0), Vector3(0.3, 0.0, -1.0), Vector3(-1.0, 0.0, -0.3), 0.0, 1.0, 0.7),
		Shape.make(Vector3(-0.12, 0.06, 0.04), true, Vector3(0.6, 0.7, 0.6), Vector3(0.4, -1.0, 0.0), Vector3(-1.0, 0.2, -0.8), 38.0, 0.0, 0.5),
		Shape.make(Vector3(-0.13, -0.36, -0.36), false, Vector3(0.25, -0.35, -1.0), Vector3(0.1, -1.0, 0.2), Vector3(-1.0, -0.5, 0.5), 0.0, 0.7, 0.8)]


func head_spot() -> Vector3:
	return global_transform * (_at["head"] if "head" in _at else Vector3(0, 1.2, 0))


## Once a drawn frame. clock is the time the plan counts in.
func move(clock: float, dt: float) -> void:
	var i: int = 0
	while i + 1 < plan.size() and clock >= float(plan[i + 1][0]):
		i += 1
	var now: Shape = _shapes[plan[i][1]]
	var was: Shape = _shapes[plan[maxi(i - 1, 0)][1]]
	var share: float = smoothstep(0.0, 1.0, (clock - float(plan[i][0])) / CHANGE)
	_beat += dt
	var lean: float = lerpf(was.lean, now.lean, share) + sin(_beat * 1.3) * 1.2
	var stands: float = lerpf(was.stands, now.stands, share)
	var shock: float = lerpf(was.shock, now.shock, share)
	_paint.set_shader_parameter("shock", shock)
	var want := Vector2.ZERO
	if watches != Vector3.INF:
		var to: Vector3 = global_transform.affine_inverse() * watches - Vector3(0.0, 1.2 + 0.4 * stands, 0.0)
		want = Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		want = want.clamp(Vector2(-2.3, -0.5), Vector2(2.3, 0.9))
	_look = _look.lerp(want, 1.0 - exp(-TURNS * dt)) if clock > 0.05 else want
	_pose_body(lean, stands)
	for side: int in 2:
		_pose_arm(side, was, now, share, plan[i][1] == Pose.POINT, plan[i][1] == Pose.CLAP)
	for bone: String in _bones:
		var parent: int = _man.get_bone_parent(_bones[bone])
		var over: Basis = _turned[_man.get_bone_name(parent).get_slice("_", 1) + ("_" + _man.get_bone_name(parent).get_slice("_", 2) if _man.get_bone_name(parent).get_slice_count("_") > 2 else "")] if parent >= 0 else Basis.IDENTITY
		_man.set_bone_pose_rotation(_bones[bone], (over.inverse() * _turned[bone]).orthonormalized().get_rotation_quaternion())
	_man.set_bone_pose_position(_bones["root"], _at["root"])


## Everything but the arms, from the feet up.
func _pose_body(lean: float, stands: float) -> void:
	var sits: float = 1.0 - stands
	var thigh := Basis(Vector3.RIGHT, deg_to_rad(84.0 * sits))
	var shin := Basis(Vector3.RIGHT, deg_to_rad(-2.0 * sits))
	# As high as his legs hold him, and forward as he gets up, so his feet stay put.
	var leg: Vector3 = _rest["lowerleg01_L"] - _rest["upperleg01_L"]
	var low: Vector3 = _rest["foot_L"] - _rest["lowerleg01_L"]
	var foot: Vector3 = thigh * leg + shin * low
	var hips := Vector3(0.0, _rest["foot_L"].y - foot.y, -0.16 * stands)
	var twist: float = _look.x * twists
	_turned["root"] = Basis(Vector3.UP, twist * 0.25 * stands)
	_at["root"] = hips + (_rest["root"] - _rest["upperleg01_L"]) * Vector3(0, 1, 1)
	for side: String in SIDES:
		_turned["upperleg01_" + side] = thigh
		_turned["lowerleg01_" + side] = shin
		_turned["foot_" + side] = Basis.IDENTITY
	var bend := Basis(Vector3.RIGHT, deg_to_rad(-lean * 0.34))
	var up: String = "root"
	for bone: String in ["spine05", "spine03", "spine01"]:
		_turned[bone] = Basis(Vector3.UP, twist / 3.0) * _turned[up] * bend if up != "root" else Basis(Vector3.UP, twist / 3.0) * bend
		_step(bone, up)
		up = bone
	var head := Basis.from_euler(Vector3(_look.y, clampf(_look.x, twist - 1.25, twist + 1.25), 0.0))
	_turned["neck01"] = Basis(_turned["spine01"].get_rotation_quaternion().slerp(head.get_rotation_quaternion(), 0.45))
	_step("neck01", "spine01")
	_turned["head"] = head
	_step("head", "neck01")
	_turned["jaw"] = head * Basis(Vector3.RIGHT, deg_to_rad(-9.0) * float(_paint.get_shader_parameter("shock")))
	_step("jaw", "head")


func _step(bone: String, from: String) -> void:
	_at[bone] = _at[from] + _turned[from] * (_rest[bone] - _rest[from])


func _pose_arm(side: int, was: Shape, now: Shape, share: float, points: bool, claps: bool) -> void:
	var s: String = "_" + SIDES[side]
	var flip := Vector3(1.0 if side == 0 else -1.0, 1.0, 1.0)
	_turned["clavicle" + s] = _turned["spine01"]
	_step("clavicle" + s, "spine01")
	_step("upperarm01" + s, "clavicle" + s)
	var shoulder: Vector3 = _at["upperarm01" + s]
	var goal: Vector3 = _hand(was, flip).lerp(_hand(now, flip), share)
	if was.on_head != now.on_head:
		# Out and round, not through his own face.
		goal += _turned["spine01"] * (Vector3(-0.17, 0.0, -0.12) * flip) * sin(share * PI)
	var fingers: Vector3 = _way(was, was.fingers, flip).lerp(_way(now, now.fingers, flip), share).normalized()
	var palm: Vector3 = _way(was, was.palm, flip).lerp(_way(now, now.palm, flip), share)
	var pole: Vector3 = _way(was, was.elbow, flip).lerp(_way(now, now.elbow, flip), share)
	if claps:
		goal += _turned["spine01"] * Vector3(-flip.x * 0.09 * absf(sin(_beat * 9.0)), 0.0, 0.0) * share
	if points and side == 1 and watches != Vector3.INF:
		var there: Vector3 = (global_transform.affine_inverse() * watches - shoulder).normalized()
		goal = goal.lerp(shoulder + there * 0.52, share)
		fingers = fingers.lerp(there, share).normalized()
	# Two bones to a point.
	var a: Vector3 = _rest["lowerarm01" + s] - _rest["upperarm01" + s]
	var b: Vector3 = _rest["wrist" + s] - _rest["lowerarm01" + s]
	var to: Vector3 = goal - shoulder
	var far: float = clampf(to.length(), absf(a.length() - b.length()) + 0.02, (a.length() + b.length()) * 0.995)
	var way: Vector3 = to.normalized()
	var along: float = (a.length_squared() - b.length_squared() + far * far) / (2.0 * far)
	var out: Vector3 = (pole - way * pole.dot(way)).normalized() * sqrt(maxf(a.length_squared() - along * along, 0.0))
	var elbow: Vector3 = shoulder + way * along + out
	var wrist: Vector3 = shoulder + way * far
	var chest: Basis = _turned["spine01"]
	_turned["upperarm01" + s] = Basis(Quaternion((chest * a).normalized(), (elbow - shoulder).normalized())) * chest
	_at["lowerarm01" + s] = elbow
	var upper: Basis = _turned["upperarm01" + s]
	_turned["lowerarm01" + s] = Basis(Quaternion((upper * b).normalized(), (wrist - elbow).normalized())) * upper
	_at["wrist" + s] = wrist
	# At rest his hand carries on from his forearm, palm in and down.
	var had: Basis = _frame(b, Vector3(0.7 * flip.x, -0.7, 0.0))
	_turned["wrist" + s] = _frame(fingers, palm) * had.inverse()


func _hand(shape: Shape, flip: Vector3) -> Vector3:
	if shape.on_head:
		return _at["head"] + _turned["head"] * (shape.hand * flip + Vector3(0.0, 0.06, -0.03))
	return _at["spine01"] + _turned["spine01"] * (shape.hand * flip)


func _way(shape: Shape, what: Vector3, flip: Vector3) -> Vector3:
	return _turned["head" if shape.on_head else "spine01"] * (what * flip)


static func _frame(along: Vector3, side: Vector3) -> Basis:
	var x: Vector3 = along.normalized()
	var y: Vector3 = (side - x * side.dot(x)).normalized()
	return Basis(x, y, x.cross(y))
