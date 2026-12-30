class_name CameraShots
extends Camera3D
## Every view that is not the play camera: behind the menu, the walk-up to the
## first faceoff, the goal, and the end of the game.

enum Show { NONE, MENU, INTRO, GOAL, FINAL, REPLAY, FIGHT, REPAIR, BENCH, CARRY, GOOFY }

## Seconds after the puck crosses the line before the picture cuts.
const GOAL_DELAY: float = 0.45
## How slow time runs while the scorer is on screen.
const GOAL_SPEED: float = 0.55
## Metres from the scorer, and how far round from straight ahead the shot starts.
const REACH: float = 5.0
const DRIFT: float = 0.35
## A replay watches a hit from this close and low.
const REPLAY_REACH: float = 4.6
const REPLAY_HEIGHT: float = 0.85
const FIGHT_REACH: float = 3.5
const FIGHT_TURN: float = 0.35
## Over the shoulders of the men on your bench: outside the boards, up, and along them.
const BENCH_SEAT := Vector3(2.0, 2.15, 1.0)
const BENCH_LENS: float = 58.0
## A man who is carried off: how far along his way the camera stands, beside it, and how high.
const CARRY_AHEAD: float = 5.2
const CARRY_ASIDE: float = 3.4
const CARRY_HEIGHT: float = 1.45
## High behind the net, a little off the middle, away from where the shot came from.
const BEHIND_NET := Vector3(0.9, 2.9, 2.6)
## Its lens with the puck far out and at the net, and how far out far is.
const NET_LENS := Vector2(30.0, 44.0)
const NET_FAR: float = 14.0
## How much it looks at the net and not at the puck.
const NET_SHARE: float = 0.45


## A move from one spot to another.
class Move:
	extends RefCounted
	var from: Vector3
	var to: Vector3
	var look_from: Vector3
	var look_to: Vector3
	var lens: float
	var time: float
	## Watches the play instead of a fixed spot.
	var tracks: bool

	func _init(p_from: Vector3, p_to: Vector3, a: Vector3, b: Vector3, p_lens: float, p_time: float, p_tracks: bool = false) -> void:
		from = p_from
		to = p_to
		look_from = a
		look_to = b
		lens = p_lens
		time = p_time
		tracks = p_tracks


var showing: Show = Show.NONE
var _moves: Array[Move] = []
var _at: int = 0
var _clock: float = 0.0
var _seen := Vector3.ZERO
var _angle: float = 0.0
## Where the goal camera is swinging round to, or INF, and how much further back it goes.
var _swings_to: float = INF
var _back_up: float = 0.0
var _rink: RinkSpec
## Where a fight is watched from, against the line between the two men.
var _from_fight: float = 0.0
## A replay that stays in one place looks from here.
var _fixed := Vector3.INF


func setup(rink: RinkSpec) -> void:
	_rink = rink
	near = 0.1
	far = 200.0


