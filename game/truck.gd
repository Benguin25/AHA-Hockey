class_name Truck
extends Node3D
## Something with wheels that has no business on the ice: an ambulance, a fire truck or the
## ice machine. It drives towards -z. Made of blocks with cut corners.

enum Kind { AMBULANCE, FIRE, ZAMBONI }
const CUT: float = 0.06
## Turns a second of the lights on the roof, and how bright they are.
const FLASHES: float = 2.2
const FLASH: float = 7.0

var kind: Kind = Kind.AMBULANCE
var siren: bool = false
## 0 shut, 1 open: the doors at the back.
var doors: float = 0.0
## Where the water comes out, and where a man at the wheel sits.
var nozzle := Vector3.ZERO
var seat := Vector3.ZERO
## Half its length, and how wide it is.
var half: float = 3.0
var wide: float = 2.2
var _wheels: Array[Node3D] = []
var _radius: float = 0.42
var _lamps: Array[StandardMaterial3D] = []
var _lights: Array[OmniLight3D] = []
var _hinges: Array[Node3D] = []
var _clock: float = 0.0
var _was := Vector3.INF


func build(p_kind: Kind) -> void:
	kind = p_kind
	match kind:
		Kind.AMBULANCE:
			_build_ambulance()
		Kind.FIRE:
			_build_fire()
		Kind.ZAMBONI:
			_build_zamboni()


func _build_ambulance() -> void:
	half = 2.75
	wide = 2.1
	var white := Materials.flat(Color(0.93, 0.94, 0.95), 0.35)
	var red := Materials.flat(Color(0.80, 0.05, 0.06), 0.4)
	var inside := Materials.flat(Color(0.55, 0.58, 0.60), 0.8)
	# The box is hollow at the back, so there is somewhere to throw him.
	_block(Vector3(2.1, 0.10, 3.5), Vector3(0, 0.62, 1.0), white)
	_block(Vector3(2.1, 0.10, 3.5), Vector3(0, 2.62, 1.0), white)
	_block(Vector3(2.1, 2.0, 0.10), Vector3(0, 1.62, -0.72), white)
	for side: float in [-1.0, 1.0]:
		_block(Vector3(0.10, 2.0, 3.5), Vector3(side * 1.0, 1.62, 1.0), white)
		_block(Vector3(0.02, 0.24, 3.46), Vector3(side * 1.055, 1.18, 1.0), red, 0.005)
		_write("AMBULANCE", Vector3(side * 1.07, 1.72, 1.15), side, 0.0042, Color(0.80, 0.05, 0.06))
		_cross(Vector3(side * 1.06, 2.22, 1.0), side)
		var hinge := Node3D.new()
		hinge.position = Vector3(side * 1.0, 1.62, 2.76)
		add_child(hinge)
		_hinges.append(hinge)
		Materials.add(hinge, block(Vector3(0.98, 1.9, 0.07), 0.02), white, Vector3(-side * 0.5, 0, 0))
		Materials.add(hinge, Materials.box(Vector3(0.55, 0.5, 0.08)), _glass(), Vector3(-side * 0.5, 0.5, 0))
	Materials.add(self, Materials.box(Vector3(1.85, 1.85, 0.04)), inside, Vector3(0, 1.62, -0.62))
	# The cab.
	_block(Vector3(2.0, 0.85, 1.9), Vector3(0, 1.0, -1.65), white, 0.10)
	_cab(Vector3(1.85, 0.75, 1.05), Vector3(0, 1.78, -1.25), 0.45, white)
	_block(Vector3(2.02, 0.18, 0.12), Vector3(0, 0.62, -2.66), Materials.flat(Color(0.12, 0.12, 0.13), 0.6), 0.03)
	_nose(Vector3(0, 0.98, -2.60), 0.78, Color(0.10, 0.10, 0.11))
	for z: float in [-1.75, 1.75]:
		_axle(z, 0.42, 0.98)
	_roof_lights(Vector3(0, 2.76, -0.55), 0.62)


