class_name PuckState
extends RefCounted

const NOBODY: int = -1

## Centre of the puck.
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var carrier: int = NOBODY
## Last skater to touch it.
var last_touch: int = NOBODY


func flat_pos() -> Vector2:
	return Vector2(pos.x, pos.z)


func copy_from(other: PuckState) -> void:
	pos = other.pos
	vel = other.vel
	carrier = other.carrier
	last_touch = other.last_touch
