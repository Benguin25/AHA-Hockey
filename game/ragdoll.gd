class_name Ragdoll
extends RefCounted
## A limp body for the biggest hits: joints as points that keep their distance
## from each other, falling and sliding in world space. For show only. The sim
## says where he ends up, and the body is drawn towards that spot.

enum Joint { HIPS, CHEST, HEAD, ARM_L, ARM_R, ELBOW_L, ELBOW_R, HAND_L, HAND_R, LEG_L, LEG_R, KNEE_L, KNEE_R, FOOT_L, FOOT_R, BUTT, HEEL }
const BONES: Array[StringName] = [&"hips", &"chest", &"head", &"upper_arm_L", &"upper_arm_R", &"forearm_L", &"forearm_R",
	&"hand_L", &"hand_R", &"thigh_L", &"thigh_R", &"shin_L", &"shin_R", &"foot_L", &"foot_R"]
## How thick he is round each joint, so he lies on the ice and not in it.
const THICK: Array[float] = [0.17, 0.19, 0.16, 0.13, 0.13, 0.09, 0.09, 0.08, 0.08, 0.15, 0.15, 0.11, 0.11, 0.10, 0.10, 0.03, 0.03]
const STEP: float = 1.0 / 120.0
const GRAVITY: float = 9.8
const PASSES: int = 10
const DRAG: float = 0.998
## Netting takes the speed out of him.
const NET_DRAG: float = 0.975
## Share of its slide a joint loses each step it touches the ice.
const RUB: float = 0.03
## How quickly the body is drawn to where the sim says he is.
const PULL: float = 5.0
## The stick follows him when it is further away than this, and slides back to him
## this fast, so that he can reach it when he gets up.
const STICK_NEAR: float = 0.75
const STICK_BACK: float = 1.1
## Parts of him the stick bounces off: joint, joint, how thick.
const SOLID: Array[Array] = [
	[Joint.HIPS, Joint.CHEST, 0.18], [Joint.CHEST, Joint.HEAD, 0.14], [Joint.LEG_L, Joint.KNEE_L, 0.11], [Joint.LEG_R, Joint.KNEE_R, 0.11],
	[Joint.KNEE_L, Joint.FOOT_L, 0.09], [Joint.KNEE_R, Joint.FOOT_R, 0.09]]
## How far over the top of the boards his middle goes, and how much of the hit's own
## tumbling is left when he gets there.
const HIPS_CLEAR: float = 0.34
const KEEP_TUMBLE: float = 0.6
## The floor beside the rink.
const FLOOR: float = 0.20
## The stick slides further on the ice than he does.
const STICK_RUB: float = 0.008
## How hard his muscles still pull each limb to where it hangs by itself, a step.
const TONE: float = 0.022
## Limits of his joints, in metres behind him: a hand, an elbow and a knee, and
## how far his head goes back and forward from his neck.
const HAND_BEHIND: float = 0.06
const ELBOW_BEHIND: float = 0.20
const KNEE_BEHIND: float = 0.10
const HEAD_BACK: float = 0.09
const HEAD_AHEAD: float = 0.17
## Where a limp limb hangs: joint, the joint it hangs from, and the way (out, up his body, behind him).
const HANGS: Array[Array] = [
	[Joint.ELBOW_L, Joint.ARM_L, Vector3(0.20, -0.17, -0.04)], [Joint.ELBOW_R, Joint.ARM_R, Vector3(0.20, -0.17, -0.04)],
	[Joint.HAND_L, Joint.ELBOW_L, Vector3(0.06, -0.10, -0.22)], [Joint.HAND_R, Joint.ELBOW_R, Vector3(0.06, -0.10, -0.22)],
	[Joint.KNEE_L, Joint.LEG_L, Vector3(0.10, -0.36, -0.20)], [Joint.KNEE_R, Joint.LEG_R, Vector3(0.14, -0.40, -0.10)],
	[Joint.FOOT_L, Joint.KNEE_L, Vector3(0.05, -0.38, 0.16)], [Joint.FOOT_R, Joint.KNEE_R, Vector3(0.05, -0.41, 0.06)]]

## How fast an arm or leg may twist round itself, radians a second.
const TWIST: float = 14.0

