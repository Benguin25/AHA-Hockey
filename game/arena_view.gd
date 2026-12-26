class_name ArenaView
extends Node3D
## The building round the rink: glass, stands, crowd, stairs, ribbon boards.
## Everything is laid out from the rink's own outline, so it fits any rink.

## Things in the stands are lit by their own dim lights, not the ice lights.
const STANDS_LAYER: int = 2
const ROWS: int = 21
const UPPER_ROWS: int = 12
## Metres from the boards to the front row, and the size of each step.
const FIRST_ROW: float = 0.75
const ROW_DEPTH: float = 0.80
const ROW_RISE: float = 0.40
const FIRST_HEIGHT: float = 0.10
const SEAT_WIDTH: float = 0.52
const AISLE: float = 1.15
const FILLED: float = 0.93
const CORNER_PARTS: int = 2
const SIDE_PARTS: int = 6
const STEPS_ALONG: int = 6
const CONCRETE := Color(0.23, 0.235, 0.25)
const STAIR := Color(0.33, 0.33, 0.34)
const NOSING := Color(0.55, 0.42, 0.05)
const SEAT_COLOUR := Color(0.025, 0.05, 0.13)
const DARK := Color(0.035, 0.038, 0.048)


## One block of seats between two aisles: a straight run or part of a corner.
class Block:
	extends RefCounted
	var corner: bool = false
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var normal := Vector2.ZERO
	var centre := Vector2.ZERO
	var radius: float = 0.0
	var from: float = 0.0
	var to: float = 0.0

	## The spot a share t of the way along, d metres outside the boards.
	func at(t: float, d: float) -> Vector2:
		if corner:
			return centre + Vector2.from_angle(lerpf(from, to, t)) * (radius + d)
		return a.lerp(b, t) + normal * d

	func out(t: float) -> Vector2:
		return Vector2.from_angle(lerpf(from, to, t)) if corner else normal

	func length(d: float) -> float:
		return absf(to - from) * (radius + d) if corner else a.distance_to(b)


var _rink: RinkSpec
var _home: TeamData
var _away: TeamData
var _blocks: Array[Block] = []
var _wear: Texture2D
var _rng := RandomNumberGenerator.new()
var _fan_paint: ShaderMaterial


## ends: which ends to build, -1 the one we attack, +1 our own.
func build(rink: RinkSpec, home: TeamData, away: TeamData, ends: Array[float]) -> void:
	_rink = rink
	_home = home
	_away = away
	_rng.seed = 11
	_wear = load("res://assets/textures/ice_wear.png") as Texture2D
	for end: float in ends:
		_plan_end(end)
	_build_glass()
	_build_steps()
	_build_stairs()
	_build_upper()
	_build_crowd()


func _plan_end(end: float) -> void:
	var r: float = _rink.corner_radius
	var cx: float = _rink.half_width() - r
	var cz: float = _rink.half_length() - r
	var back := Block.new()
	back.a = Vector2(-cx, _rink.half_length() * end)
	back.b = Vector2(cx, _rink.half_length() * end)
	back.normal = Vector2(0, end)
	_blocks.append(back)
	for side: float in [-1.0, 1.0]:
		var start: float = 0.0 if side > 0.0 else PI
		var finish: float = PI * 0.5 * end if side > 0.0 else PI * (1.0 - 0.5 * end)
		for i: int in CORNER_PARTS:
			var piece := Block.new()
			piece.corner = true
			piece.centre = Vector2(cx * side, cz * end)
			piece.radius = r
			piece.from = lerpf(start, finish, float(i) / CORNER_PARTS)
			piece.to = lerpf(start, finish, float(i + 1) / CORNER_PARTS)
			_blocks.append(piece)
		for i: int in SIDE_PARTS / 2:
			var run := Block.new()
			run.a = Vector2(_rink.half_width() * side, cz * end * float(i) / (SIDE_PARTS / 2))
			run.b = Vector2(_rink.half_width() * side, cz * end * float(i + 1) / (SIDE_PARTS / 2))
			run.normal = Vector2(side, 0)
			_blocks.append(run)


static func row_offset(row: int) -> float:
	return FIRST_ROW + ROW_DEPTH * row


static func row_height(row: int) -> float:
	return FIRST_HEIGHT + ROW_RISE * row


# ---- glass ----

