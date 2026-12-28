class_name NetView
extends Node3D
## One goal: posts and bar bent from a single red pipe, a deep rounded base, a
## smaller rounded shelf on top, and netting that hangs between them and sags.
## Built facing +z with the goal line at 0, then turned to its end of the rink.

const PIPE_SIDES: int = 20
## Points along each half of the rounded frames.
const CURVE_STEPS: int = 28
const ROWS_UP: int = 14
## Bend where a post meets the bar.
const CORNER: float = 0.10
## How square the back is. 2 is a plain ellipse, bigger is boxier.
const SQUARENESS: float = 2.7
## How far back the top shelf goes, as a share of the base.
const SHELF: float = 0.50
const BASE_PIPE: float = 0.032
const SAG: float = 0.055

var _half: float
var _top: float
var _depth: float
var _pipe: float


func build(rink: RinkSpec, end: float) -> void:
	_pipe = rink.post_radius
	_half = rink.net_width * 0.5 + _pipe
	_top = rink.net_height + _pipe
	_depth = rink.net_depth
	position.z = rink.goal_line_z() * end
	rotation.y = 0.0 if end > 0.0 else PI
	var red: StandardMaterial3D = Materials.flat(Color(0.62, 0.02, 0.035), 0.24)
	var white: StandardMaterial3D = Materials.flat(Color(0.88, 0.88, 0.90), 0.4)

	var mouth := PackedVector3Array([Vector3(-_half, 0, 0), Vector3(-_half, _top - CORNER, 0)])
	for side: float in [-1.0, 1.0]:
		for i: int in 11:
			var turn: float = i / 10.0 * PI * 0.5
			if side > 0.0:
				turn = PI * 0.5 - turn
			mouth.append(Vector3(side * (_half - CORNER + CORNER * cos(turn)), _top - CORNER + CORNER * sin(turn), 0))
	mouth.append(Vector3(_half, _top - CORNER, 0))
	mouth.append(Vector3(_half, 0, 0))
	_sweep(mouth, _pipe, red)

	var base: PackedVector3Array = _frame(BASE_PIPE, _depth)
	var shelf: PackedVector3Array = _frame(_top - CORNER * 0.35, _depth * SHELF)
	_sweep(base, BASE_PIPE, white)
	_sweep(shelf, _pipe * 0.62, white)
	# The brace down the middle of the back, bowed the way the netting hangs.
	var brace := PackedVector3Array()
	var middle: int = base.size() / 2
	for i: int in ROWS_UP + 1:
		brace.append(_hang(shelf[middle], base[middle], float(i) / ROWS_UP, 0.25))
	_sweep(brace, _pipe * 0.45, white)
	_build_netting(base, shelf)


## Where to draw a puck that is in a net. The game stops it in a square box, and the
## netting is round and leans in towards the top, so a high shot would be drawn outside it.
## puck is how wide (its radius) and half how high it is drawn. was and now are the ticks it is drawn between: a puck behind the net is left alone.
static func hold(at: Vector3, was: Vector3, now: Vector3, rink: RinkSpec, puck: Vector2) -> Vector3:
	if not (_is_in(was, rink) or _is_in(now, rink)):
		return at
	var end: float = signf(now.z)
	var deep: float = absf(at.z) - rink.goal_line_z()
	if deep <= 0.0:
		return at
	var r: float = puck.x + SAG
	var high: float = minf(at.y, rink.net_height - SAG * 0.5 - puck.y)
	var wide: float = rink.net_width * 0.5 - r
	var back: float = rink.net_depth * lerpf(1.0, SHELF, clampf(high / rink.net_height, 0.0, 1.0)) - r
	var out: float = pow(pow(absf(at.x) / wide, SQUARENESS) + pow(deep / back, SQUARENESS), 1.0 / SQUARENESS)
	if out > 1.0:
		deep /= out
		at.x /= out
	return Vector3(at.x, high, (rink.goal_line_z() + deep) * end)


static func _is_in(p: Vector3, rink: RinkSpec) -> bool:
	var deep: float = absf(p.z) - rink.goal_line_z()
	return deep > 0.0 and deep < rink.net_depth and absf(p.x) < rink.net_width * 0.5 + rink.post_radius and p.y < rink.net_height


