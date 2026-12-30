class_name Litter
extends Node3D
## Hundreds of things from the stands: hats, hot dogs, or what people had in their hands. They
## fly over the glass, bounce, slide a little and lie there. For show only.

enum Kind { HAT, HOT_DOG, TRASH }
## Metres up they come from, seconds in the air, and seconds until the last one is thrown.
const FROM_HEIGHT := Vector2(4.0, 11.0)
const FLIGHT := Vector2(1.0, 1.9)
const PEAK := Vector2(1.5, 4.0)
## The bounce: seconds, metres up, and metres further on.
const BOUNCE: float = 0.38
const HOP: float = 0.32
const SLIDES: float = 0.9
const LIES: Array[float] = [0.02, 0.045, 0.06]


class Thrown:
	var many: MultiMesh
	var at: int
	var from: Vector3
	var to: Vector3
	var starts: float
	var flight: float
	var peak: float
	var spin: Vector3
	var lands: Basis
	var size: float
	var done: bool = false


var busy: bool = false
var _things: Array[Thrown] = []
var _clock: float = 0.0
var _rng := RandomNumberGenerator.new()
static var _shapes: Dictionary[int, Array] = {}


## Round a spot, or all over the ice if within is large.
func throw(kind: Kind, count: int, spot: Vector2, within: float, over: float, rink: RinkSpec, seed_value: int, colours: Array[Color]) -> void:
	clean()
	_rng.seed = seed_value
	busy = true
	_clock = 0.0
	var meshes: Array = shapes(kind)
	for which: int in meshes.size():
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = meshes[which] as Mesh
		many.instance_count = count / meshes.size()
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.custom_aabb = AABB(Vector3(-40, -1, -50), Vector3(80, 30, 100))
		add_child(node)
		for i: int in many.instance_count:
			var t := Thrown.new()
			t.many = many
			t.at = i
			var to := spot + Vector2.from_angle(_rng.randf() * TAU) * within * sqrt(_rng.randf())
			var deep: float = rink.boards_distance(to) + 0.4
			for tries: int in 3:
				if deep > 0.0:
					to -= rink.boards_normal(to) * deep
					deep = rink.boards_distance(to) + 0.4
			# From the nearest stand, or any of them.
			var out: float = _rng.randf() * TAU
			var seat := to + Vector2.from_angle(out) * 40.0
			seat = Vector2(clampf(seat.x, -rink.half_width() - 7.0, rink.half_width() + 7.0), clampf(seat.y, -rink.half_length() - 7.0, rink.half_length() + 7.0))
			var up: float = _rng.randf_range(FROM_HEIGHT.x, FROM_HEIGHT.y)
			t.from = Vector3(seat.x, up, seat.y)
			t.to = Vector3(to.x, LIES[kind], to.y)
			t.starts = over * _rng.randf()
			t.flight = _rng.randf_range(FLIGHT.x, FLIGHT.y)
			t.peak = _rng.randf_range(PEAK.x, PEAK.y)
			t.spin = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9), _rng.randf_range(-9, 9))
			var tip: float = PI if kind == Kind.HAT and _rng.randf() < 0.4 else 0.0
			t.lands = Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, tip + _rng.randf_range(-0.12, 0.12))
			if kind == Kind.TRASH and which == 0:
				t.lands *= Basis(Vector3.FORWARD, PI * 0.5)
			t.size = _rng.randf_range(0.9, 1.2)
			_things.append(t)
			many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), t.from))
			many.set_instance_color(i, colours[_rng.randi_range(0, colours.size() - 1)] if not colours.is_empty() else Color.WHITE)


func clean() -> void:
	busy = false
	_things.clear()
	for old: Node in get_children():
		old.queue_free()


func move(dt: float) -> void:
	if not busy:
		return
	_clock += dt
	for t: Thrown in _things:
		if t.done or _clock < t.starts:
			continue
		var gone: float = _clock - t.starts
		var way := Vector3(t.to.x - t.from.x, 0.0, t.to.z - t.from.z).normalized()
		var place: Vector3
		var turned: Basis
		if gone < t.flight:
			var part: float = gone / t.flight
			var stop: Vector3 = t.to - way * SLIDES
			place = t.from.lerp(stop, part)
			# Up first, then down faster and faster.
			place.y = lerpf(t.from.y, t.to.y, part * part) + t.peak * 4.0 * part * (1.0 - part)
			turned = Basis.from_euler(t.spin * gone)
		else:
			var after: float = (gone - t.flight) / BOUNCE
			var part: float = clampf(after, 0.0, 1.0)
			var slide: float = 1.0 - pow(1.0 - clampf(after / 2.2, 0.0, 1.0), 2.0)
			place = t.to - way * SLIDES * (1.0 - slide)
			place.y = t.to.y + HOP * 4.0 * part * (1.0 - part)
			turned = Basis(Basis.from_euler(t.spin * t.flight).get_rotation_quaternion().slerp(t.lands.get_rotation_quaternion(), smoothstep(0.0, 1.0, part)))
			t.done = after >= 2.2
		t.many.set_instance_transform(t.at, Transform3D(turned.scaled(Vector3.ONE * t.size), place))