## Pairs that keep their distance: joint, joint, how stiffly.
const LINKS: Array[Array] = [
	[Joint.HIPS, Joint.CHEST, 1.0], [Joint.CHEST, Joint.HEAD, 1.0], [Joint.CHEST, Joint.ARM_L, 1.0], [Joint.CHEST, Joint.ARM_R, 1.0],
	[Joint.ARM_L, Joint.ARM_R, 1.0], [Joint.HIPS, Joint.LEG_L, 1.0], [Joint.HIPS, Joint.LEG_R, 1.0], [Joint.LEG_L, Joint.LEG_R, 1.0],
	[Joint.HEAD, Joint.ARM_L, 0.5], [Joint.HEAD, Joint.ARM_R, 0.5], [Joint.ARM_L, Joint.LEG_L, 0.35], [Joint.ARM_R, Joint.LEG_R, 0.35],
	[Joint.ARM_L, Joint.LEG_R, 0.35], [Joint.ARM_R, Joint.LEG_L, 0.35],
	[Joint.ARM_L, Joint.ELBOW_L, 1.0], [Joint.ELBOW_L, Joint.HAND_L, 1.0], [Joint.ARM_R, Joint.ELBOW_R, 1.0], [Joint.ELBOW_R, Joint.HAND_R, 1.0],
	[Joint.LEG_L, Joint.KNEE_L, 1.0], [Joint.KNEE_L, Joint.FOOT_L, 1.0], [Joint.LEG_R, Joint.KNEE_R, 1.0], [Joint.KNEE_R, Joint.FOOT_R, 1.0],
	[Joint.BUTT, Joint.HEEL, 1.0]]
## Pairs that never come closer, or get further apart, than this.
const NEAREST: Array[Array] = [
	[Joint.FOOT_L, Joint.LEG_L, 0.42], [Joint.FOOT_R, Joint.LEG_R, 0.42], [Joint.HAND_L, Joint.ARM_L, 0.24], [Joint.HAND_R, Joint.ARM_R, 0.24],
	[Joint.KNEE_L, Joint.CHEST, 0.42], [Joint.KNEE_R, Joint.CHEST, 0.42], [Joint.HEAD, Joint.HIPS, 0.60], [Joint.KNEE_L, Joint.KNEE_R, 0.20],
	[Joint.FOOT_L, Joint.FOOT_R, 0.18], [Joint.HAND_L, Joint.HIPS, 0.24], [Joint.HAND_R, Joint.HIPS, 0.24], [Joint.ELBOW_L, Joint.ELBOW_R, 0.36]]
const FURTHEST: Array[Array] = [
	[Joint.KNEE_L, Joint.KNEE_R, 0.70], [Joint.FOOT_L, Joint.FOOT_R, 1.05], [Joint.ELBOW_L, Joint.LEG_L, 0.72], [Joint.ELBOW_R, Joint.LEG_R, 0.72]]

var _rig: PlayerRig
var _at := PackedVector3Array()
var _was := PackedVector3Array()
var _long := PackedFloat32Array()
var _spare: float = 0.0
## The joints one step ago. He is drawn between then and now, or he would stand
## still in some frames and jump in others.
var _old := PackedVector3Array()
## How each half of each arm and leg was turned when last drawn, by bone.
var _turns: Dictionary[StringName, Basis] = {}
var _dt: float = 0.0
## How the stick lies on its two points.
var _stick: Transform3D
var _blade: Transform3D
var _up := Vector3.UP
var _net: float = 0.0


