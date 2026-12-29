class_name PondRink
extends RinkView
## The ice and the nets of a pond, with banks of shovelled snow for boards.

## The bank from the ice outwards: metres out, and how high. The height scales with the boards.
const BANK: Array[Vector2] = [Vector2(-0.10, 0.0), Vector2(-0.02, 0.45), Vector2(0.10, 0.85), Vector2(0.35, 1.02), Vector2(0.75, 1.0), Vector2(1.25, 0.72),
	Vector2(2.0, 0.46), Vector2(3.8, 0.36), Vector2(8.0, 0.55), Vector2(18.0, 0.9), Vector2(45.0, 2.6), Vector2(120.0, 9.0)]
## Shovels are not straight: how much the bank goes up and down on the way round.
const UNEVEN: float = 0.16
const STEPS_ALONG: float = 0.8

var _rng := RandomNumberGenerator.new()


func _build_ice(rink: RinkSpec, _home: TeamData) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(rink.width, rink.length)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/shaders/pond_ice.gdshader") as Shader
	paint.set_shader_parameter("half_size", Vector2(rink.half_width(), rink.half_length()))
	paint.set_shader_parameter("corner", rink.corner_radius)
	paint.set_shader_parameter("goal_z", rink.goal_line_z())
	paint.set_shader_parameter("crease_r", rink.crease_radius)
	paint.set_shader_parameter("wear", load("res://assets/textures/ice_wear.png"))
	paint.set_shader_parameter("marks", marks.get_texture())
	_ice_paint = paint
	Materials.add(self, mesh, paint)


## Clear ice does not mirror much under falling snow.
func make_mirror(light: ArenaLight) -> void:
	light.mirror = null


func _build_boards(rink: RinkSpec, _home: TeamData) -> void:
	var loop: PackedVector2Array = _fine(rink.perimeter(CORNER_STEPS))
	var lumps := FastNoiseLite.new()
	lumps.seed = 5
	lumps.frequency = 0.35
	var points: Array[PackedVector3Array] = []
	for shape: Vector2 in BANK:
		var ring := PackedVector3Array()
		for p: Vector2 in loop:
			var out: Vector2 = rink.boards_normal(p * 0.9999)
			var at: Vector2 = p + out * shape.x
			var lump: float = lumps.get_noise_2d(at.x, at.y) * UNEVEN * clampf(shape.x * 4.0, 0.0, 1.0) * maxf(shape.x * 0.12, 1.0)
			ring.append(Vector3(at.x, maxf(shape.y * rink.board_height + lump, 0.0 if shape.x < 0.2 else 0.06), at.y))
		points.append(ring)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for i: int in points.size() - 1:
		for j: int in loop.size():
			var k: int = (j + 1) % loop.size()
			for v: Vector3 in [points[i][j], points[i + 1][k], points[i][k], points[i][j], points[i + 1][j], points[i + 1][k]]:
				tool.add_vertex(v)
	tool.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/shaders/snow_ground.gdshader") as Shader
	Materials.add(self, tool.commit(), paint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The same way round with a point every step, and none twice.
static func _fine(loop: PackedVector2Array) -> PackedVector2Array:
	var made := PackedVector2Array()
	for i: int in loop.size():
		var a: Vector2 = loop[i]
		var b: Vector2 = loop[(i + 1) % loop.size()]
		var many: int = ceili(a.distance_to(b) / STEPS_ALONG)
		for k: int in many:
			made.append(a.lerp(b, float(k) / many))
	return made
