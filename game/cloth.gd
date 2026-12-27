class_name Cloth
extends RefCounted
## The loose sweater of one man. A weight on a spring follows his hips: when he
## starts, stops, turns or is hit, the cloth is late, and the kit shader bends
## the hem and the sleeves by as much. For show only.

## How hard it pulls back to him, and how soon it stops swinging.
const PULL: float = 130.0
const CALM: float = 9.0
## How much of his own change of speed it misses out on, and of the air at speed.
const LATE: float = 0.85
const AIR: float = 0.55
## It never hangs further off him than this (metres), nor swings faster.
const FURTHEST: float = 0.085
const FASTEST: float = 2.2
## The air flaps it from the first speed (m/s), and most from the second.
const FLAP_FROM: float = 3.0
const FLAP_FULL: float = 11.0
const FLAP: float = 0.0065
## A jump this long in one frame is a man put somewhere else.
const JUMP: float = 1.2

var _at := Vector3.INF
var _speed := Vector3.ZERO
var _off := Vector3.ZERO
var _swing := Vector3.ZERO
var _clock: float = 0.0


## Hips is where they are in the world, and space is the model's own.
func step(paint: ShaderMaterial, hips: Vector3, space: Basis, dt: float) -> void:
	if dt < 0.0005:
		return
	if not _at.is_finite() or _at.distance_to(hips) > JUMP:
		_at = hips
		_speed = Vector3.ZERO
		_off = Vector3.ZERO
		_swing = Vector3.ZERO
	var now: Vector3 = (hips - _at) / dt
	_at = hips
	# The steps of the game and of the picture do not line up, so this jitters.
	var was: Vector3 = _speed
	_speed = _speed.lerp(now, 1.0 - exp(-24.0 * dt))
	_swing -= (_speed - was) * LATE
	var left: float = minf(dt, 0.1)
	while left > 0.0:
		var bit: float = minf(left, 1.0 / 120.0)
		left -= bit
		_swing += (-_off * PULL - _swing * CALM - _speed * AIR) * bit
		_swing = _swing.limit_length(FASTEST)
		_off = (_off + _swing * bit).limit_length(FURTHEST)
	var fast: float = clampf(inverse_lerp(FLAP_FROM, FLAP_FULL, _speed.length()), 0.0, 1.0)
	_clock = fmod(_clock + dt * (6.0 + 16.0 * fast), TAU * 100.0)
	paint.set_shader_parameter("sway", space.inverse() * _off)
	paint.set_shader_parameter("flap", FLAP * fast + 0.03 * minf(_swing.length(), 0.3) * _off.length() / FURTHEST)
	paint.set_shader_parameter("flap_clock", _clock)


func still_off() -> Vector3:
	return _off
