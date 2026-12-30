class_name GoalieView
extends Node3D
## Draws a goalie. Body, pads and arms sit on the exact shapes that stop pucks.

const PARTS: int = 4

const LEAN: float = 0.62
## A raised hand stays this far out to the side of his shoulder and in front of it.
const ARM_OUT := Vector2(0.16, 0.34)

var _rig: PlayerRig
var _stick: MeshInstance3D
## Both ends of every part, last tick and this tick.
var _before := PackedVector3Array()
var _now := PackedVector3Array()
var _look := Vector2.ZERO
var _drops := Vector2.ZERO
var _slide: float = 0.0
var _speed: float = 0.0
var _beat: float = 0.0
var _gaze := Vector2.ZERO
var _last := Vector3.ZERO
## 0 to 1: just stopped one, holding the puck, beaten, his team scored.
var _jolt: float = 0.0
var _hug: float = 0.0
var _mood: float = 0.0
var holding: bool = false
## The whistle has gone and he is lying on it, and how far down he is.
var covering: bool = false
var _cover: float = 0.0
## Winding up to pass, and seconds since he let it go.
var _wind: float = 0.0
var _throw: float = 9.0
var _drawn_back: float = 0.0
var _reach: float = 0.0
const THROW_TIME: float = 0.55
var _mood_goal: float = 0.0
var rink: RinkSpec
## Flattened by a shot: his spot and how long he stays there, from the sim.
var _spot := Vector2.ZERO
var _end: float = 1.0
## Skating to the bench or back, and how much of that is in his legs.
var _skates: bool = false
var _stride: float = 0.0
var _knocked: float = 0.0
var _doll: Ragdoll
var _launch: float = 0.0
var _launch_wait: float = 0.0
## The pose he is getting up from, and how much of it is left.
var _old_pose: Array[Transform3D] = []
var _old_stick: Transform3D
var _old_left: float = 0.0
## He starts getting up this long before the sim gives him back, and takes this long.
const RISE_FROM: float = 0.30
const RISE_TIME: float = 0.55


func build(team: int) -> void:
	var kit: TeamData = League.team(team)
	# The last name on the roster is the goalie.
	_rig = PlayerRig.new(self, "res://assets/models/goalie.glb", kit, kit.skaters(), team)
	_stick = find_child("Stick", true, false) as MeshInstance3D
	_stick.material_override = Materials.painted(0.45)


## How quickly he shrinks and grows, in times his own size a second.
const GROWS: float = 2.5
## How small a tiny goalie is.
var tiny: float = 1.0
var _size: float = 1.0
var _size_goal: float = 1.0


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
	_spot = g.pos
	_end = g.end
	_knocked = g.knocked_left
	_size_goal = tiny if g.tiny_left > 0.0 else 1.0
	_skates = g.out != GoalieState.Out.IN
	visible = g.out != GoalieState.Out.OUT
	_wind = clampf(g.pass_charge * 3.0, 0.0, 1.0)
	_look = Vector2(_look.y, g.facing)
	_drops = Vector2(_drops.y, g.drop)


## A shot hit him this hard, 0 to 1.
func jolt(strength: float) -> void:
	_jolt = maxf(_jolt, strength)


## A shot this fast takes him off his feet.
func flatten(speed: float) -> void:
	_launch = speed
	_launch_wait = SkaterView.LAUNCH_WAIT


## He passed it on.
func throw_it() -> void:
	_throw = 0.0


## Where the puck is while he has it: in his glove, or under it.
func in_glove() -> Vector3:
	return global_transform * (_rig.place_of(&"hand_L") + _rig.pose_of(&"hand_L") * Vector3(0.0, -0.02, 0.0))


## He is about to throw his stick, so a loose one is drawn in his hand from now on.
func drop_stick() -> void:
	_stick.visible = false


## 1 is his stick hand back over his shoulder, below 0 is out in front of him.
func reach(back: float) -> void:
	_reach = back


func stick_hand() -> Vector3:
	return global_transform * _rig.held_point(1)


## Back on his skates at once, for when everyone is placed somewhere.
func recover() -> void:
	_doll = null
	_launch = 0.0
	_old_left = 0.0


## 1 arms up, -1 beaten and hanging his head, 0 back to work.
func feel(mood: float) -> void:
	_mood_goal = mood