## Starts from the pose he is in. Speed is what the hit left him with, and
## way the direction he was hit in.
func _init(rig: PlayerRig, body: Transform3D, shaft: Transform3D, blade: Transform3D, speed: Vector3, way: Vector3, force: float) -> void:
	_rig = rig
	for bone: StringName in BONES:
		_at.append(body * rig.place_of(bone))
	var stick: Transform3D = body * shaft
	_at.append(stick * Vector3(0, 1, 0))
	_at.append(stick.origin)
	_up = (_at[Joint.BUTT] - _at[Joint.HEEL]).normalized()
	_stick = Transform3D(stick.basis.orthonormalized(), Vector3.ZERO)
	_blade = Transform3D(_stick.basis, stick.origin).affine_inverse() * (body * blade)
	for link: Array in LINKS:
		_long.append(_at[link[0]].distance_to(_at[link[1]]))
	# The shoulders go first and his skates are swept up from under him. Only the
	# very hardest hits lift all of him.
	var spin: float = clampf(force * 0.24, 1.5, 4.5)
	for i: int in _at.size():
		var high: float = clampf(_at[i].y / 1.6, 0.0, 1.0)
		var go: Vector3 = speed * 0.8 + way * spin * (high * 1.7 - 0.7) + Vector3.UP * (spin * lerpf(0.74, 0.30, high) * lerpf(0.8, 1.35, clampf((force - 12.0) / 6.0, 0.0, 1.0)))
		if i >= Joint.BUTT:
			go = speed * 0.6 + Vector3.UP * (1.5 if i == Joint.BUTT else 2.3) + way.rotated(Vector3.UP, 0.9) * (0.9 if i == Joint.BUTT else 1.8)
		elif i in [Joint.HAND_L, Joint.HAND_R, Joint.FOOT_L]:
			go += way.rotated(Vector3.UP, 1.4 if i == Joint.HAND_L else -1.2) * spin * 0.5
		_was.append(_at[i] - go * STEP)
	_old = _at.duplicate()
	for word: String in ["_L", "_R"]:
		for limb: Array in [["upper_arm", "forearm", "hand"], ["thigh", "shin", "foot"]]:
			var pole := Vector3(-0.9 if word == "_L" else 0.9, -0.45, 0.75) if limb[0] == "upper_arm" else Vector3.FORWARD
			for i: int in 2:
				var bone := StringName(limb[i] + word)
				var rest: Basis = PlayerRig.limb_frame(rig.offset(bone, StringName(limb[i + 1] + word)), pole)
				_turns[bone] = body.basis * rig.pose_of(bone) * rest


## Over the boards he goes, just high enough to clear them, shoulders first. The
## tumbling the hit gave him goes on, and spin tips him over the top of it.
func throw_over(out: Vector3, speed: float, top: float, spin: float) -> void:
	var middle := Vector3.ZERO
	var had := Vector3.ZERO
	for i: int in Joint.BUTT:
		middle += _at[i] / Joint.BUTT
		had += (_at[i] - _was[i]) / STEP / Joint.BUTT
	var climb: float = sqrt(2.0 * GRAVITY * maxf(top + HIPS_CLEAR - middle.y, 0.2))
	var along: Vector3 = had - out * had.dot(out)
	var go: Vector3 = out * speed + Vector3(along.x, 0.0, along.z) * 0.6 + Vector3.UP * climb
	var axis: Vector3 = Vector3.UP.cross(out) * spin
	for i: int in Joint.BUTT:
		var own: Vector3 = ((_at[i] - _was[i]) / STEP - had) * KEEP_TUMBLE
		_was[i] = _at[i] - (go + own + axis.cross(_at[i] - middle)) * STEP
	_old = _at.duplicate()


## Goal is where the sim has him, over is whether he is past the boards, and net
## the end (-1 or 1) whose net he is knocked into, or 0.
func step(dt: float, goal: Vector2, rink: RinkSpec, over: bool, net: float = 0.0) -> void:
	_net = net
	_dt = dt
	_spare += dt
	while _spare >= STEP:
		_spare -= STEP
		_old = _at.duplicate()
		_advance(goal, rink, over)


func _advance(goal: Vector2, rink: RinkSpec, over: bool) -> void:
	var off := Vector2(goal.x - _at[Joint.HIPS].x, goal.y - _at[Joint.HIPS].z)
	var pull: Vector2 = off * PULL * STEP
	for i: int in _at.size():
		var go: Vector3 = (_at[i] - _was[i]) * (DRAG if _net == 0.0 else NET_DRAG)
		_was[i] = _at[i]
		_at[i] += go + Vector3.DOWN * GRAVITY * STEP * STEP
		if i < Joint.BUTT:
			# Moves him without changing how fast he tumbles.
			_at[i] += Vector3(pull.x, 0.0, pull.y)
			_was[i] += Vector3(pull.x, 0.0, pull.y)
		elif Vector2(_at[i].x - _at[Joint.HIPS].x, _at[i].z - _at[Joint.HIPS].z).length() > STICK_NEAR and not over:
			# It slides along with him, so that he has not far to go for it.
			_at[i] += Vector3(pull.x, 0.0, pull.y)
			_was[i] += Vector3(pull.x, 0.0, pull.y)
			if _at[Joint.HEEL].y < 0.3 and _at[Joint.BUTT].y < 0.3:
				var back: Vector3 = _at[Joint.HIPS] - (_at[Joint.HEEL] + _at[Joint.BUTT]) * 0.5
				back = Vector3(back.x, 0.0, back.z).normalized() * STICK_BACK * STEP
				_at[i] += back
				_was[i] += back
	_hang()
	for pass_number: int in PASSES:
		for i: int in LINKS.size():
			_hold(LINKS[i][0], LINKS[i][1], _long[i], LINKS[i][2])
		for pair: Array in NEAREST:
			if _at[pair[0]].distance_to(_at[pair[1]]) < float(pair[2]):
				_hold(pair[0], pair[1], pair[2], 0.6)
		for pair: Array in FURTHEST:
			if _at[pair[0]].distance_to(_at[pair[1]]) > float(pair[2]):
				_hold(pair[0], pair[1], pair[2], 0.6)
		_unbend()
		_stay_human()
		_part_from_stick()
	for i: int in _at.size():
		_touch(i, rink, over and i < Joint.BUTT)


