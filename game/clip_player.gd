class_name ClipPlayer
extends RefCounted
## Plays captured movements on one skater, one after the other, and keeps his stick
## in his hands meanwhile. For show only.

## Where the stick is: his ordinary pose decides, in his top hand, held like a
## guitar, or lying on the ice.
enum Stick { POSE, TOP, GUITAR, GONE }
const SHAFT: float = SkaterView.SHAFT_LENGTH
## The blade never goes lower than this.
const FLOOR: float = 0.04


## Part of a clip.
class Cut:
	extends RefCounted
	var move: Mocap
	var from: float
	var to: float
	var speed: float
	var stick: Stick
	var loop: bool
	## How much of the clip's own wandering he does, and the way he is turned.
	var travel: float = 0.0
	var turn: float = 0.0
	## Turned this far at the start, and back to straight ahead by the end of it.
	var unwinds: float = 0.0
	## He comes down this much higher than the ice, on top of somebody. Lifted: he is there already.
	var lifts: float = 0.0
	var lifted: bool = false


var cut: Cut
var time: float = 0.0
var _next: Array[Cut] = []


## Null when the clip's file is not there. To 0 is the end of it.
static func take(title: String, from: float = 0.0, to: float = 0.0, speed: float = 1.0, stick: Stick = Stick.TOP, loop: bool = false) -> Cut:
	var move: Mocap = Mocap.take(title)
	if move == null:
		return null
	var c := Cut.new()
	c.move = move
	c.from = from
	c.to = to if to > 0.0 else move.length()
	c.speed = speed
	c.stick = stick
	c.loop = loop
	return c


## False if a clip is missing, and then nothing starts.
func start(cuts: Array[Cut]) -> bool:
	if null in cuts or cuts.is_empty():
		return false
	_next = cuts.duplicate()
	_go_on()
	return true


func stop() -> void:
	cut = null
	_next.clear()


func playing() -> bool:
	return cut != null


## True when he goes from one clip to another or starts one again, so the change can be softened.
func step(dt: float) -> bool:
	if cut == null:
		return false
	time += dt * cut.speed
	if time < cut.to:
		return false
	if not _next.is_empty():
		_go_on()
	elif cut.loop:
		time = cut.from
	else:
		cut = null
	return true


func _go_on() -> void:
	cut = _next.pop_front()
	time = cut.from


## Which way his head points when he lies down, seen from above: an angle on the ice, for
## somebody who faces -z.
static func lies(move: Mocap, at: float) -> float:
	var up: Vector3 = move.turn(0, at) * Vector3.UP
	return Vector2(up.x, up.z).angle()


## He gets up from the way he lies at the end of the piece before, without swinging round.
static func join(before: Cut, after: Cut) -> void:
	after.unwinds = before.turn - angle_difference(lies(after.move, after.from), lies(before.move, before.to))
	after.turn = after.unwinds


func unwind() -> void:
	if cut != null and cut.unwinds != 0.0:
		cut.turn = cut.unwinds * (1.0 - smoothstep(0.25, 1.0, inverse_lerp(cut.from, cut.to, time)))


func lay(rig: PlayerRig, shaft: Node3D, blade: Node3D, amount: float) -> void:
	if cut == null or amount <= 0.001:
		return
	rig.play_clip(cut.move, time, amount, cut.travel, cut.turn)
	if cut.lifts > 0.0:
		_lift(rig, cut.lifts * (1.0 if cut.lifted else smoothstep(0.3, 1.0, inverse_lerp(cut.from, cut.to, time))))
	var was: Array[Transform3D] = [shaft.transform, blade.transform]
	if cut.stick == Stick.TOP:
		in_top_hand(rig, shaft, blade)
	elif cut.stick == Stick.GUITAR:
		_like_a_guitar(rig, shaft, blade)
	if amount < 1.0:
		shaft.transform = was[0].interpolate_with(shaft.transform, amount)
		blade.transform = was[1].interpolate_with(blade.transform, amount)
		if cut.stick != Stick.GONE:
			keep_in_hand(rig, shaft, blade)


## Face down with his chest up on somebody and his feet on the ice.
static func _lift(rig: PlayerRig, high: float) -> void:
	var foot: Vector3 = rig.place_of(&"foot_L").lerp(rig.place_of(&"foot_R"), 0.5)
	var chest: Vector3 = rig.place_of(&"chest")
	var along := Vector3(chest.x - foot.x, 0.0, chest.z - foot.z)
	if along.length() < 0.3:
		return
	var tip := Basis(along.normalized().cross(Vector3.UP).normalized(), atan2(high, along.length()))
	# All read first: moving one bone takes the ones on it along.
	var poses: Array[Transform3D] = []
	for bone: StringName in Mocap.BONES:
		poses.append(Transform3D(tip * rig.pose_of(bone), foot + tip * (rig.place_of(bone) - foot)))
	for i: int in poses.size():
		rig.set_bone(Mocap.BONES[i], poses[i].basis, poses[i].origin)