func show_state(blend: float, puck: Vector3, dt: float) -> void:
	var at := PackedVector3Array()
	for i: int in PARTS * 2:
		at.append(_before[i].lerp(_now[i], blend))
	var yaw: float = -lerp_angle(_look.x, _look.y, blend) - PI * 0.5
	_cover = lerpf(_cover, 1.0 if covering else 0.0, 1.0 - exp(-9.0 * dt))
	_drawn_back = lerpf(_drawn_back, _wind if holding else 0.0, 1.0 - exp(-14.0 * dt))
	_throw += dt
	var toss: float = smoothstep(0.0, 0.10, _throw) * smoothstep(THROW_TIME, 0.22, _throw)
	var drop: float = maxf(lerpf(_drops.x, _drops.y, blend), _cover)
	# Everything below is in his own space: -z towards the puck.
	var middle: Vector3 = (at[2] + at[3]) * 0.5
	_size = move_toward(_size, _size_goal, dt * GROWS)
	transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * _size), Vector3(middle.x, 0, middle.z))
	var here: Transform3D = transform.affine_inverse()
	var moved: Vector3 = basis.inverse() * (position - _last) / maxf(dt, 0.001)
	if moved.length() > 15.0:
		moved = Vector3.ZERO
	_last = position
	_slide = lerpf(_slide, clampf(moved.x, -5.0, 5.0), 1.0 - exp(-12.0 * dt))
	_speed = lerpf(_speed, minf(moved.length(), 5.0), 1.0 - exp(-12.0 * dt))
	_stride = lerpf(_stride, 1.0 if _skates else 0.0, 1.0 - exp(-6.0 * dt))
	_beat += _speed * lerpf(1.1, 0.28, _stride) * dt
	_jolt *= exp(-7.0 * dt)
	_hug = lerpf(_hug, 1.0 if holding else 0.0, 1.0 - exp(-9.0 * dt))
	_mood = lerpf(_mood, _mood_goal, 1.0 - exp(-4.0 * dt))
	var to_puck: Vector3 = here * puck
	_gaze = _gaze.lerp(Vector2(clampf(atan2(-to_puck.x, -to_puck.z), -1.1, 1.1),
		clampf(atan2(1.45 - to_puck.y, Vector2(to_puck.x, to_puck.z).length()), 0.0, 0.9)), 1.0 - exp(-14.0 * dt))
	var proud: float = maxf(_mood, 0.0)
	var beaten: float = maxf(-_mood, 0.0)
	for i: int in at.size():
		at[i] = here * at[i]

	# Crouched and bent forward when standing, upright on his knees when down.
	var bend: float = lerpf(LEAN, 0.30, drop) + 0.28 * _jolt + 0.10 * _hug + 0.55 * _cover + 0.35 * beaten - 0.55 * proud + 0.20 * toss
	var shuffle: float = sin(_beat * TAU) * clampf(_speed / 2.0, 0.0, 1.0) * (1.0 - drop)
	var hip := Vector3(at[0].x, lerpf(0.84, 0.56, drop) + 0.03 * absf(shuffle) + 0.10 * proud, lerpf(0.20, 0.12, drop) + 0.05 * _jolt)
	# He leans the way he pushes.
	var tip: float = clampf((at[1].x - at[0].x) * -0.8 - _slide * 0.06, -0.4, 0.4)
	var pelvis := Basis(Vector3.BACK, tip * 0.5) * Basis(Vector3.RIGHT, -bend * 0.5)
	# Shoulders turn back to wind up, and through the pass.
	var twist: float = 0.55 * _drawn_back - 0.50 * toss
	var ribs := Basis(Vector3.UP, twist) * Basis(Vector3.BACK, tip) * Basis(Vector3.RIGHT, -bend)
	_rig.set_bone(&"hips", pelvis, hip)
	var spot: Vector3 = hip + pelvis * _rig.offset(&"hips", &"spine")
	_rig.set_bone(&"spine", Basis(Vector3.BACK, tip * 0.8) * Basis(Vector3.RIGHT, -bend * 0.8), spot)
	spot += ribs * _rig.offset(&"spine", &"chest")
	_rig.set_bone(&"chest", ribs, spot)
	var chest := Transform3D(ribs, spot)
	spot += ribs * _rig.offset(&"chest", &"neck")
	var look := Basis(Vector3.UP, _gaze.x * 0.8) * Basis(Vector3.RIGHT, -_gaze.y * 0.8 - 0.05 - 0.7 * beaten + 0.3 * proud)
	_rig.set_bone(&"neck", Basis(ribs.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), 0.5)), spot)
	spot += look * _rig.offset(&"neck", &"head")
	_rig.set_bone(&"head", look, spot)

	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var word: String = "_L" if i == 0 else "_R"
		var foot: Vector3 = at[2 + i]
		var top: Vector3 = hip + pelvis * _rig.offset(&"hips", StringName("thigh" + word))
		# Standing, he is on his edges with knees in. Down, the shins lie out along the ice.
		# Moving across, one skate reaches while the other pushes, then they close up.
		var reach: float = shuffle * 0.13 * side
		var stand := Vector3(foot.x + side * 0.05 + reach, 0.15 + 0.05 * maxf(sin(_beat * TAU + i * PI), 0.0) * clampf(_speed / 2.0, 0.0, 1.0), foot.z + 0.02)
		# Long pushes back and out while he skates.
		var kick: float = sin(_beat * TAU + i * PI) * _stride * clampf(_speed / 3.0, 0.0, 1.0)
		stand += Vector3(side * 0.10 * maxf(-kick, 0.0) - reach * _stride, 0.10 * maxf(-kick - 0.4, 0.0), -0.34 * kick)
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
	var glove: Vector3 = at[5].lerp(chest * Vector3(-0.05, -0.12, -0.34), _hug)
	glove = glove.lerp(chest.origin + Vector3(-0.42, 0.62, -0.1), proud)
	# Back to throw, out after it, or flat on the ice on top of it.
	glove = glove.lerp(chest.origin + Vector3(-0.44, -0.34, 0.06), _drawn_back)
	glove = glove.lerp(chest.origin + Vector3(-0.04, -0.30, -0.60), toss)
	glove = glove.lerp(Vector3(-0.12, 0.11, hip.z - 0.72), _cover)
	_rig.open_hand(0, chest, glove, Vector3(0.15, 0.2, -1.0).lerp(Vector3(0.2, 0.3, 1.0), _hug).lerp(Vector3(0.0, -1.0, -0.1), _cover))
	# The blade lies flat across the ice in front of him. The shaft leans up to
	# the blocker at the angle the stick is made with, so that decides the spot.
	var grip: Vector3 = at[7] + Vector3(0, 0.25, 0) * proud
	grip = _in_front(1, chest, grip)
	grip += Vector3(0.0, 0.45 * absf(_reach), 0.55 * _reach)
	var lean: float = clampf((grip.z + 0.52) / maxf(grip.y, 0.2), 0.0, 0.9)
	var up: Vector3 = Vector3(0.60, 0.80 * cos(lean), 0.80 * sin(lean))
	var heel: Vector3 = grip - up * (grip.y / up.y)
	_stick.transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, lean), heel)
	_rig.hold(1, chest, grip, -up)
	_go_limp(dt)
	_rig.swing_cloth(dt)


