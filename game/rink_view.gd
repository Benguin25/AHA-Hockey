class_name RinkView
extends Node3D
## Draws the rink from a RinkSpec: ice, boards, glass and nets.

const CORNER_STEPS: int = 24
const BOARD_THICKNESS: float = 0.2


func build(rink: RinkSpec, home: TeamData) -> void:
	_build_ice(rink, home)
	_build_boards(rink)
	for end: float in [-1.0, 1.0]:
		_build_net(rink, end)


func _build_ice(rink: RinkSpec, home: TeamData) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(rink.width, rink.length)
	var material := ShaderMaterial.new()
	material.shader = load("res://game/shaders/ice.gdshader") as Shader
	material.set_shader_parameter("half_size", Vector2(rink.half_width(), rink.half_length()))
	material.set_shader_parameter("corner", rink.corner_radius)
	material.set_shader_parameter("goal_z", rink.goal_line_z())
	material.set_shader_parameter("blue_z", rink.blue_line_z())
	material.set_shader_parameter("circle_r", rink.circle_radius)
	material.set_shader_parameter("dot_x", rink.dot_from_centre)
	material.set_shader_parameter("end_dot_z", rink.goal_line_z() - rink.end_dot_from_goal_line)
	material.set_shader_parameter("neutral_dot_z", rink.blue_line_z() - rink.neutral_dot_from_blue_line)
	material.set_shader_parameter("crease_r", rink.crease_radius)
	material.set_shader_parameter("board_height", rink.board_height)
	material.set_shader_parameter("wear", load("res://assets/textures/ice_wear.png"))
	material.set_shader_parameter("centre_crest", home.crest)
	Materials.add(self, mesh, material)


func _build_boards(rink: RinkSpec) -> void:
	var loop: PackedVector2Array = rink.perimeter(CORNER_STEPS)
	var top: float = rink.board_height
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around: float = strip(tool, loop, 0.0, rink, 0.0, top, 0.0, top)
	tool.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/shaders/boards.gdshader") as Shader
	paint.set_shader_parameter("top", top)
	paint.set_shader_parameter("goal_z", rink.goal_line_z())
	paint.set_shader_parameter("blue_z", rink.blue_line_z())
	paint.set_shader_parameter("around", around)
	paint.set_shader_parameter("ads", load("res://assets/textures/board_ads.png"))
	paint.set_shader_parameter("wear", load("res://assets/textures/ice_wear.png"))
	Materials.add(self, tool.commit(), paint)

	# The ledge on top, rounded over on the ice side.
	var ledge := SurfaceTool.new()
	ledge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shape: Array[Vector2] = [Vector2(-0.012, top - 0.045), Vector2(-0.012, top + 0.008), Vector2(0.0, top + 0.02), Vector2(BOARD_THICKNESS, top + 0.02)]
	for i: int in shape.size() - 1:
		for j: int in loop.size():
			var k: int = (j + 1) % loop.size()
			var a: Vector3 = _off(loop[j], rink, shape[i])
			var b: Vector3 = _off(loop[k], rink, shape[i])
			var c: Vector3 = _off(loop[k], rink, shape[i + 1])
			var d: Vector3 = _off(loop[j], rink, shape[i + 1])
			for v: Vector3 in [a, b, c, a, c, d]:
				ledge.add_vertex(v)
	ledge.generate_normals()
	var cap: StandardMaterial3D = Materials.flat(Color(0.02, 0.07, 0.24), 0.35)
	cap.cull_mode = BaseMaterial3D.CULL_DISABLED
	Materials.add(self, ledge.commit(), cap)


static func _off(p: Vector2, rink: RinkSpec, shape: Vector2) -> Vector3:
	var out: Vector2 = p + rink.boards_normal(p * 0.9999) * shape.x
	return Vector3(out.x, shape.y, out.y)


## A closed wall round the rink, `out` metres outside the boards, with UVs in
## metres that read left to right from the ice. Returns the distance round it.
static func strip(tool: SurfaceTool, loop: PackedVector2Array, out: float, rink: RinkSpec,
		y0: float, y1: float, v0: float, v1: float) -> float:
	var along: float = 0.0
	for i: int in loop.size():
		var p: Vector3 = _off(loop[i], rink, Vector2(out, y0))
		var q: Vector3 = _off(loop[(i + 1) % loop.size()], rink, Vector2(out, y0))
		var step: float = p.distance_to(q)
		if step < 0.0001:
			continue
		var lift := Vector3(0, y1 - y0, 0)
		var points: Array[Vector3] = [p, q, q + lift, p + lift]
		var uvs: Array[Vector2] = [Vector2(along, v0), Vector2(along + step, v0), Vector2(along + step, v1), Vector2(along, v1)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			tool.set_uv(uvs[k])
			tool.add_vertex(points[k])
		along += step
	return along


func _build_net(rink: RinkSpec, end: float) -> void:
	var red: StandardMaterial3D = Materials.flat(Color(0.62, 0.02, 0.035), 0.3)
	var x: float = rink.net_width * 0.5 + rink.post_radius
	var y: float = rink.net_height + rink.post_radius
	var front: float = rink.goal_line_z() * end
	var back: float = front + rink.net_depth * end
	var bars: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-x, 0, front), Vector3(-x, y, front)]),
		PackedVector3Array([Vector3(x, 0, front), Vector3(x, y, front)]),
		PackedVector3Array([Vector3(-x, y, front), Vector3(x, y, front)]),
	]
	for bar: PackedVector3Array in bars:
		Materials.span(Materials.add(self, Materials.cylinder(rink.post_radius, 1.0), red), bar[0], bar[1])
	var thin: StandardMaterial3D = Materials.flat(Color(0.90, 0.90, 0.92), 0.4)
	var frame: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-x, 0, back), Vector3(-x, y, back)]),
		PackedVector3Array([Vector3(x, 0, back), Vector3(x, y, back)]),
		PackedVector3Array([Vector3(-x, y, back), Vector3(x, y, back)]),
		PackedVector3Array([Vector3(-x, y, front), Vector3(-x, y, back)]),
		PackedVector3Array([Vector3(x, y, front), Vector3(x, y, back)]),
		PackedVector3Array([Vector3(-x, 0.02, back), Vector3(x, 0.02, back)]),
	]
	for bar: PackedVector3Array in frame:
		Materials.span(Materials.add(self, Materials.cylinder(rink.post_radius * 0.5, 1.0), thin), bar[0], bar[1])

	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(tool, Vector3(-x, 0, back), Vector3(x, 0, back), Vector3(x, y, back), Vector3(-x, y, back))
	_quad(tool, Vector3(-x, 0, front), Vector3(-x, 0, back), Vector3(-x, y, back), Vector3(-x, y, front))
	_quad(tool, Vector3(x, 0, front), Vector3(x, 0, back), Vector3(x, y, back), Vector3(x, y, front))
	_quad(tool, Vector3(-x, y, front), Vector3(x, y, front), Vector3(x, y, back), Vector3(-x, y, back))
	var netting := ShaderMaterial.new()
	netting.shader = load("res://game/shaders/netting.gdshader") as Shader
	var node: MeshInstance3D = Materials.add(self, tool.commit(), netting)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		tool.add_vertex(v)
