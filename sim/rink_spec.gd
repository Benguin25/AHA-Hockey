class_name RinkSpec
extends Resource
## Rink and net dimensions in metres. Values live in tuning/rink.tres.
## The rink is centred on the origin: x runs across, y is up, z runs end to end.
## Team 0 attacks towards -z (up the screen).

@export var length: float
@export var width: float
@export var corner_radius: float
@export var goal_line_from_end: float
@export var blue_line_from_end: float
@export var board_height: float
@export var glass_height: float
@export var net_width: float
@export var net_height: float
@export var net_depth: float
@export var post_radius: float
@export var circle_radius: float
@export var end_dot_from_goal_line: float
@export var dot_from_centre: float
@export var crease_radius: float


func half_length() -> float:
	return length * 0.5


func half_width() -> float:
	return width * 0.5


## Distance from centre ice to either goal line.
func goal_line_z() -> float:
	return length * 0.5 - goal_line_from_end


func blue_line_z() -> float:
	return length * 0.5 - blue_line_from_end


## Signed distance from a point (x, z) to the boards. Negative means inside.
func boards_distance(p: Vector2) -> float:
	var q: Vector2 = _corner_offset(p)
	if q.x > 0.0 and q.y > 0.0:
		return q.length() - corner_radius
	return maxf(q.x, q.y) - corner_radius


## Unit vector pointing out of the rink at the boards nearest to p.
func boards_normal(p: Vector2) -> Vector2:
	var q: Vector2 = _corner_offset(p)
	var side := Vector2(-1.0 if p.x < 0.0 else 1.0, -1.0 if p.y < 0.0 else 1.0)
	if q.x > 0.0 and q.y > 0.0:
		return q.normalized() * side
	if q.x > q.y:
		return Vector2(side.x, 0.0)
	return Vector2(0.0, side.y)


## Perimeter as a closed loop of (x, z) points, for drawing the boards.
func perimeter(corner_steps: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var cx: float = half_width() - corner_radius
	var cz: float = half_length() - corner_radius
	var centres: Array[Vector2] = [
		Vector2(cx, cz), Vector2(-cx, cz), Vector2(-cx, -cz), Vector2(cx, -cz)]
	for corner: int in 4:
		for step: int in corner_steps + 1:
			var angle: float = (float(corner) + float(step) / float(corner_steps)) * PI * 0.5
			points.append(centres[corner] + Vector2(cos(angle), sin(angle)) * corner_radius)
	return points


func _corner_offset(p: Vector2) -> Vector2:
	return Vector2(
		absf(p.x) - (half_width() - corner_radius),
		absf(p.y) - (half_length() - corner_radius))
