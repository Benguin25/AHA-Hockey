class_name LooseHelmet
extends Node3D
## A helmet that came off: flies, bounces, slides and lies there until its owner
## is back at a faceoff. For show only.

const HELMET: int = 6
const STRAP: int = 9
const GRAVITY: float = 9.8
## Its middle is this far above the ice when it lies there.
const RADIUS: float = 0.12
const BOUNCE: float = 0.30
const SLIDE: float = 2.8
## Speed along the ice it keeps in each bounce.
const SCRAPE: float = 0.72

static var _shapes: Dictionary[Mesh, ArrayMesh] = {}
static var _middles: Dictionary[Mesh, Vector3] = {}

var out: bool = false
var _speed := Vector3.ZERO
var _spin := Vector3.ZERO
var _middle := Vector3.ZERO
## Where it lay when a replay started, if it did.
var _lay: bool = false
var _lay_at := Transform3D.IDENTITY


func build(rig: PlayerRig) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = _shape_of(rig.body.mesh)
	_middle = _middles[rig.body.mesh]
	piece.position = -_middle
	add_child(piece)
	piece.set_surface_override_material(0, rig.paint.duplicate() as Material)
	if piece.mesh.get_surface_count() > 1:
		piece.set_surface_override_material(1, Materials.visor())
	visible = false


## The helmet's own triangles out of the whole man.
static func _shape_of(whole: Mesh) -> ArrayMesh:
	if _shapes.has(whole):
		return _shapes[whole]
	var made := ArrayMesh.new()
	var box := AABB()
	for surface: int in whole.get_surface_count():
		var all: Array = whole.surface_get_arrays(surface)
		var parts: PackedVector2Array = all[Mesh.ARRAY_TEX_UV2]
		var kept := PackedInt32Array()
		var index: PackedInt32Array = all[Mesh.ARRAY_INDEX]
		for i: int in range(0, index.size(), 3):
			if roundi(parts[index[i]].y) in [HELMET, STRAP]:
				kept.append_array([index[i], index[i + 1], index[i + 2]])
		if kept.is_empty():
			continue
		all[Mesh.ARRAY_INDEX] = kept
		all[Mesh.ARRAY_BONES] = null
		all[Mesh.ARRAY_WEIGHTS] = null
		var places: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
		for i: int in kept:
			box = AABB(places[i], Vector3.ZERO) if box.size == Vector3.ZERO and box.position == Vector3.ZERO else box.expand(places[i])
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	_shapes[whole] = made
	_middles[whole] = box.get_center()
	return made


## Off his head and away. Head is where the head bone is, as the man's own parent sees it.
func fly(head: Transform3D, rig: PlayerRig, speed: Vector3, spin: Vector3) -> void:
	out = true
	visible = true
	transform = Transform3D(head.basis.orthonormalized(), head * (_middle - rig.rest[&"head"]))
	_speed = speed
	_spin = spin


func set_mirrored(on: bool) -> void:
	for piece: Node in get_children():
		((piece as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("mirrored", 1.0 if on else 0.0)


func remember() -> void:
	_lay = out
	_lay_at = transform


## Back to where it lay, and says whether it was off.
func recall() -> bool:
	if not _lay:
		return false
	_lay = false
	out = true
	visible = true
	transform = Transform3D(_lay_at.basis, Vector3(_lay_at.origin.x, RADIUS, _lay_at.origin.z))
	_speed = Vector3.ZERO
	_spin = Vector3.ZERO
	return true


func put_back() -> void:
	out = false
	visible = false


func step(dt: float, rink: RinkSpec) -> void:
	if not out or (_speed == Vector3.ZERO and _spin == Vector3.ZERO):
		return
	_speed.y -= GRAVITY * dt
	position += _speed * dt
	if _spin.length() > 0.01:
		basis = Basis(_spin.normalized(), _spin.length() * dt) * basis
	if position.y < RADIUS:
		position.y = RADIUS
		if absf(_speed.y) > 1.0:
			_speed = Vector3(_speed.x * SCRAPE, absf(_speed.y) * BOUNCE, _speed.z * SCRAPE)
			# It rolls the way it goes from here on.
			_spin = _spin.lerp(Vector3(_speed.z, _spin.y * 0.3, -_speed.x) / RADIUS * 0.5, 0.6)
		else:
			# Sliding on the ice until it stops.
			_speed.y = 0.0
			_speed = _speed.move_toward(Vector3.ZERO, SLIDE * dt)
			_spin = Vector3(0.0, _spin.y, 0.0).move_toward(Vector3.ZERO, 14.0 * dt)
			basis = Basis(basis.get_rotation_quaternion().slerp(Quaternion(Vector3.UP, basis.get_euler().y), 1.0 - exp(-9.0 * dt)))
	var spot := Vector2(position.x, position.z)
	var over: float = rink.boards_distance(spot) + RADIUS
	if over > 0.0 and over < 0.6 and position.y < 2.6:
		var way: Vector2 = rink.boards_normal(spot)
		spot -= way * over
		position = Vector3(spot.x, position.y, spot.y)
		var into: float = Vector2(_speed.x, _speed.z).dot(way)
		if into > 0.0:
			_speed -= Vector3(way.x, 0.0, way.y) * into * 1.4