func _hold(a: int, b: int, length: float, stiff: float) -> void:
	var gap: Vector3 = _at[b] - _at[a]
	var now: float = maxf(gap.length(), 0.0001)
	var fix: Vector3 = gap * (now - length) / now * 0.5 * stiff
	_at[a] += fix
	_at[b] -= fix


## The stick is light: it gives way to him, not he to it.
func _part_from_stick() -> void:
	for part: Array in SOLID:
		var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(_at[Joint.HEEL], _at[Joint.BUTT], _at[part[0]], _at[part[1]])
		var gap: Vector3 = near[0] - near[1]
		var deep: float = float(part[2]) - gap.length()
		if deep <= 0.0 or gap.length() < 0.001:
			continue
		var along: float = near[0].distance_to(_at[Joint.HEEL]) / maxf(_at[Joint.BUTT].distance_to(_at[Joint.HEEL]), 0.01)
		var push: Vector3 = gap.normalized() * deep / (along * along + (1.0 - along) * (1.0 - along))
		_at[Joint.BUTT] += push * along
		_at[Joint.HEEL] += push * (1.0 - along)
		# Moved, not thrown.
		_was[Joint.BUTT] += push * along * 0.8
		_was[Joint.HEEL] += push * (1.0 - along) * 0.8


## Knees only bend forward.
func _unbend() -> void:
	var body: Basis = _frame(_at[Joint.LEG_R] - _at[Joint.LEG_L], _at[Joint.CHEST] - _at[Joint.HIPS])
	for i: int in 2:
		var top: Vector3 = _at[Joint.LEG_L + i]
		var knee: Vector3 = _at[Joint.KNEE_L + i]
		var foot: Vector3 = _at[Joint.FOOT_L + i]
		var wrong: float = (knee - (top + foot) * 0.5).dot(body.z)
		if wrong > 0.0:
			_at[Joint.KNEE_L + i] -= body.z * wrong * 0.5
			_at[Joint.FOOT_L + i] += body.z * wrong * 0.25


## He is limp, not made of rope: arms and legs drift to where they hang by themselves.
func _hang() -> void:
	var body: Basis = _frame(_at[Joint.ARM_R] - _at[Joint.ARM_L], _at[Joint.CHEST] - _at[Joint.HIPS])
	for hang: Array in HANGS:
		var way: Vector3 = hang[2]
		if int(hang[0]) % 2 == Joint.ARM_L % 2:
			way.x = -way.x
		var fix: Vector3 = (_at[hang[1]] + body * way - _at[hang[0]]) * TONE
		# What pulls the limb one way pulls his body the other way, or he could fly.
		_at[hang[0]] += fix * 0.6
		_was[hang[0]] += fix * 0.5
		_at[hang[1]] -= fix * 0.4
		_was[hang[1]] -= fix * 0.35


## No arm goes through his back, no leg up behind him, and his neck only gives a little.
func _stay_human() -> void:
	var ribs: Basis = _frame(_at[Joint.ARM_R] - _at[Joint.ARM_L], _at[Joint.CHEST] - _at[Joint.HIPS])
	var pelvis: Basis = _frame(_at[Joint.LEG_R] - _at[Joint.LEG_L], _at[Joint.CHEST] - _at[Joint.HIPS])
	for i: int in 2:
		_not_past(Joint.HAND_L + i, Joint.ARM_L + i, ribs.z, HAND_BEHIND)
		_not_past(Joint.ELBOW_L + i, Joint.ARM_L + i, ribs.z, ELBOW_BEHIND)
		_not_past(Joint.KNEE_L + i, Joint.LEG_L + i, pelvis.z, KNEE_BEHIND)
		# An elbow points back or out, never forward past his hand.
		var elbow: Vector3 = _at[Joint.ELBOW_L + i]
		var wrong: float = ((_at[Joint.ARM_L + i] + _at[Joint.HAND_L + i]) * 0.5 - elbow).dot(ribs.z)
		if wrong > 0.0:
			_at[Joint.ELBOW_L + i] += ribs.z * wrong * 0.4
			_at[Joint.HAND_L + i] -= ribs.z * wrong * 0.4
	_not_past(Joint.HEAD, Joint.CHEST, ribs.z, HEAD_BACK)
	_not_past(Joint.HEAD, Joint.CHEST, -ribs.z, HEAD_AHEAD)


