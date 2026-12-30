class_name GoalieState
extends RefCounted

## Furthest squared distance from his centre that any part can be.
const MAX_SPAN: float = 4.0
## Ticks of puck movement he remembers. Must cover the longest reaction.
const MEMORY: int = 60


## One capsule of his body, in world space.
class Part:
	extends RefCounted
	var name: String
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var radius: float = 0.0

	func _init(p_name: String) -> void:
		name = p_name


## In his net, on his way to the bench, gone, or on his way back: see GoaliePull.
enum Out { IN, LEAVING, OUT, COMING }

var out: Out = Out.IN
## His team called him off with the buttons, and wants him off until they call him back.
var by_hand: bool = false
var team: int = 0
## Which goal line he defends: -1 or +1.
var end: float = 1.0
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing: float = 0.0
## 0 standing, 1 fully down in the butterfly.
var drop: float = 0.0
## Left and right hand: sideways, height.
var hands: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var parts: Array[Part] = [
	Part.new("body"), Part.new("pads"), Part.new("glove"), Part.new("blocker")]
## Seconds a loose puck has been within reach.
var cover_clock: float = 0.0
## Seconds he has had the puck in his glove, how long a pass has been held, and where it goes.
var hold_clock: float = 0.0
var pass_charge: float = 0.0
var pass_aim := Vector2.ZERO
## The AI: until he looks for somebody again.
var look_wait: float = 0.0
## True once he has read the current shot, with how wrong he read it.
var reading: bool = false
var read_error := Vector2.ZERO
## How far off the perfect spot he currently is, sideways.
var drift: float = 0.0
var drift_wait: float = 0.0
var screened: bool = false
## Seconds he stays on his back after a shot knocked him over.
var knocked_left: float = 0.0
## Seconds he stays tiny.
var tiny_left: float = 0.0

var _seen_pos: Array[Vector3] = []
var _seen_vel: Array[Vector3] = []


## Anywhere else he stops nothing and is in nobody's way.
func in_net() -> bool:
	return out == Out.IN


func forward() -> Vector2:
	return Vector2.from_angle(facing)


func right() -> Vector2:
	var f: Vector2 = forward()
	return Vector2(-f.y, f.x)


func watch(tick: int, puck: PuckState) -> void:
	if _seen_pos.is_empty():
		forget(puck)
	_seen_pos[tick % MEMORY] = puck.pos
	_seen_vel[tick % MEMORY] = puck.vel if puck.carrier == PuckState.NOBODY else Vector3.ZERO


## After the puck is moved to a new spot, old memories would only mislead him.
func forget(puck: PuckState) -> void:
	_seen_pos.resize(MEMORY)
	_seen_vel.resize(MEMORY)
	_seen_pos.fill(puck.pos)
	_seen_vel.fill(Vector3.ZERO)


func seen_pos(tick: int, delay: int) -> Vector3:
	return _seen_pos[posmod(tick - mini(delay, MEMORY - 1), MEMORY)]


## Speed of a loose puck. Zero while someone carried it.
func seen_vel(tick: int, delay: int) -> Vector3:
	return _seen_vel[posmod(tick - mini(delay, MEMORY - 1), MEMORY)]


func to_world(across: float, height: float) -> Vector3:
	var p: Vector2 = pos + right() * across
	return Vector3(p.x, height, p.y)


func copy_from(other: GoalieState) -> void:
	team = other.team
	end = other.end
	pos = other.pos
	vel = other.vel
	facing = other.facing
	drop = other.drop
	hands = other.hands.duplicate()
	knocked_left = other.knocked_left
	tiny_left = other.tiny_left
	hold_clock = other.hold_clock
	pass_charge = other.pass_charge
	out = other.out
	by_hand = other.by_hand
