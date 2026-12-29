class_name Trophy
extends Node3D
## The cup the champions win: a wide silver bowl with two handles and a gold puck on the lid,
## on a dark foot with a gold band. Our own design. It stands on its own origin.

const TALL: float = 0.80
const SILVER := Color(0.86, 0.88, 0.92)
const GOLD := Color(0.95, 0.70, 0.22)
const WOOD := Color(0.09, 0.06, 0.05)
const SIDES: int = 40
## Half its width at each height, from the foot of the stem to the top of the lid.
const SHAPE: Array[Vector2] = [
	Vector2(0.115, 0.160), Vector2(0.105, 0.175), Vector2(0.050, 0.205), Vector2(0.036, 0.250), Vector2(0.058, 0.275), Vector2(0.038, 0.300),
	Vector2(0.060, 0.330), Vector2(0.130, 0.365), Vector2(0.178, 0.420), Vector2(0.200, 0.490), Vector2(0.205, 0.555), Vector2(0.225, 0.580),
	Vector2(0.225, 0.592), Vector2(0.190, 0.600), Vector2(0.165, 0.632), Vector2(0.105, 0.668), Vector2(0.040, 0.690), Vector2(0.030, 0.720), Vector2(0.0, 0.724)]


func _init() -> void:
	Materials.add(self, Materials.cylinder(0.175, 0.045, SIDES), Materials.flat(WOOD, 0.3), Vector3(0, 0.0225, 0))
	Materials.add(self, Materials.cylinder(0.150, 0.100, SIDES), Materials.flat(WOOD, 0.3), Vector3(0, 0.09, 0))
	Materials.add(self, Materials.cylinder(0.154, 0.040, SIDES), _metal(GOLD), Vector3(0, 0.092, 0))
	Materials.add(self, _bowl(), _metal(SILVER))
	Materials.add(self, Materials.ring(0.196, 0.212), _metal(GOLD), Vector3(0, 0.505, 0))
	for side: int in 2:
		var ear: MeshInstance3D = Materials.add(self, Materials.ring(0.072, 0.098), _metal(GOLD), Vector3(0.235 * (-1.0 if side == 0 else 1.0), 0.485, 0))
		ear.rotation.x = PI * 0.5
	Materials.add(self, Materials.cylinder(0.055, 0.036, SIDES), _metal(GOLD), Vector3(0, 0.735, 0)).rotation.x = 0.0


## Bright by itself too: there is little in the dark rink for it to mirror.
static func _metal(colour: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = Materials.flat(colour, 0.22)
	m.metallic = 0.55
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 0.5
	return m


static func _bowl() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in SHAPE.size() - 1:
		for k: int in SIDES:
			var a: float = TAU * k / SIDES
			var b: float = TAU * (k + 1) / SIDES
			var low: Vector2 = SHAPE[i]
			var high: Vector2 = SHAPE[i + 1]
			var corners: Array[Vector3] = [_at(low, a), _at(high, a), _at(high, b), _at(low, a), _at(high, b), _at(low, b)]
			for c: Vector3 in corners:
				tool.add_vertex(c)
	tool.index()
	tool.generate_normals()
	return tool.commit()


static func _at(where: Vector2, angle: float) -> Vector3:
	return Vector3(cos(angle) * where.x, where.y, sin(angle) * where.x)
