class_name Effects
extends Node3D
## Ice spray, hit bursts and the puck trail. For show only.

const SPRAY_AMOUNT: int = 220
const BURSTS: int = 6
## Turning at least this hard (m/s sideways per second) throws a little snow.
const CARVE_FROM: float = 13.0
const CARVE_FULL: float = 26.0
## The puck leaves a streak from this speed (m/s), at its biggest from the other one.
## x for a slow puck, y for the hardest shot: ticks it lasts, half its width, how solid.
const TRAIL_SPEED := Vector2(15.0, 41.0)
const TRAIL_TICKS := Vector2(9.0, 26.0)
const TRAIL_WIDTH := Vector2(0.09, 0.24)
const TRAIL_SOLID := Vector2(0.45, 0.95)
## Steps in its round end.
const TRAIL_TIP: int = 5

## Where thrown snow stays. Null in a replay, which has shown it all before.
var snow: BoardSnow

var _sprays: Array[GPUParticles3D] = []
var _bursts: Array[GPUParticles3D] = []
var _next_burst: int = 0
var _trail: ImmediateMesh
var _trail_node: MeshInstance3D
var _points := PackedVector3Array()
var _strengths := PackedFloat32Array()


func build(skaters: int) -> void:
	for i: int in skaters:
		var spray: GPUParticles3D = _snow(SPRAY_AMOUNT, 0.5)
		spray.emitting = false
		_sprays.append(spray)
	for i: int in BURSTS:
		var burst: GPUParticles3D = _snow(110, 0.6)
		burst.one_shot = true
		burst.explosiveness = 0.95
		burst.emitting = false
		_bursts.append(burst)
	_trail = ImmediateMesh.new()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/shaders/trail.gdshader") as Shader
	var node: MeshInstance3D = Materials.add(self, _trail, paint)
	_trail_node = node
	node.layers = IceMirror.FLAT_LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _snow(amount: int, life: float) -> GPUParticles3D:
	var flake := QuadMesh.new()
	flake.size = Vector2(0.17, 0.17)
	var paint: StandardMaterial3D = Materials.marker(Color(1, 1, 1, 0.95))
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = _soft_dot()
	flake.material = paint
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(0.93, 0.97, 1.0, 0.75), Color(0.93, 0.97, 1.0, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	var process := ParticleProcessMaterial.new()
	process.gravity = Vector3(0, -7.0, 0)
	process.spread = 24.0
	process.initial_velocity_min = 1.5
	process.initial_velocity_max = 5.5
	process.scale_min = 0.5
	process.scale_max = 1.5
	process.damping_min = 1.0
	process.damping_max = 3.0
	process.color_ramp = ramp
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.16
	var node := GPUParticles3D.new()
	node.amount = amount
	node.lifetime = life
	node.local_coords = false
	node.fixed_fps = 0
	node.process_material = process
	node.draw_pass_1 = flake
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 5, 12))
	add_child(node)
	return node


static func _soft_dot() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var dot := GradientTexture2D.new()
	dot.gradient = fade
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 32
	dot.height = 32
	return dot


## Call once per tick with the state before and after it.
func spray_from(before: SkaterState, now: SkaterState) -> void:
	var node: GPUParticles3D = _sprays[now.id]
	var strength: float = 0.0
	var way: Vector2 = now.vel
	var speed: float = now.vel.length()
	if now.stopping:
		strength = clampf(speed / 7.0, 0.25, 1.0)
	elif speed > 4.0 and now.stun_left == 0.0:
		var sideways: Vector2 = (now.vel - before.vel).slide(now.vel / speed) / MatchSim.DT
		strength = clampf(inverse_lerp(CARVE_FROM, CARVE_FULL, sideways.length()), 0.0, 1.0) * 0.35
		# Snow flies to the outside of the turn.
		way = now.vel * 0.3 - sideways.normalized() * speed
	node.emitting = strength > 0.02
	if not node.emitting:
		return
	if snow != null:
		snow.throw(now.pos, way, strength)
	node.amount_ratio = strength
	node.position = Vector3(now.pos.x, 0.06, now.pos.y)
	var flat: Vector2 = way.normalized()
	var process := node.process_material as ParticleProcessMaterial
	process.direction = Vector3(flat.x, 0.55, flat.y)
	process.initial_velocity_max = 2.5 + speed * 0.45


