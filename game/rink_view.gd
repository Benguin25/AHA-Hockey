class_name RinkView
extends Node3D
## Draws the rink from a RinkSpec: ice, boards, glass and nets.

const CORNER_STEPS: int = 24
const BOARD_THICKNESS: float = 0.2


var marks: IceMarks
var snow: BoardSnow
var _ice_paint: ShaderMaterial
## The side of the boards that faces the stands. Only shown when somebody looks from there:
## in play it would hide the puck along the near boards.
var outside: MeshInstance3D


func build(rink: RinkSpec, home: TeamData) -> void:
	marks = IceMarks.new()
	add_child(marks)
	marks.build(rink)
	snow = BoardSnow.new()
	add_child(snow)
	snow.build(rink, CORNER_STEPS)
	_build_ice(rink, home)
	_build_boards(rink, home)
	for end: float in [-1.0, 1.0]:
		var net := NetView.new()
		add_child(net)
		net.build(rink, end)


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
	material.set_shader_parameter("marks", marks.get_texture())
	material.set_shader_parameter("ice_ads", load("res://assets/textures/ice_ads.png"))
	var look: RinkLook = home.rink
	material.set_shader_parameter("pattern", look.pattern)
	material.set_shader_parameter("pattern_size", look.pattern_size)
	material.set_shader_parameter("where", look.paint)
	material.set_shader_parameter("paint_one", look.ice_one)
	material.set_shader_parameter("paint_two", look.ice_two)
	material.set_shader_parameter("strength", look.ice_strength)
	material.set_shader_parameter("ring_colour", look.ring)
	material.set_shader_parameter("ring_pattern", look.ring_pattern)
	material.set_shader_parameter("board_colour", look.boards)
	material.set_shader_parameter("kick_colour", look.kick_plate)
	_ice_paint = material
	Materials.add(self, mesh, material).layers = IceMirror.FLAT_LAYER


## The ice mirrors the men and the boards, for graphics cards that can take it.
func make_mirror(light: ArenaLight) -> void:
	var mirror := IceMirror.new()
	add_child(mirror)
	mirror.build(_ice_paint, light.picture())
	light.mirror = mirror
	mirror.turn_on(light.mirrors)


func _build_boards(rink: RinkSpec, home: TeamData) -> void:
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
	paint.set_shader_parameter("snow", snow.get_texture())
	paint.set_shader_parameter("snow_height", BoardSnow.HEIGHT)
	paint.set_shader_parameter("ads", load("res://assets/textures/board_ads.png"))
	paint.set_shader_parameter("wear", load("res://assets/textures/ice_wear.png"))
	var look: RinkLook = home.rink
	paint.set_shader_parameter("plastic", look.boards)
	paint.set_shader_parameter("kick_plate", look.kick_plate)
	paint.set_shader_parameter("panel", look.panel)
	paint.set_shader_parameter("panel_pattern", look.panel_pattern)
	paint.set_shader_parameter("pattern", look.pattern)
	paint.set_shader_parameter("crest", home.crest)
	# The lamps stand outside the boards, so these would only throw a stray line.
	Materials.add(self, tool.commit(), paint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var back := SurfaceTool.new()
	back.begin(Mesh.PRIMITIVE_TRIANGLES)
	strip(back, loop, BOARD_THICKNESS, rink, 0.0, top + 0.02, 0.0, top)
	back.generate_normals()
	var plain: StandardMaterial3D = Materials.flat(Color(look.boards * 0.55, 1.0), 0.7)
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	outside = Materials.add(self, back.commit(), plain)
	outside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outside.visible = false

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
	var cap: StandardMaterial3D = Materials.flat(look.ledge, 0.35)
	cap.cull_mode = BaseMaterial3D.CULL_DISABLED
	Materials.add(self, ledge.commit(), cap).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