## others are the players who must not stand between him and the camera.
func begin(show: Show, subject := Vector3.ZERO, facing := Vector2.UP, others: Array[Vector2] = []) -> void:
	showing = show
	_at = 0
	_clock = 0.0
	_seen = subject
	_swings_to = INF
	_back_up = 0.0
	_moves.clear()
	match show:
		Show.MENU:
			_moves = [
				Move.new(Vector3(9, 3.2, 17), Vector3(10, 2.6, 6), Vector3.ZERO, Vector3.ZERO, 38, 13, true),
				Move.new(Vector3(-16, 15, 34), Vector3(-4, 17, 31), Vector3(0, 5, -4), Vector3(0, 5, -4), 58, 12),
				Move.new(Vector3(4, 2.0, -21), Vector3(8, 2.4, -20), Vector3.ZERO, Vector3.ZERO, 34, 13, true),
				Move.new(Vector3(2, 1.7, 12), Vector3(-3, 1.7, 5), Vector3(-14, 1.6, 9), Vector3(-14, 1.6, 1), 44, 9),
			]
		Show.INTRO:
			_moves = [
				Move.new(Vector3(-10, 11.0, 27), Vector3(-5, 9.5, 20), Vector3(1, 9.5, -8), Vector3(0, 8.0, -8), 62, 2.7),
				Move.new(Vector3(-6.2, 1.9, 9.6), Vector3(-7.2, 1.7, 5.0), Vector3(-14.5, 1.15, 7.2), Vector3(-14.5, 1.1, 2.8), 40, 2.3),
				Move.new(Vector3(8.0, 1.5, 1.6), Vector3(5.0, 1.1, 0.9), Vector3(0, 1.0, 0), Vector3(0, 0.9, 0), 36, 2.6),
			]
		Show.GOAL, Show.FINAL:
			# In front of him, but always from the open side, never from behind the net.
			var open := Vector2(-subject.x * 0.5, -subject.z).normalized()
			var deep: float = smoothstep(8.0, 24.0, absf(subject.z))
			_angle = _clear_side(Vector2(subject.x, subject.z), facing.lerp(open, 0.85 * deep).angle(), others)
			_goal_view(subject, 0.0)
	current = show != Show.NONE
	if show != Show.FINAL:
		h_offset = 0.0
	if not _moves.is_empty():
		_moved()


## The angle nearest the one we want that has nobody in the way.
func _clear_side(at: Vector2, wanted: float, others: Array[Vector2], reach: float = REACH) -> float:
	var best: float = wanted
	var best_score: float = -INF
	for i: int in 25:
		var angle: float = wanted + (i - 12) * PI / 14.0
		var eye: Vector2 = at + Vector2.from_angle(angle + DRIFT * 0.5) * reach
		var room: float = 1.5 - maxf(_rink.boards_distance(eye) + 0.5, 0.0)
		for other: Vector2 in others:
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(other, at.lerp(eye, 0.12), eye)
			room = minf(room, near.distance_to(other))
		var score: float = room - absf(angle - wanted) * 0.35
		if score > best_score:
			best_score = score
			best = angle
	return best


## The side of a fight the picture is not taken from: the one with less ice.
static func behind_fight(spot: Vector2, angle: float) -> Vector2:
	var across: Vector2 = Vector2.from_angle(angle).orthogonal()
	return across if across.dot(spot) > 0.0 else -across


## The two of them from the side, close.
func begin_fight(spot: Vector3, angle: float, others: Array[Vector2]) -> void:
	showing = Show.FIGHT
	_clock = 0.0
	_seen = spot
	h_offset = 0.0
	var at := Vector2(spot.x, spot.z)
	var across: Vector2 = -behind_fight(at, angle)
	_angle = _clear_side(at, across.angle(), others, FIGHT_REACH)
	# Always from the side of them, so neither hides the other.
	var beside: float = across.angle()
	_angle = beside + clampf(angle_difference(beside, _angle), -FIGHT_TURN, FIGHT_TURN)
	_from_fight = _angle - angle
	current = true
	advance(0.0, spot)


## Two men putting glass in, from the ice behind them and a little to one side.
func begin_repair(hole: Vector3, into: Vector3) -> void:
	showing = Show.REPAIR
	h_offset = 0.0
	fov = 44.0
	var along: Vector3 = into.cross(Vector3.UP)
	if along.dot(hole) > 0.0:
		along = -along
	current = true
	look_at_from_position(hole + into * 4.7 + along * 2.6 + Vector3.UP * 1.9, hole + into * 0.6 + Vector3.UP * 1.45)


