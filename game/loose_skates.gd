class_name LooseSkates
extends Node3D
## He was hit so hard that his skates are still standing there. For show only.

## Boot, steel and the part between them, as numbered in the model.
const PARTS: Array[int] = [3, 4, 8]
## They rock for a moment: how far, how quickly, and how soon it stops.
const ROCKS: float = 0.42
const RATE: float = 13.0
const SETTLES: float = 1.9

static var _shapes: Dictionary[Mesh, Array] = {}

var out: bool = false
var _feet: Array[MeshInstance3D] = []
var _clock: float = 0.0
var _way := Vector3.RIGHT


func build(rig: PlayerRig) -> void:
	for shape: ArrayMesh in _shape_of(rig.body.mesh):
		var foot := MeshInstance3D.new()
		foot.mesh = shape
		foot.set_surface_override_material(0, rig.paint.duplicate() as Material)
		(foot.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("bare_feet", 0.0)
		add_child(foot)
		_feet.append(foot)
	visible = false


## Left and right out of the whole man, as he stands.
static func _shape_of(whole: Mesh) -> Array:
	if _shapes.has(whole):
		return _shapes[whole]
	var made: Array = []
	for side: float in [-1.0, 1.0]:
		var mesh := ArrayMesh.new()
		var all: Array = whole.surface_get_arrays(0)
		var parts: PackedVector2Array = all[Mesh.ARRAY_TEX_UV2]
		var places: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = all[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i: int in range(0, index.size(), 3):
			if roundi(parts[index[i]].y) in PARTS and places[index[i]].x * side > 0.0:
				kept.append_array([index[i], index[i + 1], index[i + 2]])
		all[Mesh.ARRAY_INDEX] = kept
		all[Mesh.ARRAY_BONES] = null
		all[Mesh.ARRAY_WEIGHTS] = null
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
		made.append(mesh)
	_shapes[whole] = made
	return made


## Where he stood, the way he faced, and the way he left.
func stand(at: Vector2, facing: float, push: Vector2) -> void:
	out = true
	visible = true
	_clock = 0.0
	position = Vector3(at.x, 0.0, at.y)
	rotation = Vector3(0.0, -facing - PI * 0.5, 0.0)
	var flat: Vector3 = basis.inverse() * Vector3(push.x, 0.0, push.y)
	_way = Vector3.UP.cross(flat.normalized()) if flat.length() > 0.1 else Vector3.RIGHT


func put_back() -> void:
	out = false
	visible = false


func step(dt: float) -> void:
	if not out or _clock > 4.0:
		return
	_clock += dt
	for i: int in 2:
		_feet[i].transform = Transform3D(Basis(_way, ROCKS * sin(_clock * RATE + i * 0.9) * exp(-_clock * SETTLES)), Vector3.ZERO)
