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
## Neutral zone faceoff dots, measured from the blue line.
@export var neutral_dot_from_blue_line: float
## The seat in the penalty box: along the boards from the middle, and outside them.
@export var box_from_centre: float
@export var box_outside: float
## Which side the team benches are on: -1 is -x, 1 is +x. The penalty boxes are across the ice.
## Only a friend who sees the rink turned round has them on the other side: see seen_from_behind.
@export var bench_side: float = -1.0
## A pond in the woods: snowbanks for boards, no lines, no benches.
@export var outdoors: bool = false


func half_length() -> float:
	return length * 0.5


func half_width() -> float:
	return width * 0.5


## How far the team benches run from the middle. There is no glass there.
func bench_half() -> float:
	return (half_length() - corner_radius) / 3.0


## Right in front of the benches.
func at_bench(p: Vector2) -> bool:
	return not outdoors and p.x * bench_side > 0.0 and absf(p.y) < bench_half() and boards_normal(p).x * bench_side > 0.9


## How high the puck can go here and still come back: the top of the glass, or of the boards at the benches.
func top_at(p: Vector2) -> float:
	return board_height + (0.0 if at_bench(p) else glass_height)


## This far outside the boards in front of the benches, or inside for less than 0.
func bench_x(out: float) -> float:
	return (half_width() + out) * bench_side


## The same across the ice, where the penalty boxes are.
func box_x(out: float) -> float:
	return -bench_x(out)


## The same rink turned half way round.
func seen_from_behind() -> RinkSpec:
	var other: RinkSpec = duplicate() as RinkSpec
	other.bench_side = -bench_side
	return other


## Distance from centre ice to either goal line.
func goal_line_z() -> float:
	return length * 0.5 - goal_line_from_end


func blue_line_z() -> float:
	return length * 0.5 - blue_line_from_end


## The faceoff dot closest to a point.
func nearest_dot(p: Vector2) -> Vector2:
	var best := Vector2.ZERO
	for z: float in [goal_line_z() - end_dot_from_goal_line, blue_line_z() - neutral_dot_from_blue_line]:
		for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var dot: Vector2 = Vector2(dot_from_centre, z) * side
			if dot.distance_to(p) < best.distance_to(p):
				best = dot
	return best


## Where a moving puck will cross a goal line (end is -1 or +1). INF if it is not
## heading there.
func crossing(pos: Vector3, vel: Vector3, end: float, gravity: float) -> Vector3:
	var gap: float = goal_line_z() * end - pos.z
	if vel.z * end < 0.1 or gap * end < 0.0:
		return Vector3.INF
	var time: float = gap / vel.z
	var height: float = pos.y + vel.y * time - 0.5 * gravity * time * time
	return Vector3(pos.x + vel.x * time, maxf(height, 0.0), goal_line_z() * end)


## True when a point on the goal line is between the posts and under the bar.
func in_net_mouth(p: Vector3) -> bool:
	return p.is_finite() and absf(p.x) < net_width * 0.5 and p.y < net_height


## True when a net's side or back wall separates two points on the ice.
func net_between(a: Vector2, b: Vector2) -> bool:
	if maxf(absf(a.y), absf(b.y)) < goal_line_z():
		return false
	var x: float = net_width * 0.5 + post_radius
	for end: float in [-1.0, 1.0]:
		var front: float = goal_line_z() * end
		var back: float = front + net_depth * end
		var corners: Array[Vector2] = [
			Vector2(-x, front), Vector2(-x, back), Vector2(x, back), Vector2(x, front)]
		for i: int in 3:
			if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[i + 1]) != null:
				return true
	return false


## Just outside the corner of a net that something at p has to pass to get to
## a point on another side of it.
func net_corner(p: Vector2, to: Vector2, room: float) -> Vector2:
	var out := Vector2(-1.0 if p.x < 0.0 else 1.0, -1.0 if p.y < 0.0 else 1.0)
	var back: bool = absf(to.y) > goal_line_z() + net_depth * 0.5
	var x: float = net_width * 0.5 + post_radius + room
	var y: float = goal_line_z() + net_depth + room if back else goal_line_z() - room
	return Vector2(x, y) * out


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