func _build_glass() -> void:
	var loop: PackedVector2Array = _rink.perimeter(24)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	RinkView.strip(tool, loop, 0.09, _rink, _rink.board_height, _rink.board_height + _rink.glass_height, 0.0, _rink.glass_height)
	tool.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/shaders/glass.gdshader") as Shader
	paint.set_shader_parameter("height", _rink.glass_height)
	paint.set_shader_parameter("wear", _wear)
	var node: MeshInstance3D = Materials.add(self, tool.commit(), paint)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.sorting_offset = 2.0


# ---- concrete ----

func _build_steps() -> void:
	var tool: SurfaceTool = _start()
	for block: Block in _blocks:
		# Floor between the boards and the front row.
		_level(tool, block, 0.12, row_offset(0) - 0.35, 0.02, CONCRETE)
		for row: int in ROWS:
			var near: float = row_offset(row) - 0.35
			_riser(tool, block, near, row_height(row - 1) if row > 0 else 0.0, row_height(row), CONCRETE * 0.8)
			_level(tool, block, near, near + ROW_DEPTH, row_height(row), CONCRETE)
	_finish(tool)


func _build_stairs() -> void:
	var tool: SurfaceTool = _start()
	var rail := Materials.flat(Color(0.62, 0.64, 0.67), 0.3)
	rail.metallic = 0.6
	for block: Block in _blocks:
		var half: float = AISLE * 0.5
		for row: int in ROWS:
			for part: int in 2:
				# Each row is two half steps in the aisle.
				var d: float = row_offset(row) - 0.35 + ROW_DEPTH * 0.5 * part
				var h: float = row_height(row) + ROW_RISE * 0.5 * part
				var edge: float = half / block.length(d)
				_patch(tool, block, 0.0, edge, d, d + ROW_DEPTH * 0.5, h + 0.012, STAIR)
				_patch(tool, block, 0.0, edge, d - 0.005, d + 0.07, h + 0.016, NOSING)
				_face(tool, block, 0.0, edge, d, h - ROW_RISE * 0.5, h + 0.012, STAIR * 0.7)
				edge = 1.0 - edge
				_patch(tool, block, edge, 1.0, d, d + ROW_DEPTH * 0.5, h + 0.012, STAIR)
				_patch(tool, block, edge, 1.0, d - 0.005, d + 0.07, h + 0.016, NOSING)
				_face(tool, block, edge, 1.0, d, h - ROW_RISE * 0.5, h + 0.012, STAIR * 0.7)
		# A handrail up the middle of the aisle, in short lengths.
		var pieces: int = ROWS / 3
		for i: int in pieces:
			var low: Vector3 = _point(block, 0.0, row_offset(i * 3), row_height(i * 3) + 0.95)
			var high: Vector3 = _point(block, 0.0, row_offset(i * 3 + 2), row_height(i * 3 + 2) + 0.95)
			_tube(rail, low, high)
			_tube(rail, low - Vector3(0, 0.95, 0), low)
			_tube(rail, high - Vector3(0, 0.95, 0), high)
	_finish(tool)


func _tube(paint: Material, a: Vector3, b: Vector3) -> void:
	var node: MeshInstance3D = Materials.add(self, Materials.cylinder(0.022, 1.0, 8), paint)
	Materials.span(node, a, b)
	_in_stands(node)


## Wall with a ribbon board, a row of suites, another ribbon, the upper deck, the back wall.
func _build_upper() -> void:
	var back: float = row_offset(ROWS) - 0.35
	var base: float = row_height(ROWS - 1)
	var walls: SurfaceTool = _start()
	var ribbons: SurfaceTool = _start()
	var suites: SurfaceTool = _start()
	var lip: float = back - 2.2
	for block: Block in _blocks:
		_riser(walls, block, back, base, base + 3.2, DARK)
		_strip(suites, block, back - 0.05, base + 1.0, base + 3.1)
		# The balcony front hangs forward over the back rows.
		_level(walls, block, lip, back, base + 3.2, DARK)
		_riser(walls, block, lip, base + 3.2, base + 4.6, DARK)
		_strip(ribbons, block, lip - 0.04, base + 3.35, base + 4.35)
		for row: int in UPPER_ROWS:
			var near: float = lip + 0.3 + ROW_DEPTH * row
			var low: float = base + 4.3 + 0.52 * row
			_riser(walls, block, near, low - 0.52, low, CONCRETE * 0.6)
			_level(walls, block, near, near + ROW_DEPTH, low, CONCRETE * 0.7)
		var far: float = lip + 0.3 + ROW_DEPTH * UPPER_ROWS
		_riser(walls, block, far, base + 4.0, base + 18.0, DARK * 0.7)
	_finish(walls)
	var led := ShaderMaterial.new()
	led.shader = load("res://game/shaders/ribbon.gdshader") as Shader
	led.set_shader_parameter("message", load("res://assets/textures/ribbon.png"))
	_finish(ribbons, led)
	var rooms := ShaderMaterial.new()
	rooms.shader = load("res://game/shaders/suites.gdshader") as Shader
	_finish(suites, rooms)