func _not_past(joint: int, from: int, way: Vector3, most: float) -> void:
	var past: float = (_at[joint] - _at[from]).dot(way) - most
	if past > 0.0:
		_at[joint] -= way * past * 0.25
		_was[joint] -= way * past * 0.2
		_at[from] += way * past * 0.25
		_was[from] += way * past * 0.2


func _touch(i: int, rink: RinkSpec, over: bool) -> void:
	var p: Vector3 = _at[i]
	var flat := Vector2(p.x, p.z)
	var past: float = rink.boards_distance(flat) + THICK[i]
	var out: bool = over and past > THICK[i] + 0.1
	if past > 0.0 and not over and p.y < rink.board_height + rink.glass_height:
		var n: Vector2 = rink.boards_normal(flat)
		p -= Vector3(n.x, 0.0, n.y) * past
		_was[i] = _was[i].lerp(p, 0.25)
	elif over and past > 0.0 and past < THICK[i] * 2.0 + 0.15 and p.y < rink.board_height + THICK[i]:
		# Draped over the top of the boards on his way.
		var lift: float = minf(rink.board_height + THICK[i] - p.y, 0.035)
		p.y += lift
		# Lifted, not thrown: it must not leave him flying up.
		_was[i].y += lift
	if _net != 0.0 and i < Joint.BUTT:
		p = _in_net(p, THICK[i], rink)
	var ground: float = THICK[i] + (FLOOR if out else 0.0)
	if p.y < ground:
		p.y = ground
		_was[i].y = minf(_was[i].y, p.y + (p.y - _was[i].y) * 0.15) if _was[i].y > p.y else p.y
		var rub: float = STICK_RUB if i >= Joint.BUTT else RUB
		_was[i].x = lerpf(_was[i].x, p.x, rub)
		_was[i].z = lerpf(_was[i].z, p.z, rub)
	_at[i] = p


## Netting holds whatever is past the goal line.
func _in_net(p: Vector3, thick: float, rink: RinkSpec) -> Vector3:
	var deep: float = p.z * _net - rink.goal_line_z()
	if deep < 0.0:
		return p
	# The back slopes: deeper at the ice than at the bar.
	var back: float = rink.net_depth * lerpf(1.0, NetView.SHELF, clampf(p.y / rink.net_height, 0.0, 1.0)) - thick * 0.6
	var side: float = rink.net_width * 0.5 - thick * 0.6
	return Vector3(clampf(p.x, -side, side), minf(p.y, rink.net_height - thick * 0.5), (rink.goal_line_z() + minf(deep, back)) * _net)


## On his back rather than on his face.
func face_up() -> bool:
	return -_frame(_at[Joint.ARM_R] - _at[Joint.ARM_L], _at[Joint.CHEST] - _at[Joint.HIPS]).z.y > 0.0


## Which way his head points from his hips.
func lies() -> Vector2:
	var along: Vector3 = _at[Joint.HEAD] - _at[Joint.HIPS]
	return Vector2(along.x, along.z)


