class_name SkaterState
extends RefCounted

var id: int = 0
var team: int = 0
var pos := Vector2.ZERO
var vel := Vector2.ZERO
## Direction the body faces, in radians. 0 is +x, PI/2 is +z.
var facing: float = 0.0
## Where the stick points relative to the body, in radians.
var stick_angle: float = 0.0
var stamina: float = 1.0
var winded: bool = false
var sprinting: bool = false
var stopping: bool = false
## Seconds the shoot button has been held with the puck. 0 when not shooting.
var windup: float = 0.0
var shoot_was_down: bool = false
var pickup_wait: float = 0.0


func facing_dir() -> Vector2:
	return Vector2.from_angle(facing)


func copy_from(other: SkaterState) -> void:
	id = other.id
	team = other.team
	pos = other.pos
	vel = other.vel
	facing = other.facing
	stick_angle = other.stick_angle
	stamina = other.stamina
	winded = other.winded
	sprinting = other.sprinting
	stopping = other.stopping
	windup = other.windup
	shoot_was_down = other.shoot_was_down
	pickup_wait = other.pickup_wait