func _build_fire() -> void:
	half = 3.9
	wide = 2.4
	var red := Materials.flat(Color(0.72, 0.03, 0.03), 0.28)
	var white := Materials.flat(Color(0.93, 0.93, 0.92), 0.4)
	var steel := Materials.flat(Color(0.72, 0.74, 0.77), 0.25)
	steel.metallic = 0.7
	_block(Vector3(2.4, 1.55, 5.0), Vector3(0, 1.45, 1.30), red, 0.08)
	_block(Vector3(2.42, 0.16, 7.6), Vector3(0, 0.98, 0.0), white, 0.02)
	_block(Vector3(2.4, 1.10, 2.4), Vector3(0, 1.22, -2.6), red, 0.12)
	_cab(Vector3(2.3, 0.95, 2.0), Vector3(0, 2.18, -2.45), 0.22, red)
	_block(Vector3(2.44, 0.26, 0.20), Vector3(0, 0.62, -3.86), steel, 0.04)
	_nose(Vector3(0, 1.22, -3.80), 0.92, Color(0.75, 0.77, 0.80))
	for side: float in [-1.0, 1.0]:
		_write("FIRE DEPT", Vector3(side * 1.215, 1.75, 1.5), side, 0.0052, Color(0.98, 0.86, 0.35))
		for i: int in 3:
			_block(Vector3(0.04, 0.80, 1.05), Vector3(side * 1.20, 1.55, -0.35 + i * 1.25), steel if i == 0 else red, 0.01)
	# The ladder on top.
	for side: float in [-1.0, 1.0]:
		_block(Vector3(0.07, 0.10, 5.6), Vector3(side * 0.32, 2.62, 0.95), steel, 0.01)
	for i: int in 12:
		_block(Vector3(0.62, 0.05, 0.05), Vector3(0, 2.62, -1.65 + i * 0.47), steel, 0.01)
	for z: float in [-0.9, 3.0]:
		_block(Vector3(0.9, 0.32, 0.10), Vector3(0, 2.40, z), steel, 0.01)
	# The cannon behind the cab.
	nozzle = Vector3(0.0, 3.02, -1.55)
	_block(Vector3(0.30, 0.42, 0.30), Vector3(0, 2.72, -1.2), red, 0.04)
	var pipe: MeshInstance3D = Materials.add(self, Materials.cylinder(0.075, 0.8, 12), steel, Vector3(0, 3.0, -1.3))
	pipe.rotation.x = PI * 0.5
	for z: float in [-2.6, 1.2, 2.5]:
		_axle(z, 0.50, 1.10)
	_roof_lights(Vector3(0, 2.76, -2.5), 0.85)


func _build_zamboni() -> void:
	half = 2.1
	wide = 2.0
	var blue := Materials.flat(Color(0.05, 0.22, 0.55), 0.35)
	var white := Materials.flat(Color(0.92, 0.93, 0.94), 0.4)
	var dark := Materials.flat(Color(0.10, 0.10, 0.11), 0.7)
	_block(Vector3(1.9, 0.75, 3.6), Vector3(0, 0.92, -0.1), blue, 0.08)
	# The snow tank in front is taller than the driver can see over.
	_block(Vector3(1.8, 0.95, 1.9), Vector3(0, 1.72, -0.95), white, 0.12)
	_block(Vector3(1.5, 0.30, 0.9), Vector3(0, 1.40, 1.05), dark, 0.05)
	_block(Vector3(1.4, 0.55, 0.14), Vector3(0, 1.78, 1.42), dark, 0.05)
	# The part that does the ice.
	_block(Vector3(2.15, 0.34, 0.75), Vector3(0, 0.26, 2.0), Materials.flat(Color(0.75, 0.77, 0.80), 0.3), 0.04)
	var wheel: MeshInstance3D = Materials.add(self, Materials.ring(0.19, 0.23), dark, Vector3(0, 1.98, 0.42))
	wheel.rotation.x = 0.9
	for side: float in [-1.0, 1.0]:
		_write("ICE ICE MAYBE", Vector3(side * 0.915, 1.74, -0.95), side, 0.0030, Color(0.05, 0.22, 0.55))
	for z: float in [-1.15, 1.05]:
		_axle(z, 0.40, 0.88)
	_beam(Vector3(0.62, 0.95, -1.92), Color(1.0, 0.95, 0.8))
	_beam(Vector3(-0.62, 0.95, -1.92), Color(1.0, 0.95, 0.8))
	seat = Vector3(0.0, 1.62, 1.0)
	_lamp(Vector3(0.62, 2.28, -0.3), Color(1.0, 0.55, 0.05))
	siren = true