## Writes the body into the skeleton, and the stick into its two pieces. A
## goalie's stick is all one piece, the blade.
func show(body: Transform3D, shaft: Node3D, blade: Node3D) -> void:
	var here: Transform3D = body.affine_inverse()
	var part: float = _spare / STEP
	var world := PackedVector3Array()
	var p := PackedVector3Array()
	for i: int in _at.size():
		world.append(_old[i].lerp(_at[i], part))
		p.append(here * world[i])
	var pelvis: Basis = _turned(p, Joint.LEG_L, Joint.LEG_R, Joint.HIPS, Joint.CHEST)
	var ribs: Basis = _turned(p, Joint.ARM_L, Joint.ARM_R, Joint.HIPS, Joint.CHEST)
	var look: Basis = _turned(p, Joint.ARM_L, Joint.ARM_R, Joint.CHEST, Joint.HEAD)
	_rig.set_bone(&"hips", pelvis, p[Joint.HIPS])
	var waist := Basis(pelvis.get_rotation_quaternion().slerp(ribs.get_rotation_quaternion(), 0.5))
	var at: Vector3 = p[Joint.HIPS] + pelvis * _rig.offset(&"hips", &"spine")
	_rig.set_bone(&"spine", waist, at)
	at += waist * _rig.offset(&"spine", &"chest")
	_rig.set_bone(&"chest", ribs, at)
	var neck: Vector3 = at + ribs * _rig.offset(&"chest", &"neck")
	_rig.set_bone(&"neck", Basis(ribs.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), 0.5)), neck)
	_rig.set_bone(&"head", look, neck + look * _rig.offset(&"neck", &"head"))
	for i: int in 2:
		var word: String = "_L" if i == 0 else "_R"
		var side: float = -1.0 if i == 0 else 1.0
		var shoulder: Vector3 = at + ribs * _rig.offset(&"chest", StringName("upper_arm" + word))
		_limb(body.basis, ["upper_arm" + word, "forearm" + word, "hand" + word], shoulder, p[Joint.ELBOW_L + i], p[Joint.HAND_L + i],
			ribs * Vector3(side * 0.9, -0.45, 0.75), Vector3(side * 0.9, -0.45, 0.75))
		var hip: Vector3 = p[Joint.HIPS] + pelvis * _rig.offset(&"hips", StringName("thigh" + word))
		_limb(body.basis, ["thigh" + word, "shin" + word, "foot" + word], hip, p[Joint.KNEE_L + i], p[Joint.FOOT_L + i],
			pelvis * Vector3.FORWARD, Vector3.FORWARD)
	var up: Vector3 = (world[Joint.BUTT] - world[Joint.HEEL]).normalized()
	_stick.basis = (Basis(Quaternion(_up, up)) * _stick.basis).orthonormalized()
	_up = up
	var lies_at := Transform3D(_stick.basis, world[Joint.HEEL])
	if shaft != null:
		shaft.transform = here * lies_at * Transform3D(Basis.from_scale(Vector3(1, SkaterView.SHAFT_LENGTH, 1)), Vector3.ZERO)
	blade.transform = here * lies_at * _blade


func _limb(body: Basis, bones: Array[String], a: Vector3, b: Vector3, c: Vector3, pole: Vector3, rest_pole: Vector3) -> void:
	var first := StringName(bones[0])
	var second := StringName(bones[1])
	var end := StringName(bones[2])
	# Bones keep their length even if the points are a little off.
	var joint: Vector3 = a + (b - a).normalized() * _rig.offset(first, second).length()
	var tip: Vector3 = joint + (c - joint).normalized() * _rig.offset(second, end).length()
	var bend: Vector3 = joint - (a + tip) * 0.5
	var front: Vector3 = body * pole.lerp(bend.normalized(), clampf(bend.length() * 8.0, 0.0, 1.0))
	_rig.set_bone(first, body.transposed() * _follow(first, body * (joint - a), front) * PlayerRig.limb_frame(_rig.offset(first, second), rest_pole).transposed(), a)
	_rig.set_bone(second, body.transposed() * _follow(second, body * (tip - joint), front) * PlayerRig.limb_frame(_rig.offset(second, end), rest_pole).transposed(), joint)
	_rig.set_bone(end, _rig.pose_of(second), tip)


## Swings a bone from how it was last drawn to where it points now. An arm that
## is nearly straight has no clear front, so it only twists towards it bit by bit.
func _follow(bone: StringName, along: Vector3, front: Vector3) -> Basis:
	var y: Vector3 = along.normalized()
	var old: Basis = _turns[bone]
	var now: Basis = (Basis(Quaternion(old.y.normalized(), y)) * old).orthonormalized()
	var flat: Vector3 = front - y * front.dot(y)
	if flat.length() > 0.05:
		var off: float = now.x.signed_angle_to(flat, y)
		now = Basis(y, clampf(off, -TWIST * _dt, TWIST * _dt)) * now
	_turns[bone] = now
	return now


## How far a part has turned from the resting pose.
func _turned(p: PackedVector3Array, left: int, right: int, low: int, high: int) -> Basis:
	var rest: Basis = _frame(_rig.offset(BONES[left], BONES[right]), _rig.offset(BONES[low], BONES[high]))
	return _frame(p[right] - p[left], p[high] - p[low]) * rest.transposed()


static func _frame(across: Vector3, along: Vector3) -> Basis:
	var y: Vector3 = along.normalized()
	var x: Vector3 = (across - y * y.dot(across)).normalized()
	return Basis(x, y, x.cross(y))
