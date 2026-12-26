class_name CameraShots
extends Camera3D
## Every view that is not the play camera: behind the menu, the walk-up to the
## first faceoff, the goal, and the end of the game.

enum Show { NONE, MENU, INTRO, GOAL, FINAL }

## Seconds after the puck crosses the line before the picture cuts.
const GOAL_DELAY: float = 0.45
## How slow time runs while the scorer is on screen.
const GOAL_SPEED: float = 0.55
## Metres from the scorer, and how far round from straight ahead the shot starts.
const REACH: float = 5.0
const DRIFT: float = 0.35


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
var _rink: RinkSpec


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
static func _clear_side(at: Vector2, wanted: float, others: Array[Vector2]) -> float:
	var best: float = wanted
	var best_score: float = -INF
	for i: int in 25:
		var angle: float = wanted + (i - 12) * PI / 14.0
		var eye: Vector2 = at + Vector2.from_angle(angle + DRIFT * 0.5) * REACH
		var room: float = 1.5
		for other: Vector2 in others:
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(other, at.lerp(eye, 0.12), eye)
			room = minf(room, near.distance_to(other))
		var score: float = room - absf(angle - wanted) * 0.35
		if score > best_score:
			best_score = score
			best = angle
	return best


func finish() -> void:
	showing = Show.NONE
	current = false


## subject is the play for the menu, or the man of the moment. Returns false
## once the shot has run its length.
func advance(dt: float, subject: Vector3) -> bool:
	if showing == Show.NONE:
		return false
	_clock += dt
	if showing == Show.GOAL or showing == Show.FINAL:
		_seen = _seen.lerp(subject, 1.0 - exp(-14.0 * dt))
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


## Low and in front of him, drifting round slowly.
func _goal_view(subject: Vector3, t: float) -> void:
	var drift: float = _angle + DRIFT - t * 0.18
	var reach: float = REACH if showing == Show.GOAL else REACH + 1.1
	# Leave room for the score sheet on the left.
	h_offset = -1.5 if showing == Show.FINAL else 0.0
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