## Beside the way of two men who take somebody off, a bit ahead of them.
## A longer way if they have to drag him.
func begin_carry(from: Vector3, way: Vector3, longer: bool = false) -> void:
	showing = Show.CARRY
	h_offset = 0.0
	fov = 40.0
	var side: Vector3 = way.cross(Vector3.UP)
	var aside: float = CARRY_ASIDE * (1.35 if longer else 1.0)
	var ends: Vector3 = from + way * CARRY_AHEAD * (1.25 if longer else 1.0)
	var best: Vector3 = ends + side * aside
	var other: Vector3 = ends - side * aside
	if _rink.boards_distance(Vector2(other.x, other.z)) < _rink.boards_distance(Vector2(best.x, best.z)):
		best = other
	var out: Vector2 = _rink.boards_normal(Vector2(best.x, best.z))
	var over: float = maxf(_rink.boards_distance(Vector2(best.x, best.z)) + 0.6, 0.0)
	_fixed = Vector3(best.x - out.x * over, CARRY_HEIGHT, best.z - out.y * over)
	_seen = from
	current = true
	advance(0.0, from)


## Something goofy: whoever shows it also says where to watch it from, every frame.
func watch_goofy(eye: Vector3, look: Vector3, lens: float) -> void:
	h_offset = 0.0
	fov = lens
	look_at_from_position(eye, look)


## Picks where to watch a moment from. others are in the way.
func begin_replay(m: Replay.Moment, subject: Vector3, others: Array[Vector2]) -> void:
	showing = Show.REPLAY
	_clock = 0.0
	_seen = subject
	_fixed = Vector3.INF
	h_offset = 0.0
	if m.kind == SimEvent.GOAL:
		# Over the net, so the shooter, the shot and where it goes in are all in the picture.
		var end: float = signf(m.spot.y)
		var side: float = 1.0 if subject.x < 0.0 else -1.0
		_fixed = Vector3(BEHIND_NET.x * side, BEHIND_NET.y, (_rink.goal_line_z() + BEHIND_NET.z) * end)
	else:
		# Across the hit, from the side with the most ice.
		var spot := Vector2(subject.x, subject.z)
		var inside: Vector2 = -spot.normalized() if spot.length() > 1.0 else Vector2.RIGHT
		var wanted: Vector2 = inside
		if m.way.length() > 0.1:
			var across: Vector2 = m.way.normalized().orthogonal()
			wanted = (across * (1.0 if across.dot(inside) >= 0.0 else -1.0) + inside * 0.5).normalized()
		_angle = _clear_side(spot, wanted.angle(), others, REPLAY_REACH)
	current = true
	advance(0.0, subject)


## They turn round each other, and the picture goes with them.
## The whole team is in the picture now. Along the bench it is seen from the ice, a little ahead.
func see_team(which: int, ahead: Vector2) -> void:
	if showing != Show.GOAL:
		return
	_back_up = 0.001
	if which == Celly.Together.BENCH:
		var off := Vector2(-_rink.bench_side, 0.0)
		_swings_to = (off * 0.45 + ahead * 0.9).angle() - DRIFT + _clock * 0.18


func turn_with(angle: float) -> void:
	_angle = angle + _from_fight


## Is the second man of the fight on the right of the picture?
func second_on_right() -> bool:
	return sin(_from_fight) > 0.0


func finish() -> void:
	showing = Show.NONE
	current = false


