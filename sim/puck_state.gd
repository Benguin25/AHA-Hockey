class_name PuckState
extends RefCounted

const NOBODY: int = -1

## Centre of the puck.
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var carrier: int = NOBODY
## Last skater to touch it.
var last_touch: int = NOBODY
## While a pass is on its way: who made it and who it is for. A pass to open
## ice has no target.
var pass_from: int = NOBODY
var pass_target: int = NOBODY


func clear_pass() -> void:
	pass_from = NOBODY
	pass_target = NOBODY


func flat_pos() -> Vector2:
	return Vector2(pos.x, pos.z)


func copy_from(other: PuckState) -> void:
	pos = other.pos
	vel = other.vel
	carrier = other.carrier
	last_touch = other.last_touch
	pass_from = other.pass_from
	pass_target = other.pass_target