## The windows and the roof over them, with a windscreen that leans back.
func _cab(size: Vector3, at: Vector3, slope: float, paint: Material) -> void:
	Materials.add(self, _wedge(size, slope), _glass(), at)
	_block(Vector3(size.x, 0.10, size.z - slope + 0.05), at + Vector3(0, size.y * 0.5, slope * 0.5), paint, 0.03)
	for side: float in [-1.0, 1.0]:
		_block(Vector3(0.08, size.y, 0.12), at + Vector3(side * size.x * 0.48, 0, size.z * 0.42), paint, 0.01)


static func _glass() -> StandardMaterial3D:
	var m := Materials.flat(Color(0.05, 0.07, 0.09), 0.06)
	m.metallic_specular = 0.9
	return m


## Grille and headlights.
func _nose(at: Vector3, apart: float, grille: Color) -> void:
	_block(Vector3(apart * 1.2, 0.42, 0.06), at, Materials.flat(grille, 0.3), 0.01)
	for side: float in [-1.0, 1.0]:
		_beam(at + Vector3(side * apart, 0.0, -0.02), Color(1.0, 0.97, 0.88))


func _beam(at: Vector3, colour: Color) -> void:
	var m := Materials.flat(colour, 0.2)
	m.emission_enabled = true
	m.emission = colour
	m.emission_energy_multiplier = 3.0
	var lamp: MeshInstance3D = Materials.add(self, Materials.cylinder(0.13, 0.08, 16), m, at)
	lamp.rotation.x = PI * 0.5


func _axle(z: float, radius: float, out: float) -> void:
	_radius = radius
	var rubber := Materials.flat(Color(0.05, 0.05, 0.055), 0.85)
	var rim := Materials.flat(Color(0.75, 0.77, 0.80), 0.3)
	for side: float in [-1.0, 1.0]:
		var wheel := Node3D.new()
		wheel.position = Vector3(side * (out - 0.08), radius, z)
		add_child(wheel)
		for part: Array in [[radius, 0.28, rubber], [radius * 0.58, 0.30, rim]]:
			var tyre: MeshInstance3D = Materials.add(wheel, Materials.cylinder(part[0], part[1], 20), part[2])
			tyre.rotation.z = PI * 0.5
		for i: int in 3:
			var bolt: MeshInstance3D = Materials.add(wheel, Materials.box(Vector3(0.31, radius * 0.9, 0.05)), rubber)
			bolt.rotation.x = i * PI / 3.0
		_wheels.append(wheel)


func _roof_lights(at: Vector3, apart: float) -> void:
	_block(Vector3(apart * 2.0 + 0.4, 0.08, 0.34), at - Vector3(0, 0.08, 0), Materials.flat(Color(0.12, 0.12, 0.13), 0.5), 0.01)
	_lamp(at + Vector3(-apart, 0.03, 0), Color(1.0, 0.05, 0.05))
	_lamp(at + Vector3(apart, 0.03, 0), Color(0.08, 0.25, 1.0))


func _lamp(at: Vector3, colour: Color) -> void:
	var m := Materials.flat(colour, 0.2)
	m.emission_enabled = true
	m.emission = colour
	_lamps.append(m)
	_block(Vector3(0.40, 0.17, 0.26), at, m, 0.04)
	var light := OmniLight3D.new()
	light.light_color = colour
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.position = at + Vector3(0, 0.5, 0)
	add_child(light)
	_lights.append(light)