## subject is the play for the menu, or the man of the moment. Returns false
## once the shot has run its length.
func advance(dt: float, subject: Vector3) -> bool:
	if showing == Show.NONE:
		return false
	_clock += dt
	if showing == Show.REPAIR or showing == Show.GOOFY:
		return true
	if showing == Show.CARRY:
		_seen = _seen.lerp(subject, 1.0 - exp(-5.0 * dt))
		look_at_from_position(_fixed, _seen + Vector3(0.0, 0.75, 0.0))
		return true
	if showing == Show.BENCH:
		_seen = _seen.lerp(subject, 1.0 - exp(-3.0 * dt))
		fov = BENCH_LENS
		# Room for the coach's panel on the right.
		h_offset = 0.6
		var middle: float = (_rink.half_length() - _rink.corner_radius) / 6.0
		look_at_from_position(Vector3(_rink.bench_x(BENCH_SEAT.x), BENCH_SEAT.y, middle + BENCH_SEAT.z), _seen + Vector3(0, 0.4, 0))
		return true
	if showing == Show.REPLAY:
		_seen = _seen.lerp(subject, 1.0 - exp(-9.0 * dt))
		_replay_view()
		return true
	if showing == Show.FIGHT:
		_seen = _seen.lerp(subject, 1.0 - exp(-4.0 * dt))
		fov = 38.0
		var eye: Vector2 = Vector2(_seen.x, _seen.z) + Vector2.from_angle(_angle) * FIGHT_REACH
		look_at_from_position(Vector3(eye.x, 1.55, eye.y), _seen + Vector3(0, 1.12, 0))
		return true
	if showing == Show.GOAL or showing == Show.FINAL:
		_seen = _seen.lerp(subject, 1.0 - exp(-14.0 * dt))
		if _back_up > 0.0:
			_back_up = move_toward(_back_up, 1.0, dt * 0.8)
		if is_finite(_swings_to):
			_angle = lerp_angle(_angle, _swings_to, 1.0 - exp(-1.8 * dt))
		_goal_view(_seen, _clock)
		return true
	_seen = _seen.lerp(subject, 1.0 - exp(-2.5 * dt))
	if _clock >= _moves[_at].time:
		_clock = 0.0
		_at += 1
		if _at == _moves.size():
			_at = 0
			if showing == Show.INTRO:
				finish()
				return false
	_moved()
	return true


func _moved() -> void:
	var move: Move = _moves[_at]
	var t: float = smoothstep(-0.15, 1.15, _clock / move.time)
	fov = move.lens
	look_at_from_position(move.from.lerp(move.to, t), _seen + Vector3(0, 0.8, 0) if move.tracks else move.look_from.lerp(move.look_to, t))


func _replay_view() -> void:
	if _fixed.is_finite():
		var line: float = _rink.goal_line_z() * signf(_fixed.z)
		fov = lerpf(NET_LENS.y, NET_LENS.x, smoothstep(2.0, NET_FAR, Vector2(_seen.x, _seen.z - line).length()))
		var at := _seen.lerp(Vector3(0, 0.6, line), NET_SHARE)
		# Never further down than the goal line, or it would end up looking at the ice behind it.
		at.z = minf(absf(at.z), absf(line)) * signf(line)
		look_at_from_position(_fixed, at + Vector3(0, 0.2, 0))
		return
	fov = 44.0
	var at := Vector2(_seen.x, _seen.z) + Vector2.from_angle(_angle + _clock * 0.10) * REPLAY_REACH
	var over: float = _rink.boards_distance(at) + 0.7
	if over > 0.0:
		at -= _rink.boards_normal(at) * over
	look_at_from_position(Vector3(at.x, REPLAY_HEIGHT, at.y), _seen + Vector3(0.001, 0.85, 0.001))


## Low and in front of him, drifting round slowly.
func _goal_view(subject: Vector3, t: float) -> void:
	var drift: float = _angle + DRIFT - t * 0.18
	var reach: float = REACH + smoothstep(0.0, 1.0, _back_up) * 0.7 if showing == Show.GOAL else REACH + 1.1
	# Leave room for the goal sign on the left.
	h_offset = 0.0 if showing == Show.FINAL else -0.8
	fov = 40.0
	var at := Vector2(subject.x, subject.z) + Vector2.from_angle(drift) * reach
	# Stay on the ice, out of the net and clear of the glass.
	at.y = clampf(at.y, -_rink.goal_line_z() + 0.9, _rink.goal_line_z() - 0.9)
	var over: float = _rink.boards_distance(at) + 1.0
	if over > 0.0:
		at -= _rink.boards_normal(at) * over
	var eye := Vector3(at.x, 1.35, at.y)
	if eye.distance_to(subject) < 2.0:
		eye.y = 3.0
	look_at_from_position(eye, subject + Vector3(0, 1.15, 0) + Vector3(0.001, 0, 0.001))
