class_name Dekes
extends RefCounted
## The moves with the puck. One press does the whole move by itself.

enum Kind { DEKE, TOE_DRAG, SPIN, ONE_HAND }
const NAMES: Array[String] = ["deke", "toe_drag", "spin", "one_hand"]
## Steering across by at least this much picks the side.
const STEER: float = 0.3


## Which move was pressed this tick, or -1.
static func asked(s: SkaterState, input: SkaterInput) -> int:
	if input.deke and not s.deke_was_down:
		return Kind.DEKE
	if input.toe_drag and not s.toe_was_down:
		return Kind.TOE_DRAG
	if input.spin and not s.spin_was_down:
		return Kind.SPIN
	if input.one_hand and not s.one_hand_was_down:
		return Kind.ONE_HAND
	return -1


## Starts a move to the side he steers, or the other side from last time.
static func start(s: SkaterState, input: SkaterInput, kind: Kind, t: SimTuning) -> void:
	var right: Vector2 = s.facing_dir().orthogonal() * -1.0
	var steer: float = input.move.dot(right)
	s.deke_side = signf(steer) if absf(steer) > STEER else -s.deke_side
	s.deke_kind = kind
	s.deke_left = length(kind, t)
	s.deke_wait = s.deke_left + t.deke_cooldown
	if kind == Kind.SPIN:
		s.vel *= t.spin_speed_kept
	s.vel += right * s.deke_side * [t.deke_push, t.toe_push, t.spin_push, t.hand_push][kind]


static func length(kind: int, t: SimTuning) -> float:
	return [t.deke_time, t.toe_time, t.spin_time, t.hand_time][kind]


## 0 at the start of the move, 1 at the end.
static func progress(s: SkaterState, t: SimTuning) -> float:
	return clampf(1.0 - s.deke_left / length(s.deke_kind, t), 0.0, 1.0)


static func spinning(s: SkaterState) -> bool:
	return s.deke_left > 0.0 and s.deke_kind == Kind.SPIN


static func swing_stick(s: SkaterState, t: SimTuning, dt: float) -> void:
	var goal: float = t.deke_swing * s.deke_side
	var done: float = progress(s, t)
	match s.deke_kind:
		Kind.DEKE:
			# Sells it one way first, then goes the other.
			if done < t.deke_fake:
				goal *= -0.6
		Kind.TOE_DRAG:
			# Shows it far out on one side, then drags it in and across in front of his skates.
			goal = lerpf(-t.toe_swing, t.toe_swing, smoothstep(0.32, 0.86, done)) * s.deke_side
		Kind.SPIN:
			goal = 0.0
		Kind.ONE_HAND:
			# Far out to the side at arm's length, round the man, and back in front.
			goal = t.hand_swing * s.deke_side * smoothstep(1.0, 0.72, done)
	s.stick_angle = move_toward(s.stick_angle, deg_to_rad(goal), deg_to_rad(t.deke_swing_rate) * dt)


## How far out he holds the puck, as a share of normal.
static func reach(s: SkaterState, t: SimTuning) -> float:
	if s.deke_left <= 0.0:
		return 1.0
	var middle: float = sin(progress(s, t) * PI)
	match s.deke_kind:
		Kind.TOE_DRAG:
			# Held out, then right in by his feet, then out again on the other side.
			var done: float = progress(s, t)
			return lerpf(1.0, t.toe_reach, smoothstep(0.26, 0.56, done) * smoothstep(1.0, 0.76, done))
		Kind.SPIN:
			return lerpf(1.0, t.spin_reach, middle)
		Kind.ONE_HAND:
			return lerpf(1.0, t.hand_reach, middle)
	return 1.0
