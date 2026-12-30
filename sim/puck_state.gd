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
## Whose pass it is. A goalie passes too, and he is no skater.
var pass_team: int = -1
var pass_target: int = NOBODY
## It is a saucer pass, so it goes over sticks and skates.
var lobbed: bool = false


func clear_pass() -> void:
	pass_from = NOBODY
	pass_team = -1
	pass_target = NOBODY
	lobbed = false


func flat_pos() -> Vector2:
	return Vector2(pos.x, pos.z)


func copy_from(other: PuckState) -> void:
	pos = other.pos
	vel = other.vel
	carrier = other.carrier
	last_touch = other.last_touch
	pass_from = other.pass_from
	pass_team = other.pass_team
	pass_target = other.pass_target
	lobbed = other.lobbed
