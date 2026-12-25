class_name RinkView
extends Node3D
## Draws the rink from a RinkSpec: ice, boards, glass and nets.

const CORNER_STEPS: int = 16
const BOARD_THICKNESS: float = 0.2


func build(rink: RinkSpec) -> void:
	_build_ice(rink)
	_build_boards(rink)
	for end: float in [-1.0, 1.0]:
		_build_net(rink, end)
	# Dark floor so the rink stands out.
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(rink.width + 60.0, rink.length + 80.0)
	Materials.add(self, floor_mesh, Materials.flat(Color(0.05, 0.06, 0.09), 1.0), Vector3(0, -0.05, 0))


func _build_ice(rink: RinkSpec) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(rink.width, rink.length)
	var material := ShaderMaterial.new()
	material.shader = load("res://game/ice.gdshader") as Shader
	material.set_shader_parameter("half_size", Vector2(rink.half_width(), rink.half_length()))
	material.set_shader_parameter("corner", rink.corner_radius)
	material.set_shader_parameter("goal_z", rink.goal_line_z())
	material.set_shader_parameter("blue_z", rink.blue_line_z())
	material.set_shader_parameter("circle_r", rink.circle_radius)
	material.set_shader_parameter("dot_x", rink.dot_from_centre)
	material.set_shader_parameter("end_dot_z", rink.goal_line_z() - rink.end_dot_from_goal_line)
	material.set_shader_parameter("neutral_dot_z", rink.blue_line_z() - rink.neutral_dot_from_blue_line)
	material.set_shader_parameter("crease_r", rink.crease_radius)
	Materials.add(self, mesh, material)


func _build_boards(rink: RinkSpec) -> void:
	var inner: PackedVector2Array = rink.perimeter(CORNER_STEPS)
	var outer := PackedVector2Array()
	for p: Vector2 in inner:
		outer.append(p + rink.boards_normal(p * 0.9999) * BOARD_THICKNESS)
	var top: float = rink.board_height
	var kick: float = 0.2
	var white: StandardMaterial3D = Materials.flat(Color(0.93, 0.94, 0.96))
	var yellow: StandardMaterial3D = Materials.flat(Color(0.95, 0.77, 0.12))
	var cap: StandardMaterial3D = Materials.flat(Color(0.10, 0.22, 0.50))
	var glass: StandardMaterial3D = Materials.flat(Color(0.75, 0.88, 1.0, 0.07), 0.1)
	# Boards only show from the inside, so the near ones never hide the play
	# when the camera sits behind them.
	white.cull_mode = BaseMaterial3D.CULL_FRONT
	yellow.cull_mode = BaseMaterial3D.CULL_FRONT
	cap.cull_mode = BaseMaterial3D.CULL_DISABLED
	Materials.add(self, _wall(inner, inner, 0.0, kick), yellow)
	Materials.add(self, _wall(inner, inner, kick, top), white)
	Materials.add(self, _wall(inner, outer, top, top), cap)
	var glass_node: MeshInstance3D = Materials.add(self, _wall(inner, inner, top, top + rink.glass_height), glass)
	glass_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A closed strip between two loops at two heights.
func _wall(low: PackedVector2Array, high: PackedVector2Array, y0: float, y1: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in low.size():
		var j: int = (i + 1) % low.size()
		var a := Vector3(low[i].x, y0, low[i].y)
		var b := Vector3(low[j].x, y0, low[j].y)
		var c := Vector3(high[j].x, y1, high[j].y)
		var d := Vector3(high[i].x, y1, high[i].y)
		for v: Vector3 in [a, b, c, a, c, d]:
			tool.add_vertex(v)
	tool.generate_normals()
	return tool.commit()


func _build_net(rink: RinkSpec, end: float) -> void:
	var red: StandardMaterial3D = Materials.flat(Color(0.85, 0.08, 0.10), 0.4)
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
	netting.shader = load("res://game/netting.gdshader") as Shader
	var node: MeshInstance3D = Materials.add(self, tool.commit(), netting)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		tool.add_vertex(v)
