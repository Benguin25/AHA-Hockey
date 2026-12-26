class_name Materials
extends RefCounted
## Plain-colour materials and small mesh helpers for the placeholder look.


static func flat(colour: Color, roughness: float = 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = roughness
	if colour.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Unshaded and see-through, for markers drawn on the ice.
static func marker(colour: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = flat(colour)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func add(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


static func box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func cylinder(radius: float, height: float, sides: int = 24) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	return mesh


static func capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return mesh


static func sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


static func ring(inner: float, outer: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	return mesh


## Stretches a unit-height mesh node between two points.
static func span(node: Node3D, from: Vector3, to: Vector3) -> void:
	var along: Vector3 = to - from
	var length: float = along.length()
	if length < 0.001:
		return
	var up: Vector3 = along / length
	var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.y) > 0.9 else Vector3.UP).normalized()
	node.transform = Transform3D(Basis(side, up * length, side.cross(up)), (from + to) * 0.5)


## Clear plastic with a sharp shine.
static func visor() -> StandardMaterial3D:
	var m: StandardMaterial3D = flat(Color(0.70, 0.74, 0.78, 0.05), 0.05)
	m.metallic_specular = 0.8
	return m


## For a part that is not there right now.
static func unseen() -> StandardMaterial3D:
	return flat(Color(0, 0, 0, 0))


## Takes its colour from the mesh.
static func painted(roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = roughness
	return m