## Halfway between two poses the stick is moved along so that it still runs through his top glove.
static func keep_in_hand(rig: PlayerRig, shaft: Node3D, blade: Node3D) -> void:
	var frame: Basis = PlayerRig.hand_frame(rig.rest[&"hand_L"] - rig.rest[&"forearm_L"], Vector3(0.25, 0.45, -1.0), -1.0)
	var grip: Vector3 = rig.place_of(&"hand_L") + rig.pose_of(&"hand_L") * frame * PlayerRig.GRIP
	var up: Vector3 = shaft.transform.basis.y.normalized()
	var along: float = clampf((grip - shaft.position).dot(up), SHAFT * 0.5, SHAFT - 0.05)
	var off: Vector3 = grip - (shaft.position + up * along)
	shaft.position += off
	blade.position += off


## The shaft runs through his closed top glove.
static func in_top_hand(rig: PlayerRig, shaft: Node3D, blade: Node3D) -> void:
	var frame: Basis = PlayerRig.hand_frame(rig.rest[&"hand_L"] - rig.rest[&"forearm_L"], Vector3(0.25, 0.45, -1.0), -1.0)
	var hand: Transform3D = Transform3D(rig.pose_of(&"hand_L"), rig.place_of(&"hand_L")) * Transform3D(frame, Vector3.ZERO)
	var up: Vector3 = -hand.basis.x.normalized()
	var top: Vector3 = hand * PlayerRig.GRIP
	var long: float = SHAFT - 0.12
	# With his arm down he lets the blade rest on the ice in front of him. Only a
	# raised arm lifts it.
	var raised: float = smoothstep(1.15, 1.65, top.y)
	if raised < 1.0:
		var ahead: Vector3 = rig.pose_of(&"hips") * Vector3(-0.35, 0.0, -1.0)
		ahead = Vector3(ahead.x, 0.0, ahead.z).normalized()
		var tall: float = clampf(top.y - FLOOR, 0.05, long * 0.98)
		var resting: Vector3 = (Vector3.UP * tall - ahead * sqrt(long * long - tall * tall)).normalized()
		up = resting.slerp(up, raised).normalized()
	# Beside him, not through him.
	var hips: Basis = rig.pose_of(&"hips")
	up = (top - (top - up * long + StickRoom.way_round(rig, top, top - up * long, hips * Vector3.FORWARD))).normalized()
	var start: Vector3 = top - up * long
	if start.y < FLOOR:
		# It lies on the ice instead of going through it.
		var drop: float = clampf(top.y - FLOOR, -long * 0.95, long * 0.95)
		var out := Vector3(-up.x, 0.0, -up.z)
		out = out.normalized() if out.length() > 0.05 else Vector3.FORWARD
		start = top + out * sqrt(long * long - drop * drop) + Vector3.DOWN * drop
		up = (top - start).normalized()
	_place(shaft, blade, start, up, hand.basis.y)


## Neck in the left hand, strummed with the right.
static func _like_a_guitar(rig: PlayerRig, shaft: Node3D, blade: Node3D) -> void:
	var left: Vector3 = rig.place_of(&"hand_L")
	var right: Vector3 = rig.place_of(&"hand_R")
	var front: Vector3 = rig.pose_of(&"chest") * Vector3.FORWARD
	var up: Vector3 = (left - right).normalized()
	_place(shaft, blade, right - up * 0.38 + front * 0.03, up, front)


static func _place(shaft: Node3D, blade: Node3D, start: Vector3, up: Vector3, beside: Vector3) -> void:
	var side: Vector3 = (beside - up * beside.dot(up)).normalized()
	# Off the ice the toe is up, like when he holds it with both hands.
	var raised: float = maxf(smoothstep(0.08, 0.45, start.y), smoothstep(0.15, 0.55, absf(up.y)))
	if raised > 0.0:
		var wanted: Vector3 = SkaterView.toe_across(up, side.cross(up)).cross(-up)
		side = side.rotated(up, side.signed_angle_to(wanted, up) * raised).normalized()
	shaft.transform = Transform3D(Basis(side, up, side.cross(up)).scaled_local(Vector3(1, SHAFT, 1)), start)
	# The blade sits on the end of it, the way SkaterView._bend_arms joins them.
	var toe: Vector3 = (side.cross(up) - up).normalized()
	var face: Vector3 = toe.cross(up).normalized()
	var turn := Basis(face, face.cross(toe), -toe)
	blade.transform = Transform3D(turn, start - turn * SkaterView.BLADE_JOINT)