static func shapes(kind: Kind) -> Array:
	if _shapes.has(kind):
		return _shapes[kind]
	var made: Array = []
	match kind:
		Kind.HAT:
			# A cap with a brim.
			var crown := SphereMesh.new()
			crown.radius = 0.13
			crown.height = 0.15
			crown.is_hemisphere = true
			crown.radial_segments = 14
			crown.rings = 5
			var brim := Materials.cylinder(0.12, 0.012, 14)
			made.append(_join([[crown, Transform3D.IDENTITY, Color.WHITE], [brim, Transform3D(Basis.from_scale(Vector3(0.95, 1.0, 1.25)), Vector3(0, 0.005, -0.10)), Color(0.8, 0.8, 0.8)],
				[Materials.sphere(0.014), Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), Color.WHITE]]))
		Kind.HOT_DOG:
			var long := Basis(Vector3.FORWARD, PI * 0.5)
			var bun := Color(0.80, 0.52, 0.24)
			made.append(_join([[Materials.capsule(0.040, 0.24), Transform3D(long, Vector3(0, 0, 0.034)), bun], [Materials.capsule(0.040, 0.24), Transform3D(long, Vector3(0, 0, -0.034)), bun],
				[Materials.capsule(0.027, 0.29), Transform3D(long, Vector3(0, 0.026, 0)), Color(0.62, 0.13, 0.06)], [Materials.capsule(0.007, 0.22), Transform3D(long, Vector3(0, 0.054, 0)), Color(1.0, 0.76, 0.05)]]))
		Kind.TRASH:
			var cup := Materials.cylinder(0.052, 0.17, 12)
			cup.bottom_radius = 0.038
			made.append(_join([[cup, Transform3D.IDENTITY, Color(0.85, 0.08, 0.08)], [Materials.cylinder(0.056, 0.012, 12), Transform3D(Basis.IDENTITY, Vector3(0, 0.088, 0)), Color.WHITE],
				[Materials.cylinder(0.006, 0.10, 6), Transform3D(Basis.IDENTITY, Vector3(0.015, 0.13, 0)), Color(0.9, 0.9, 0.95)]]))
			made.append(_join([[Materials.box(Vector3(0.13, 0.17, 0.08)), Transform3D.IDENTITY, Color(0.95, 0.93, 0.88)], [Materials.box(Vector3(0.04, 0.171, 0.081)), Transform3D.IDENTITY, Color(0.85, 0.08, 0.08)],
				[Materials.sphere(0.055), Transform3D(Basis.IDENTITY, Vector3(0.02, 0.09, 0)), Color(1.0, 0.92, 0.62)], [Materials.sphere(0.045), Transform3D(Basis.IDENTITY, Vector3(-0.03, 0.09, 0)), Color(1.0, 0.90, 0.55)]]))
			var paper := Materials.sphere(0.055)
			paper.radial_segments = 6
			paper.rings = 3
			made.append(_join([[paper, Transform3D.IDENTITY, Color(0.93, 0.93, 0.90)]]))
	_shapes[kind] = made
	return made


## Several plain shapes as one, each with its own colour.
static func _join(parts: Array) -> ArrayMesh:
	var places := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()
	for part: Array in parts:
		var all: Array = (part[0] as PrimitiveMesh).get_mesh_arrays()
		var where: Transform3D = part[1]
		var start: int = places.size()
		var turn: Basis = where.basis.inverse().transposed()
		for p: Vector3 in all[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			places.append(where * p)
			colours.append(part[2] as Color)
		for n: Vector3 in all[Mesh.ARRAY_NORMAL] as PackedVector3Array:
			normals.append((turn * n).normalized())
		for i: int in all[Mesh.ARRAY_INDEX] as PackedInt32Array:
			index.append(start + i)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.75
	mesh.surface_set_material(0, paint)
	return mesh