func _write(words: String, at: Vector3, side: float, size: float, colour: Color) -> void:
	var sign := Label3D.new()
	sign.text = words
	sign.font = load(RoofView.FONT) as Font
	sign.font_size = 96
	sign.pixel_size = size
	sign.modulate = colour
	sign.outline_size = 0
	sign.shaded = true
	sign.position = at
	sign.rotation.y = side * PI * 0.5
	add_child(sign)


func _cross(at: Vector3, side: float) -> void:
	var red := Materials.flat(Color(0.80, 0.05, 0.06), 0.4)
	for size: Vector3 in [Vector3(0.01, 0.42, 0.14), Vector3(0.01, 0.14, 0.42)]:
		Materials.add(self, Materials.box(size), red, at + Vector3(side * 0.004, 0, 0))


func _block(size: Vector3, at: Vector3, paint: Material, cut: float = CUT) -> void:
	Materials.add(self, block(size, cut), paint, at)


## Once a drawn frame.
func roll(dt: float) -> void:
	_clock += dt
	if _was != Vector3.INF and dt > 0.0:
		var gone: float = (global_position - _was).dot(-global_basis.z)
		for wheel: Node3D in _wheels:
			wheel.rotation.x -= gone / _radius
	_was = global_position
	for i: int in _lamps.size():
		var on: float = 1.0 if siren and fposmod(_clock * FLASHES + i * 0.5, 1.0) < 0.5 else 0.0
		_lamps[i].emission_energy_multiplier = 0.3 + on * FLASH
		_lights[i].light_energy = on * 3.0
	for i: int in _hinges.size():
		_hinges[i].rotation.y = (1.0 if i == 1 else -1.0) * doors * 1.9


## Somewhere else at once: the wheels do not turn for that.
func jump() -> void:
	_was = Vector3.INF


## A box with its edges cut off.
static func block(size: Vector3, cut: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: Vector3 = size * 0.5
	var c: float = minf(cut, minf(h.x, minf(h.y, h.z)) * 0.9)
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for s: float in [-1.0, 1.0]:
			var quad: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[axis] = s * h[axis]
				p[u] = corner.x * (h[u] - c)
				p[v] = corner.y * (h[v] - c)
				quad.append(p)
			_face(tool, quad)
			# The cut between this side and the next one round.
			for s2: float in [-1.0, 1.0]:
				var edge: Array[Vector3] = []
				for part: Array in [[0, -1.0], [0, 1.0], [1, 1.0], [1, -1.0]]:
					var p := Vector3.ZERO
					p[axis] = s * (h[axis] - (c if part[0] == 1 else 0.0))
					p[u] = s2 * (h[u] - (c if part[0] == 0 else 0.0))
					p[v] = float(part[1]) * (h[v] - c)
					edge.append(p)
				_face(tool, edge)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				_face(tool, [Vector3(x * h.x, y * (h.y - c), z * (h.z - c)), Vector3(x * (h.x - c), y * h.y, z * (h.z - c)), Vector3(x * (h.x - c), y * (h.y - c), z * h.z)])
	return tool.commit()


## A box whose front leans back this far at the top.
static func _wedge(size: Vector3, slope: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: Vector3 = size * 0.5
	var p: Array[Vector3] = []
	for y: float in [-1.0, 1.0]:
		var front: float = -h.z + (slope if y > 0.0 else 0.0)
		p.append_array([Vector3(-h.x, y * h.y, front), Vector3(h.x, y * h.y, front), Vector3(h.x, y * h.y, h.z), Vector3(-h.x, y * h.y, h.z)])
	for quad: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		_face(tool, [p[quad[0]], p[quad[1]], p[quad[2]], p[quad[3]]])
	return tool.commit()


## Three or four corners of a flat side, seen from away from the middle.
static func _face(tool: SurfaceTool, corners: Array[Vector3]) -> void:
	var normal: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	var middle := Vector3.ZERO
	for p: Vector3 in corners:
		middle += p / corners.size()
	var out: bool = normal.dot(middle) > 0.0
	tool.set_normal(normal if out else -normal)
	for i: int in range(1, corners.size() - 1):
		for p: Vector3 in ([corners[0], corners[i + 1], corners[i]] if out else [corners[0], corners[i], corners[i + 1]]):
			tool.add_vertex(p)