# ---- people and seats ----

func _build_crowd() -> void:
	var people: Node3D = (load("res://assets/models/fans.glb") as PackedScene).instantiate() as Node3D
	var kinds: Array[Mesh] = []
	# How common each one is.
	var shares := PackedFloat32Array([0.30, 0.18, 0.13, 0.27, 0.05, 0.05, 0.01, 0.01])
	for name: String in ["SitMan", "SitManLean", "SitBig", "SitWoman", "ClapWoman", "ClapMan", "StandCheer", "StandCheerWoman"]:
		kinds.append((people.get_node(name) as MeshInstance3D).mesh)
	people.free()
	_fan_paint = ShaderMaterial.new()
	_fan_paint.shader = load("res://game/shaders/fan.gdshader") as Shader
	_fan_paint.set_shader_parameter("team_colour", _home.brand_colour)
	_fan_paint.set_shader_parameter("team_trim", _home.trim_colour)
	_fan_paint.set_shader_parameter("away_colour", _away.brand_colour)
	var chair: Mesh = _seat_mesh()
	var cloth := Materials.painted(0.6)
	for block: Block in _blocks:
		_fill(block, kinds, shares, chair, cloth, 0, ROWS)
		_fill(block, kinds, shares, chair, cloth, ROWS, UPPER_ROWS)


## Seats and people for some rows of a block. The upper deck counts on from the lower.
func _fill(block: Block, kinds: Array[Mesh], shares: PackedFloat32Array, chair: Mesh, cloth: Material,
		first: int, count: int) -> void:
	# Small groups, so far ones use simpler models and hidden ones are skipped.
	const GROUP: int = 7
	for start: int in range(first, first + count, GROUP):
		var chairs: Array[Transform3D] = []
		var fans: Array[Array] = []
		for i: int in kinds.size():
			fans.append([])
		for row: int in range(start, mini(start + GROUP, first + count)):
			var d: float = row_offset(row)
			var h: float = row_height(row)
			if first > 0:
				d = row_offset(ROWS) - 0.35 - 2.2 + 0.65 + ROW_DEPTH * (row - ROWS)
				h = row_height(ROWS - 1) + 4.3 + 0.52 * (row - ROWS)
			var room: float = block.length(d) - AISLE
			var seats: int = floori(room / SEAT_WIDTH)
			for seat: int in seats:
				var t: float = (AISLE * 0.5 + (seat + 0.5) * room / seats) / block.length(d)
				var spot: Vector2 = block.at(t, d)
				var out: Vector2 = block.out(t)
				var turned := Basis(Vector3(out.y, 0, -out.x), Vector3.UP, Vector3(out.x, 0, out.y))
				var at := Vector3(spot.x, h, spot.y)
				chairs.append(Transform3D(turned, at))
				if _rng.randf() > FILLED:
					continue
				var size: float = _rng.randf_range(0.94, 1.05)
				var wobble := Vector3(_rng.randf_range(-0.03, 0.03), 0, _rng.randf_range(-0.03, 0.05))
				# Everyone looks roughly at the middle of the near end.
				var look := Vector2(0, signf(spot.y) * 16.0) - spot
				var glance: float = clampf(angle_difference((-out).angle(), look.angle()), -0.5, 0.5)
				var pose: Basis = turned.rotated(Vector3.UP, -glance * 0.6 + _rng.randf_range(-0.14, 0.14)).scaled(Vector3.ONE * size)
				fans[_rng.rand_weighted(shares)].append(Transform3D(pose, at + turned * wobble))
		_place(chair, chairs, cloth, false)
		for i: int in kinds.size():
			_place(kinds[i], fans[i], _fan_paint, true)


func _place(mesh: Mesh, spots: Array, paint: Material, dressed: bool) -> void:
	if spots.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = dressed
	many.mesh = mesh
	many.instance_count = spots.size()
	for i: int in spots.size():
		many.set_instance_transform(i, spots[i] as Transform3D)
		if dressed:
			many.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = paint
	add_child(node)
	_in_stands(node)