## A smooth D from one post round the back to the other.
func _frame(y: float, depth: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	var count: int = CURVE_STEPS * 2
	for i: int in count + 1:
		var turn: float = PI * (1.0 - float(i) / count)
		var c: float = cos(turn)
		var s: float = maxf(sin(turn), 0.0)
		points.append(Vector3(_half * signf(c) * pow(absf(c), 2.0 / SQUARENESS), y, depth * pow(s, 2.0 / SQUARENESS)))
	return _even(points, count)


## The same line with its points spread evenly, so nothing bunches at the bends.
static func _even(points: PackedVector3Array, count: int) -> PackedVector3Array:
	var curve := Curve3D.new()
	curve.bake_interval = 0.01
	for p: Vector3 in points:
		curve.add_point(p)
	var length: float = curve.get_baked_length()
	var out := PackedVector3Array()
	for i: int in count + 1:
		out.append(curve.sample_baked(length * i / count))
	return out


## A point part way down the netting, pulled in towards the middle by its weight.
func _hang(top: Vector3, bottom: Vector3, t: float, share: float = 1.0) -> Vector3:
	var p: Vector3 = top.lerp(bottom, t)
	var inward := Vector3(-p.x, 0, _depth * 0.3 - p.z)
	if inward.length() > 0.001:
		p += inward.normalized() * SAG * share * sin(t * PI) * smoothstep(0.0, 0.25, bottom.z)
	return p


func _build_netting(base: PackedVector3Array, shelf: PackedVector3Array) -> void:
	var rows: Array[PackedVector3Array] = []
	# The roof, from the bar back to the shelf, then down the sides and back.
	var roof_rows: int = 6
	for r: int in roof_rows:
		var line := PackedVector3Array()
		for i: int in shelf.size():
			var front := Vector3(clampf(shelf[i].x, -_half + CORNER * 0.5, _half - CORNER * 0.5), _top, 0)
			var t: float = float(r) / roof_rows
			line.append(front.lerp(shelf[i], t) - Vector3(0, SAG * 0.5 * sin(t * PI) * smoothstep(0.0, 0.2, shelf[i].z), 0))
		rows.append(line)
	for r: int in ROWS_UP + 1:
		var line := PackedVector3Array()
		for i: int in shelf.size():
			line.append(_hang(shelf[i], base[i], float(r) / ROWS_UP))
		rows.append(line)

	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := PackedFloat32Array([0.0])
	for i: int in range(1, base.size()):
		along.append(along[i - 1] + base[i].distance_to(base[i - 1]))
	var middle: int = base.size() / 2
	var down: float = 0.0
	for r: int in rows.size():
		if r > 0:
			down += rows[r][middle].distance_to(rows[r - 1][middle])
		for i: int in base.size():
			# The roof keeps its cords straight. Below it they follow the frame.
			var across: float = rows[r][i].x + along[middle] if r < roof_rows else along[i]
			tool.set_uv(Vector2(across, down if r >= roof_rows else rows[r][i].z))
			tool.set_smooth_group(0)
			tool.add_vertex(rows[r][i])
	var wide: int = base.size()
	for r: int in rows.size() - 1:
		if r == roof_rows - 1:
			continue
		_join(tool, r * wide, (r + 1) * wide, wide)
	# The roof's last strip gets its own copy of the shelf, with roof cords.
	var first: int = rows.size() * wide
	for r: int in [roof_rows - 1, roof_rows]:
		for i: int in wide:
			tool.set_uv(Vector2(rows[r][i].x + along[middle], rows[r][i].z))
			tool.add_vertex(rows[r][i])
	_join(tool, first, first + wide, wide)
	tool.generate_normals()
	var cords := ShaderMaterial.new()
	cords.shader = load("res://game/shaders/netting.gdshader") as Shader
	var node: MeshInstance3D = Materials.add(self, tool.commit(), cords)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _join(tool: SurfaceTool, a: int, b: int, wide: int) -> void:
	for i: int in wide - 1:
		for k: int in [a + i, a + i + 1, b + i + 1, a + i, b + i + 1, b + i]:
			tool.add_index(k)


## One smooth pipe along a line of points.
func _sweep(points: PackedVector3Array, radius: float, paint: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector3.ZERO
	for i: int in points.size():
		var way: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.UP)
		# Carry the last ring along, so the pipe never twists.
		side = (side - way * side.dot(way)).normalized()
		var up: Vector3 = way.cross(side)
		for k: int in PIPE_SIDES + 1:
			var turn: float = TAU * k / PIPE_SIDES
			var out: Vector3 = side * cos(turn) + up * sin(turn)
			tool.set_normal(out)
			tool.add_vertex(points[i] + out * radius)
	var ring: int = PIPE_SIDES + 1
	for i: int in points.size() - 1:
		for k: int in PIPE_SIDES:
			var a: int = i * ring + k
			for v: int in [a, a + ring, a + 1, a + 1, a + ring, a + ring + 1]:
				tool.add_index(v)
	Materials.add(self, tool.commit(), paint)