## A hand right by his own shoulder would fold his arm back into his mask. It goes
## out in front and to the side of it instead.
func _in_front(i: int, chest: Transform3D, hand: Vector3) -> Vector3:
	var side: float = -1.0 if i == 0 else 1.0
	var shoulder: Vector3 = chest * _rig.offset(&"chest", &"upper_arm_L" if i == 0 else &"upper_arm_R")
	var off: Vector3 = hand - shoulder
	var high: float = smoothstep(-0.30, 0.0, off.y)
	var clear := Vector3(side * maxf(off.x * side, ARM_OUT.x), off.y, minf(off.z, -ARM_OUT.y))
	return shoulder + off.lerp(clear, high)


## Off his feet and into the netting, then up again.
func _go_limp(dt: float) -> void:
	if _launch > 0.0 and _knocked > 0.0:
		var into := Vector3(0.0, 0.0, _end)
		_doll = Ragdoll.new(_rig, global_transform, _stick.transform, _stick.transform, into * 2.5, into, _launch * 0.42)
		_launch = 0.0
	elif _launch > 0.0:
		_launch_wait -= dt
		if _launch_wait <= 0.0:
			_launch = 0.0
	if _doll != null:
		_doll.step(minf(dt, 0.1), _spot, rink, false, _end)
		_doll.show(global_transform, null, _stick)
		if _knocked < RISE_FROM:
			_old_pose = _rig.snapshot()
			_old_stick = _stick.transform
			_old_left = 1.0
			_doll = null
	elif _old_left > 0.0:
		_old_left = maxf(_old_left - dt / RISE_TIME, 0.0)
		var amount: float = smoothstep(0.0, 1.0, _old_left)
		_rig.blend_from(_old_pose, amount)
		_stick.transform = _stick.transform.interpolate_with(_old_stick, amount)