## A puff of snow at a hit or a hard stop against something.
func burst(at: Vector3, strength: float) -> void:
	if snow != null:
		snow.burst(Vector2(at.x, at.z), strength)
	var node: GPUParticles3D = _bursts[_next_burst]
	_next_burst = (_next_burst + 1) % BURSTS
	node.position = at + Vector3(0, 0.35, 0)
	node.amount_ratio = clampf(strength, 0.2, 1.0)
	var process := node.process_material as ParticleProcessMaterial
	process.direction = Vector3.UP
	process.spread = 80.0
	process.initial_velocity_max = 2.5 + 4.0 * strength
	node.restart()


## Snow in slow motion.
func set_speed(speed: float) -> void:
	for node: GPUParticles3D in _sprays + _bursts:
		node.speed_scale = speed


func show_trail(on: bool) -> void:
	_trail_node.visible = on


## Forget the trail, for when the puck is moved to a new spot.
func clear_trail() -> void:
	_points.clear()
	_strengths.clear()


func track_puck(puck: PuckState, rink: RinkSpec) -> void:
	_points.append(NetView.hold(puck.pos, puck.pos, puck.pos, rink, Vector2.ZERO))
	var free: bool = puck.carrier == PuckState.NOBODY
	# Below 0 there is no streak at all.
	_strengths.append(minf(inverse_lerp(TRAIL_SPEED.x, TRAIL_SPEED.y, puck.vel.length()), 1.0) if free else -1.0)
	if _points.size() > int(TRAIL_TICKS.y) + 1:
		_points.remove_at(0)
		_strengths.remove_at(0)


## Draws a ribbon through the last few puck positions, ending at the puck. It is
## turned to face the camera, so it is as wide from the ice as from above.
func draw_trail(puck_at: Vector3) -> void:
	_trail.clear_surfaces()
	# The newest point is the tick being blended towards: the puck stands in for it.
	var count: int = _points.size()
	var strongest: float = -1.0
	for s: float in _strengths:
		strongest = maxf(strongest, s)
	if count < 3 or strongest < 0.0 or _points[count - 2].distance_to(puck_at) < 0.001:
		return
	var watching: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = watching.global_position if watching != null else puck_at + Vector3.UP * 10.0
	_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in count:
		var at: Vector3 = puck_at if i == count - 1 else _points[i]
		var next: Vector3 = puck_at if i >= count - 2 else _points[i + 1]
		var last: Vector3 = _points[maxi(i - 1, 0)]
		var hot: float = maxf(_strengths[i], 0.0)
		# 1 at the puck, 0 where a streak from a puck this fast has died out.
		var fresh: float = maxf(1.0 - float(count - 1 - i) / lerpf(TRAIL_TICKS.x, TRAIL_TICKS.y, hot), 0.0)
		var side: Vector3 = (next - last).cross(eye - at).normalized() * lerpf(TRAIL_WIDTH.x, TRAIL_WIDTH.y, hot) * sqrt(fresh)
		var solid: float = lerpf(TRAIL_SOLID.x, TRAIL_SOLID.y, hot) * fresh if _strengths[i] >= 0.0 else 0.0
		for s: float in [-1.0, 1.0]:
			_trail.surface_set_color(Color(1, 1, 1, solid))
			_trail.surface_set_uv(Vector2(0.5 + 0.5 * s, hot))
			_trail.surface_add_vertex(at + side * s + Vector3(0, 0.02, 0))
		if i < count - 1:
			continue
		# It ends round, just ahead of the middle of the puck, not square.
		var on: Vector3 = (next - last).normalized() * side.length()
		for k: int in range(1, TRAIL_TIP + 1):
			var turn: float = PI * 0.5 * k / TRAIL_TIP
			for s: float in [-1.0, 1.0]:
				_trail.surface_set_color(Color(1, 1, 1, solid))
				_trail.surface_set_uv(Vector2(0.5 + 0.5 * s, hot))
				_trail.surface_add_vertex(at + on * sin(turn) * 0.6 + side * s * cos(turn) + Vector3(0, 0.02, 0))
	_trail.surface_end()