static func _seat_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(tool, Vector3(0, 0.42, -0.06), Vector3(0.46, 0.05, 0.40), SEAT_COLOUR)
	_box(tool, Vector3(0, 0.66, 0.17), Vector3(0.46, 0.46, 0.05), SEAT_COLOUR)
	_box(tool, Vector3(0, 0.20, 0.10), Vector3(0.05, 0.40, 0.05), Color(0.10, 0.10, 0.11))
	tool.generate_normals()
	return tool.commit()


static func _box(tool: SurfaceTool, centre: Vector3, size: Vector3, colour: Color) -> void:
	tool.set_color(colour)
	for axis: int in 3:
		for way: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = way
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v: Vector3 = n.cross(u)
			var half: Vector3 = size * 0.5
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				tool.add_vertex(centre + (n + u * c.x + v * c.y) * half)


# ---- mesh helpers ----

func _start() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


func _finish(tool: SurfaceTool, paint: Material = null) -> void:
	tool.generate_normals()
	if paint == null:
		var concrete := ShaderMaterial.new()
		concrete.shader = load("res://game/shaders/stands.gdshader") as Shader
		concrete.set_shader_parameter("wear", _wear)
		paint = concrete
	_in_stands(Materials.add(self, tool.commit(), paint))


func _in_stands(node: GeometryInstance3D) -> void:
	node.layers = STANDS_LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _point(block: Block, t: float, d: float, h: float) -> Vector3:
	var p: Vector2 = block.at(t, d)
	return Vector3(p.x, h, p.y)


## Flat piece between two distances from the boards.
func _level(tool: SurfaceTool, block: Block, near: float, far: float, h: float, colour: Color) -> void:
	for i: int in STEPS_ALONG:
		_patch(tool, block, float(i) / STEPS_ALONG, float(i + 1) / STEPS_ALONG, near, far, h, colour)


func _riser(tool: SurfaceTool, block: Block, d: float, low: float, high: float, colour: Color) -> void:
	for i: int in STEPS_ALONG:
		_face(tool, block, float(i) / STEPS_ALONG, float(i + 1) / STEPS_ALONG, d, low, high, colour)


func _patch(tool: SurfaceTool, block: Block, t0: float, t1: float, near: float, far: float, h: float, colour: Color) -> void:
	_quad(tool, _point(block, t0, near, h), _point(block, t1, near, h), _point(block, t1, far, h), _point(block, t0, far, h), colour, Vector3.UP)


func _face(tool: SurfaceTool, block: Block, t0: float, t1: float, d: float, low: float, high: float, colour: Color) -> void:
	var out: Vector2 = block.out((t0 + t1) * 0.5)
	_quad(tool, _point(block, t0, d, low), _point(block, t1, d, low), _point(block, t1, d, high), _point(block, t0, d, high), colour, Vector3(-out.x, 0, -out.y))


## Two triangles whose front faces the given way.
static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color, face: Vector3) -> void:
	tool.set_color(Color(colour, 1.0))
	var flip: bool = (b - a).cross(c - a).dot(face) > 0.0
	for v: Vector3 in ([a, c, b, a, d, c] if flip else [a, b, c, a, c, d]):
		tool.add_vertex(v)


## A wall with UVs that run in metres along it and 0 to 1 up it.
func _strip(tool: SurfaceTool, block: Block, d: float, low: float, high: float) -> void:
	var length: float = block.length(d)
	# Read left to right when seen from the ice.
	var middle: Vector2 = block.out(0.5)
	var step: Vector2 = block.at(1.0, d) - block.at(0.0, d)
	var way: float = 1.0 if step.dot(Vector2(-middle.y, middle.x)) > 0.0 else -1.0
	for i: int in STEPS_ALONG:
		var t0: float = float(i) / STEPS_ALONG
		var t1: float = float(i + 1) / STEPS_ALONG
		var corners: Array[Vector3] = [_point(block, t0, d, low), _point(block, t1, d, low), _point(block, t1, d, high), _point(block, t0, d, high)]
		var uvs: Array[Vector2] = [Vector2(t0 * length * way, 0), Vector2(t1 * length * way, 0), Vector2(t1 * length * way, 1), Vector2(t0 * length * way, 1)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			tool.set_uv(uvs[k])
			tool.add_vertex(corners[k])
