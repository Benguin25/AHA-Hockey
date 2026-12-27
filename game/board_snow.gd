class_name BoardSnow
extends SubViewport
## Remembers the snow the skates have thrown at the boards and the glass, as one
## long picture of the whole wall, unrolled. Like the marks in the ice, nothing
## is redrawn: each frame only adds to it, and fresh ice wipes it.
## Red is how thick it is.

const DOTS_PER_METRE: float = 40.0
## How high up the wall it is kept, boards and glass together.
const HEIGHT: float = 2.4
## Snow reaches the wall from this far away.
const REACH: float = 2.6
## Specks a tick for the hardest stop right at the wall.
const SPECKS: float = 11.0


class Pen:
	extends Node2D
	## Metres round, metres up, size in metres, how thick.
	var specks: Array[Vector4] = []
	var long: float = 0.0
	var wipe: bool = true

	func _draw() -> void:
		if wipe:
			wipe = false
			draw_rect(Rect2(0, 0, long * DOTS_PER_METRE, HEIGHT * DOTS_PER_METRE), Color(0, 0, 0, 1))
		for s: Vector4 in specks:
			# Snow runs a little as it lands, so a speck is taller than wide.
			var at := Vector2(s.x, s.y) * DOTS_PER_METRE
			draw_set_transform(at, 0.0, Vector2(1.0, 1.35))
			draw_circle(Vector2.ZERO, s.z * DOTS_PER_METRE, Color(1, 0, 0, s.w), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		specks.clear()


var _pen := Pen.new()
var _rink: RinkSpec
var _loop: PackedVector2Array
var _chance := RandomNumberGenerator.new()


func build(rink: RinkSpec, corner_steps: int) -> void:
	_rink = rink
	_loop = rink.perimeter(corner_steps)
	for i: int in _loop.size():
		_pen.long += _loop[i].distance_to(_loop[(i + 1) % _loop.size()])
	size = Vector2i(Vector2(_pen.long, HEIGHT) * DOTS_PER_METRE)
	disable_3d = true
	transparent_bg = false
	render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_pen)


## Snow flies from a spot on the ice. Strength is 0 to 1, as for the spray.
func throw(from: Vector2, way: Vector2, strength: float) -> void:
	if -_rink.boards_distance(from) > REACH or way.is_zero_approx():
		return
	var hits: float = SPECKS * strength
	for i: int in int(hits) + int(_chance.randf() < fmod(hits, 1.0)):
		# Each speck goes its own way, and falls on its way there.
		var turn: Vector2 = way.normalized().rotated(_chance.randfn(0.0, 0.30))
		var far: float = _to_wall(from, turn)
		if far > REACH:
			continue
		var near: float = 1.0 - far / REACH
		var up: float = absf(_chance.randfn(0.0, 0.24 + 0.50 * near * strength)) + 0.03
		_speck(from + turn * far, up, near)


## Something hit the wall itself, and shook up the snow at its foot.
func burst(at: Vector2, strength: float) -> void:
	if -_rink.boards_distance(at) > 1.0:
		return
	for i: int in int(26.0 * strength):
		_speck(at + Vector2(_chance.randfn(0.0, 0.45), _chance.randfn(0.0, 0.45)), absf(_chance.randfn(0.0, 0.55)) + 0.03, 0.8)


## Fresh ice.
func clean() -> void:
	_pen.specks.clear()
	_pen.wipe = true


func _speck(at: Vector2, up: float, near: float) -> void:
	if up > HEIGHT:
		return
	_pen.specks.append(Vector4(along(at), up, _chance.randf_range(0.012, 0.042) * lerpf(0.7, 1.2, near), _chance.randf_range(0.18, 0.55)))


## Metres to the wall in a direction. The wall is never far here, so small steps do.
func _to_wall(from: Vector2, way: Vector2) -> float:
	var far: float = 0.0
	while far <= REACH:
		var left: float = -_rink.boards_distance(from + way * far)
		if left < 0.02:
			return far
		far += maxf(left, 0.02)
	return far


## Metres round the wall to a spot, counted the way RinkView.strip does.
func along(at: Vector2) -> float:
	var so_far: float = 0.0
	var best: float = INF
	var found: float = 0.0
	for i: int in _loop.size():
		var a: Vector2 = _loop[i]
		var b: Vector2 = _loop[(i + 1) % _loop.size()]
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, a, b)
		if near.distance_to(at) < best:
			best = near.distance_to(at)
			found = so_far + a.distance_to(near)
		so_far += a.distance_to(b)
	return found


func _process(_delta: float) -> void:
	if _pen.specks.is_empty() and not _pen.wipe:
		return
	_pen.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE
