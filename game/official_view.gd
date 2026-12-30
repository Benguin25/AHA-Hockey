class_name OfficialView
extends SkaterView
## A referee, a linesman or one of the rink crew: the skater model without a stick.

## 1 is an arm straight up: a penalty is coming.
var arm_up: bool = false
var _raised: float = 0.0
## 1 is bent right over, holding the puck above the dot.
var stoop: float = 0.0
var _stooped: float = 0.0
## Where each hand is in the world, and how much it is really there.
var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var held: Array[float] = [0.0, 0.0]
## Which way each palm faces when it holds something, in the world.
var palms: Array[Vector3] = [Vector3.UP, Vector3.UP]
## 1 is standing up straight with something heavy in his hands.
var carries: float = 0.0
## And how high he reaches with it, 0 to 1.
var lifts: float = 0.0
## 1 is down by something on the ice, with a bent back.
var crouch: float = 0.0
## 1 is down on his knees with a hand over the ice, to count somebody out.
var slaps: float = 0.0
## 1 is on one leg with his head down, held up by others.
var limp: float = 0.0
## 1 is walking in a captured way, with a limp if hobbles. Kneels: he goes down on one knee
## when he crouches.
var walks: float = 0.0
var hobbles: bool = false
var kneels: bool = false
var pace: float = 0.0
var _walked: float = 0.0
const LEGS: PackedFloat32Array = [1.0, 0.7, 0.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
const HOBBLING: PackedFloat32Array = [1.0, 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
## Metres a second at which the feet in the captured walks do not slide.
const WALK_PACE: float = 1.15
const HOBBLE_PACE: float = 0.75
## Where in the kneeling clip he stands and where he is down.
const KNEEL := Vector2(0.95, 2.4)
## Metres of him round some of his bones.
const THICK: Dictionary[StringName, float] = {&"head": 0.14, &"chest": 0.21, &"hips": 0.18}
## The call he is showing, and for how long he has been.
var signal_for: String = ""
var _signal_time: float = 0.0
var _signalling: float = 0.0
var _last_signal: String = ""


func build_official(which: int) -> void:
	build(load("res://data/officials.tres") as TeamData, which, which * 3 + 1)
	_rig.paint.set_shader_parameter("stripes", 1.0)
	_rig.paint.set_shader_parameter("armband", 1.0 if which == 0 else 0.0)
	_shaft.visible = false
	_blade.visible = false


## The men who put new glass in.
func build_crew(which: int) -> void:
	build(load("res://data/crew.tres") as TeamData, which, which * 2 + 3)
	_shaft.visible = false
	_blade.visible = false


## Where the middle of his glove is, in the world.
func hand_at(i: int) -> Vector3:
	return global_transform * _rig.held_point(i)


## The men who take somebody off the ice.
func build_medic(which: int) -> void:
	kneels = true
	build(load("res://data/medics.tres") as TeamData, which, which * 2 + 4)
	_shaft.visible = false
	_blade.visible = false


## A player who lost his stick, helped off by others.
func build_hurt(kit: TeamData, man: int, looks: int, bare: bool) -> void:
	build(kit, man, looks)
	_shaft.visible = false
	_blade.visible = false
	_rig.wear_helmet(not bare)
	hobbles = true


## A player with nothing in his hands and no helmet.
func build_bare(kit: TeamData, man: int, looks: int) -> void:
	build(kit, man, looks)
	_shaft.visible = false
	_blade.visible = false
	wear_helmet(false)


## Any captured movement, over and over or once, if it is on this PC.
func enact(title: String, loop: bool = true, speed: float = 1.0) -> void:
	var cut: ClipPlayer.Cut = ClipPlayer.take(title, 0.0, 0.0, speed, ClipPlayer.Stick.POSE, loop)
	if cut != null:
		_run([cut])


## Flat on his back from a blow in the face, and he stays there.
func topple() -> void:
	var falls: ClipPlayer.Cut = ClipPlayer.take("flying_back_death", 0.05, 1.20, 1.1, ClipPlayer.Stick.POSE)
	var hurts: ClipPlayer.Cut = ClipPlayer.take("writhing_in_pain", 0.0, 0.0, 0.8, ClipPlayer.Stick.POSE, true)
	if falls == null or hurts == null:
		flatten(Vector2.from_angle(PI * 0.5), -PI * 0.5, 2.0, 1)
		return
	hurts.turn = ClipPlayer.lies(hurts.move, 0.0) - ClipPlayer.lies(falls.move, falls.to)
	_run([falls, hurts])
	_soften(0.10)


func rest_clips() -> void:
	_clips.stop()


## Where his head is, in the world.
func head_place() -> Transform3D:
	return global_transform * Transform3D(_rig.pose_of(&"head"), _rig.place_of(&"head"))


func wear_helmet(on: bool) -> void:
	_rig.wear_helmet(on)


## How far he has to be lifted, turned like this, so that no part of him is in the ice.
func lift_for(turned: Basis) -> float:
	var lift: float = 0.0
	for bone: StringName in THICK:
		lift = maxf(lift, THICK[bone] - (turned * _rig.place_of(bone)).y)
	return lift


## How far his body leans forward as he stands, from his skates to his head, in radians.
func lean() -> float:
	var up: Vector3 = _rig.place_of(&"head") - (_rig.place_of(&"foot_L") + _rig.place_of(&"foot_R")) * 0.5
	return atan2(-up.z, up.y)


## A player ran him over: down he goes, and up again after this long.
func flatten(push: Vector2, facing: float, down_time: float, roll: int) -> void:
	if _left:
		facing = PI - facing
		push.x = -push.x
	_drop(angle_difference(facing, push.angle()), down_time, roll, push.length())


func stooped() -> float:
	return _stooped


func _lay_moves(now: SkaterState, t: SimTuning, dt: float) -> void:
	super._lay_moves(now, t, dt)
	_pose_signal(dt)
	_stooped = _ease(_stooped, stoop, 7.0, dt)
	if carries > 0.01:
		# Straight back and long legs. He leans away from the weight, then drives it up.
		_pose.pull(&"hip", Vector3(0.0, lerpf(0.93, 0.97, lifts), lerpf(0.07, -0.02, lifts)), carries)
		_pose.pull(&"pelvis", Vector3(0.06, 0.0, 0.0), carries)
		_pose.pull(&"chest", Vector3(lerpf(0.10, 0.02, lifts), 0.0, 0.0), carries)
		_pose.pull(&"head", Vector3(-0.12 * lifts, 0.0, 0.0), carries)
	if crouch > 0.01:
		_pose.pull(&"hip", Vector3(0.0, 0.60, 0.16), crouch)
		_pose.pull(&"pelvis", Vector3(0.40, 0.0, 0.0), crouch)
		_pose.pull(&"chest", Vector3(0.70, 0.0, 0.0), crouch)
		_pose.pull(&"head", Vector3(-0.25, 0.0, 0.0), crouch)
		_pose.pull(&"foot_l", Vector3(-0.24, 0.0, -0.10), crouch)
		_pose.pull(&"foot_r", Vector3(0.24, 0.0, 0.16), crouch)
	if slaps > 0.01:
		_pose.pull(&"hip", Vector3(0.0, 0.50, 0.22), slaps)
		_pose.pull(&"pelvis", Vector3(0.55, 0.0, 0.0), slaps)
		_pose.pull(&"chest", Vector3(1.0, 0.0, 0.0), slaps)
		_pose.pull(&"head", Vector3(-0.35, 0.0, 0.0), slaps)
		_pose.pull(&"foot_l", Vector3(-0.22, 0.05, 0.42), slaps)
		_pose.pull(&"foot_r", Vector3(0.22, 0.05, 0.50), slaps)
	if limp > 0.01:
		_pose.pull(&"hip", Vector3(0.0, 0.88, 0.06), limp)
		_pose.pull(&"chest", Vector3(0.32, 0.0, 0.0), limp)
		_pose.pull(&"head", Vector3(0.42, 0.10, 0.0), limp)
		_pose.pull(&"foot_l", Vector3(-0.16, 0.24, 0.30), limp)
		_pose.pull(&"foot_r", Vector3(0.08, 0.0, 0.0), limp * 0.8)
	if _stooped > 0.01:
		_pose.pull(&"hip", Vector3(0.0, 0.80, 0.20), _stooped)
		_pose.pull(&"pelvis", Vector3(0.55, 0.0, 0.0), _stooped)
		_pose.pull(&"chest", Vector3(1.02, 0.18, 0.0), _stooped)
		_pose.pull(&"head", Vector3(0.10, 0.0, 0.0), _stooped)
		_pose.pull(&"foot_l", Vector3(-0.27, 0.0, 0.02), _stooped)
		_pose.pull(&"foot_r", Vector3(0.27, 0.0, 0.02), _stooped)


## Where both hands are for a call, from the chest, and how far he bends for it.
## Beat runs from 0 to 1 and back, twice a second or so.
static func sign_of(call: String, time: float) -> Array:
	var beat: float = 0.5 - 0.5 * cos(time * 11.0)
	var round: float = time * 9.0
	match call:
		"hooking", "holding":
			# Tugs something in to his belly.
			return [Vector3(-0.13, -0.10, lerpf(-0.52, -0.22, beat)), Vector3(0.13, -0.10, lerpf(-0.52, -0.22, beat)), 0.12]
		"tripping", "trip":
			# Chops at his own leg.
			return [Vector3(-0.30, -0.40, -0.10), Vector3(0.24, lerpf(-0.50, -0.78, beat), lerpf(-0.42, -0.20, beat)), 0.62]
		"high_stick":
			# Two fists on a stick by his head.
			return [Vector3(0.10, 0.24 + 0.05 * beat, -0.30), Vector3(0.14, 0.42 + 0.05 * beat, -0.26), 0.0]
		"interference":
			# Arms crossed in front of him.
			return [Vector3(0.20, 0.04, -0.30), Vector3(-0.20, 0.08, -0.34), 0.0]
		"boarding":
			# A fist into the open hand.
			return [Vector3(-0.06, 0.02, -0.38), Vector3(lerpf(0.34, 0.03, beat), 0.02, -0.38), 0.0]
		"charging":
			# Fists rolling round each other.
			return [Vector3(-0.08, 0.02 + 0.13 * sin(round), -0.36 + 0.13 * cos(round)), Vector3(0.08, 0.02 - 0.13 * sin(round), -0.36 - 0.13 * cos(round)), 0.0]
		"cross_checking":
			# Both fists out and back.
			return [Vector3(-0.17, 0.05, lerpf(-0.24, -0.58, beat)), Vector3(0.17, 0.05, lerpf(-0.24, -0.58, beat)), 0.0]
		"slashing":
			# The edge of one hand on the other arm.
			return [Vector3(-0.10, -0.02, -0.42), Vector3(0.05, lerpf(0.26, 0.04, beat), -0.44), 0.0]
		"roughing":
			# A fist out to the side.
			return [Vector3(-0.30, -0.42, -0.10), Vector3(lerpf(0.30, 0.62, beat), 0.12, -0.10), 0.0]
		"delay_of_game":
			# An open hand that lobs something up and away.
			return [Vector3(-0.30, -0.42, -0.10), Vector3(0.22, lerpf(-0.25, 0.60, beat), lerpf(-0.42, -0.24, beat)), 0.0]
		"offside":
			return [Vector3(-0.30, -0.42, -0.10), Vector3(0.20, 0.62, -0.06), 0.0]
		"knockout":
			# Both arms over his head, crossing and out again: it is over.
			return [Vector3(lerpf(0.12, -0.46, beat), lerpf(0.60, 0.44, beat), -0.16), Vector3(lerpf(-0.12, 0.46, beat), lerpf(0.60, 0.44, beat), -0.20), 0.0]
		"icing":
			# Arms folded.
			return [Vector3(0.15, -0.06, -0.26), Vector3(-0.15, -0.02, -0.29), 0.0]
	# Anything else: points where it happened.
	return [Vector3(-0.30, -0.42, -0.10), Vector3(0.36, 0.12, -0.46), 0.0]


## Upright while he shows it.
func _pose_signal(dt: float) -> void:
	if signal_for != "":
		if signal_for != _last_signal:
			_signal_time = 0.0
		_last_signal = signal_for
	_signalling = _ease(_signalling, 1.0 if signal_for != "" else 0.0, 7.0, dt)
	_signal_time += dt
	if _signalling > 0.01:
		var bend: float = sign_of(_last_signal, _signal_time)[2]
		_pose.pull(&"hip", Vector3(0.0, 0.94 - 0.12 * bend, 0.04 + 0.16 * bend), _signalling)
		_pose.pull(&"chest", Vector3(0.10 + bend, 0.0, 0.0), _signalling)
		_pose.pull(&"pelvis", Vector3(0.08 + 0.4 * bend, 0.0, 0.0), _signalling)


## The captured legs go in before the arms, which hold on to things in the world.
func _bend_legs() -> void:
	super._bend_legs()
	if walks > 0.01:
		var walk: Mocap = Mocap.take("injured_walk" if hobbles else "walking")
		if walk != null:
			_walked += _dt * pace / (HOBBLE_PACE if hobbles else WALK_PACE)
			_rig.play_clip(walk, fmod(_walked, walk.length()), walks * smoothstep(0.0, 0.3, pace), 0.0, 0.0, HOBBLING if hobbles else LEGS)
	if kneels and crouch > 0.01:
		var knee: Mocap = Mocap.take("kneeling_down")
		if knee != null:
			_rig.play_clip(knee, lerpf(KNEEL.x, KNEEL.y, crouch), minf(crouch * 4.0, 1.0), 0.0, 0.0, HOBBLING)
	if walks > 0.01 or kneels:
		_chest = Transform3D(_rig.pose_of(&"chest"), _rig.place_of(&"chest"))


func _bend_arms() -> void:
	_raised = _ease(_raised, 1.0 if arm_up else 0.0, 8.0, get_process_delta_time())
	var pump: float = sin(_gait.phase * TAU + 0.5) * clampf(_effort, 0.0, 1.0)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var hand := Vector3(side * 0.34, -0.42 + 0.05 * absf(pump), -0.14 - 0.24 * pump * side)
		if i == 1:
			hand = hand.lerp(Vector3(0.20, 0.62, -0.06), _raised)
		if i == 0:
			# The other hand rests on his knee.
			hand = hand.lerp(Vector3(-0.16, -0.46, -0.16), _stooped)
		if _signalling > 0.01:
			hand = hand.lerp(sign_of(_last_signal, _signal_time)[i], _signalling)
		var at: Vector3 = _chest.origin + hand.rotated(Vector3.UP, _pose.chest.y * 0.6)
		_rig.pose_arm(i, _chest, Transform3D(Basis.IDENTITY, at), 1.0)
		if held[i] > 0.0:
			# An open hand on it, from wherever his arm was swinging.
			var there: Vector3 = global_transform.affine_inverse() * hands[i]
			_rig.open_hand(i, _chest, at.lerp(there, held[i]), (global_basis.inverse() * palms[i]).normalized(), Vector3(0.0, 0.25, -1.0))
