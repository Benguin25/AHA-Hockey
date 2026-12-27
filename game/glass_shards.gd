class_name GlassShards
extends MultiMeshInstance3D
## Pieces of a broken pane. Rink glass goes to crumbs, with some clumps that hold
## together: most of it drops like a curtain, and only what was hit flies. The
## pieces lie there until the glass is mended. For show only.

const PER_PANE: int = 420
## Share of the pieces that are clumps, and how big crumbs and clumps are.
const CLUMPS: float = 0.13
const CRUMB := Vector2(0.018, 0.05)
const CLUMP := Vector2(0.09, 0.26)
const THICK: float = 0.012
## Further than this from the blow it just falls.
const BLOW: float = 0.75
## The whole pane does not let go at once.
const SLOWEST: float = 0.22
const PANES: int = 3
const GRAVITY: float = 9.8

var _at := PackedVector3Array()
var _go := PackedVector3Array()
var _turn: Array[Basis] = []
var _spin := PackedVector3Array()
var _moving := PackedByteArray()
## How long each piece still hangs in the frame.
var _wait := PackedFloat32Array()
var _next: int = 0
var _rink: RinkSpec
var _awake: bool = false


func build(rink: RinkSpec) -> void:
	_rink = rink
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _piece()
	many.instance_count = PER_PANE * PANES
	multimesh = many
	var paint: StandardMaterial3D = Materials.flat(Color(0.80, 0.93, 0.96, 0.55), 0.08)
	paint.metallic_specular = 0.9
	paint.emission_enabled = true
	paint.emission = Color(0.25, 0.32, 0.35)
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var count: int = many.instance_count
	_at.resize(count)
	_go.resize(count)
	_spin.resize(count)
	_moving.resize(count)
	_wait.resize(count)
	_turn.resize(count)
	custom_aabb = AABB(Vector3(-20, -1, -35), Vector3(40, 12, 70))
	clear()


## An uneven lump with five corners and a real edge, so that it catches the light.
static func _piece() -> Mesh:
	var rim: Array[Vector2] = [Vector2(-0.5, -0.30), Vector2(0.05, -0.5), Vector2(0.5, -0.12), Vector2(0.28, 0.42), Vector2(-0.30, 0.5)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: float in [0.5, -0.5]:
		tool.set_normal(Vector3(0, 0, face * 2.0))
		for i: int in range(1, rim.size() - 1):
			for p: Vector2 in [rim[0], rim[i], rim[i + 1]]:
				tool.add_vertex(Vector3(p.x, p.y, face))
	for i: int in rim.size():
		var a: Vector2 = rim[i]
		var b: Vector2 = rim[(i + 1) % rim.size()]
		tool.set_normal(Vector3((b - a).y, -(b - a).x, 0).normalized())
		for p: Vector3 in [Vector3(a.x, a.y, 0.5), Vector3(b.x, b.y, 0.5), Vector3(b.x, b.y, -0.5), Vector3(a.x, a.y, 0.5), Vector3(b.x, b.y, -0.5), Vector3(a.x, a.y, -0.5)]:
			tool.add_vertex(p)
	return tool.commit()


## At is on the glass, and speed how hard it was hit.
func burst(at: Vector3, wide: float, speed: float) -> void:
	var out: Vector2 = _rink.boards_normal(Vector2(at.x, at.z) * 0.999)
	var side := Vector3(-out.y, 0, out.x)
	var away := Vector3(out.x, 0, out.y)
	var push: float = clampf(speed * 0.25, 1.2, 5.0)
	for i: int in PER_PANE:
		var k: int = _next
		_next = (_next + 1) % _at.size()
		var u: float = randf_range(-0.5, 0.5) * wide
		var up: float = randf() * _rink.glass_height
		_at[k] = Vector3(at.x, _rink.board_height + up, at.z) + side * u + away * 0.09
		var from_middle := Vector3(_at[k].x - at.x, _at[k].y - at.y, _at[k].z - at.z)
		var hard: float = exp(-pow(from_middle.length() / BLOW, 2.0))
		# What he went through goes out with him. The rest crumbles down on both sides.
		var way: float = 1.0 if randf() < 0.45 + 0.4 * hard else -0.7
		_go[k] = away * way * (randf_range(0.1, 0.5) + randf_range(0.3, 1.0) * push * hard) \
				+ from_middle * randf_range(0.6, 2.6) * hard + side * randf_range(-0.25, 0.25) + Vector3.UP * randf_range(0.0, 1.8) * hard
		_wait[k] = randf() * SLOWEST * (1.0 - hard)
		var clump: bool = randf() < CLUMPS
		var size: float = randf_range(CLUMP.x, CLUMP.y) if clump else randf_range(CRUMB.x, CRUMB.y)
		var turn: float = (3.5 if clump else 14.0) * (0.3 + 0.7 * hard)
		_spin[k] = Vector3(randf_range(-turn, turn), randf_range(-turn, turn), randf_range(-turn, turn))
		# Every piece a different shape. It starts in the plane of the pane.
		var flat: Basis = Basis(side, Vector3.UP, -away) * Basis(Vector3.BACK, randf() * TAU)
		_turn[k] = flat * Basis.from_scale(Vector3(size, size * randf_range(0.45, 1.0), THICK))
		_moving[k] = 1
	_awake = true


func clear() -> void:
	_awake = false
	_moving.fill(0)
	for i: int in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


func advance(dt: float) -> void:
	if not _awake:
		return
	_awake = false
	for i: int in _at.size():
		if _moving[i] == 0:
			continue
		_awake = true
		_wait[i] -= dt
		if _wait[i] > 0.0:
			multimesh.set_instance_transform(i, Transform3D(_turn[i], _at[i]))
			continue
		_go[i].y -= GRAVITY * dt
		_at[i] += _go[i] * dt
		var past: float = _rink.boards_distance(Vector2(_at[i].x, _at[i].z))
		var ground: float = 0.02 if past < 0.0 else _rink.board_height + 0.03 if past < 0.2 else Ragdoll.FLOOR
		if _at[i].y < ground:
			_at[i].y = ground
			_go[i] = Vector3(_go[i].x * 0.6, absf(_go[i].y) * 0.25, _go[i].z * 0.6)
			_spin[i] *= 0.5
			if _go[i].length() < 0.35:
				# Flat on the ice.
				_moving[i] = 0
				var size: Vector3 = _turn[i].get_scale()
				_turn[i] = Basis(Quaternion(Vector3.UP, randf() * TAU) * Quaternion(Vector3.RIGHT, -PI * 0.5)) * Basis.from_scale(size)
		else:
			_turn[i] = Basis.from_euler(_spin[i] * dt) * _turn[i]
		multimesh.set_instance_transform(i, Transform3D(_turn[i], _at[i]))
