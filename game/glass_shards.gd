class_name GlassShards
extends MultiMeshInstance3D
## Pieces of a broken pane: they fly, bounce, slide and lie there until the glass
## is mended. For show only.

const PER_PANE: int = 170
const PANES: int = 3
const GRAVITY: float = 9.8

var _at := PackedVector3Array()
var _go := PackedVector3Array()
var _turn: Array[Basis] = []
var _spin := PackedVector3Array()
var _moving := PackedByteArray()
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
	_turn.resize(count)
	custom_aabb = AABB(Vector3(-20, -1, -35), Vector3(40, 12, 70))
	clear()


static func _piece() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in [Vector2(-0.5, -0.35), Vector2(0.5, -0.45), Vector2(0.1, 0.6)]:
		tool.set_normal(Vector3.BACK)
		tool.add_vertex(Vector3(p.x, p.y, 0))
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
		# Most of it goes out with him, and enough comes back onto the ice to see.
		var way: float = 1.0 if randf() < 0.55 else -0.6
		_go[k] = away * way * randf_range(0.2, 1.0) * push + from_middle * randf_range(0.5, 2.2) + Vector3.UP * randf_range(-0.5, 1.6)
		_spin[k] = Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14))
		var size: float = randf_range(0.03, 0.10) if randf() < 0.75 else randf_range(0.10, 0.22)
		_turn[k] = Basis(Quaternion.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU))).scaled(Vector3.ONE * size)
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
				var size: float = _turn[i].x.length()
				_turn[i] = Basis(Quaternion(Vector3.UP, randf() * TAU) * Quaternion(Vector3.RIGHT, -PI * 0.5)).scaled(Vector3.ONE * size)
		else:
			_turn[i] = Basis.from_euler(_spin[i] * dt) * _turn[i]
		multimesh.set_instance_transform(i, Transform3D(_turn[i], _at[i]))
