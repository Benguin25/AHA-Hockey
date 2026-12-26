class_name StickRoom
extends RefCounted
## Keeps a skater's stick out of his own body. For show only.

## Each part of him as a rod: from bone, to bone, and how thick he is there.
const PARTS: Array[Array] = [
	[&"hips", &"chest", 0.15], [&"chest", &"neck", 0.15], [&"neck", &"head", 0.10], [&"upper_arm_L", &"upper_arm_R", 0.11],
	[&"thigh_L", &"shin_L", 0.085], [&"thigh_R", &"shin_R", 0.085], [&"shin_L", &"foot_L", 0.065], [&"shin_R", &"foot_R", 0.065]]

## Air between him and the shaft.
const ROOM: float = 0.03
## Closer to the end that stays put, swinging the other end does not help.
const NEAR_END: float = 0.2
const FRONT: float = 0.6
const FURTHEST: float = 0.55


## How deep the shaft is in the worst part of him, in metres.
static func depth(rig: PlayerRig, shaft: Transform3D) -> float:
	var worst: float = 0.0
	for part: Array in PARTS:
		var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(shaft.origin, shaft * Vector3.UP, rig.place_of(part[0]), rig.place_of(part[1]))
		worst = maxf(worst, float(part[2]) - near[0].distance_to(near[1]))
	return worst


## How far the free end of a stick has to go for the rest of it to pass beside him
## when the other end stays where it is. Ahead is the way he faces.
static func way_round(rig: PlayerRig, fixed: Vector3, free: Vector3, ahead: Vector3) -> Vector3:
	var out := Vector3.ZERO
	for pass_number: int in 6:
		var clear: bool = true
		for part: Array in PARTS:
			var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(fixed, free + out, rig.place_of(part[0]), rig.place_of(part[1]))
			var gap: Vector3 = near[0] - near[1]
			var deep: float = float(part[2]) + ROOM - gap.length()
			var along: float = near[0].distance_to(fixed) / maxf(fixed.distance_to(free + out), 0.01)
			if deep <= 0.0 or along < NEAR_END:
				continue
			clear = false
			# Rather round the front of him, so that it never jumps from one side to the other.
			out += (gap.normalized() + ahead * FRONT).normalized() * deep / along
		if clear:
			break
	return out.limit_length(FURTHEST)
