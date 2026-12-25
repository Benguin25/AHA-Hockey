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
## Seconds the pass button has been held with the puck.
var pass_charge: float = 0.0
var pass_was_down: bool = false
var saucer_was_down: bool = false
var deke_was_down: bool = false
## Seconds left in the current deke, and until the next one is allowed.
var deke_left: float = 0.0
var deke_wait: float = 0.0
## -1 left, +1 right.
var deke_side: float = 1.0
var protecting: bool = false
## Direction to the nearest opponent, for protecting the puck.
var threat_angle: float = 0.0
## Stick back, waiting to hit a pass first time.
var one_timer_ready: bool = false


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
	pass_charge = other.pass_charge
	pass_was_down = other.pass_was_down
	saucer_was_down = other.saucer_was_down
	deke_was_down = other.deke_was_down
	deke_left = other.deke_left
	deke_wait = other.deke_wait
	deke_side = other.deke_side
	protecting = other.protecting
	threat_angle = other.threat_angle
	one_timer_ready = other.one_timer_ready
