class_name PondArena
extends ArenaView
## What stands round the pond: the woods, a cabin, lamps on poles with strings of bulbs, and snow
## coming down. No stands and no glass, so everything about those does nothing here.

const TREES: int = 420
## Metres from the bank to the first tree and the last.
const WOODS := Vector2(7.0, 70.0)
const POLES_ALONG: int = 4
const POLE_OUT: float = 2.2
const POLE_HIGH: float = 5.2
const BULB_GAP: float = 1.1
const BULB := Color(1.0, 0.72, 0.34)
const NEEDLES := Color(0.045, 0.10, 0.075)
const FROST := Color(0.72, 0.80, 0.90)
const FLAKES: int = 2600


func build(rink: RinkSpec, home: TeamData, away: TeamData) -> void:
	_rink = rink
	_home = home
	_away = away
	_look = home.rink
	_rng.seed = 23
	_plant()
	_hang_lamps()
	_build_cabin()
	_let_it_snow()


func on_event(_e: SimEvent, _home_team: int) -> void:
	pass


func follow_play(_sim: MatchSim, _dt: float) -> void:
	pass


func show_snow(_snow: BoardSnow) -> void:
	pass


func break_glass(_at: Vector3, _speed: float) -> void:
	pass


func broken_glass() -> PackedFloat32Array:
	return PackedFloat32Array()


func hole() -> Array[Vector3]:
	return []


func leave_broken(_panes: PackedFloat32Array) -> void:
	pass


func mend_glass() -> void:
	pass


## How high the snow lies this far from the ice.
func _ground(out: float) -> float:
	for i: int in range(1, PondRink.BANK.size()):
		if out <= PondRink.BANK[i].x:
			var from: Vector2 = PondRink.BANK[i - 1]
			var to: Vector2 = PondRink.BANK[i]
			return lerpf(from.y, to.y, (out - from.x) / (to.x - from.x)) * _rink.board_height
	return PondRink.BANK[-1].y * _rink.board_height


## A spruce with snow on it: skirts of branches, white where they stick out.
func _spruce() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES: int = 13
	for skirt: int in 5:
		var low: float = 0.10 + skirt * 0.165
		var high: float = low + 0.30 if skirt < 4 else 1.0
		var wide: float = 0.23 * (1.0 - skirt * 0.19)
		for i: int in SIDES:
			var a: float = TAU * i / SIDES + skirt
			var b: float = TAU * (i + 1) / SIDES + skirt
			var middle: float = (a + b) * 0.5
			var tip := Vector3(0.0, high, 0.0)
			var left := Vector3(cos(a) * wide, low, sin(a) * wide)
			var right := Vector3(cos(b) * wide, low, sin(b) * wide)
			var under := Vector3(cos(middle) * wide * 0.72, low + 0.045, sin(middle) * wide * 0.72)
			# Two halves with a fold between them, so every branch has a lit side.
			for part: Array in [[left, tip, under], [under, tip, right]]:
				for v: Vector3 in part:
					tool.set_color(NEEDLES if v == tip else FROST.lerp(NEEDLES, 0.35) if v != under else NEEDLES * 0.6)
					tool.add_vertex(v)
	tool.generate_normals()
	return tool.commit()


func _plant() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 0.95
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _spruce()
	many.instance_count = TREES
	for i: int in TREES:
		# More of them close by, where they are seen.
		var out: float = lerpf(WOODS.x, WOODS.y, pow(_rng.randf(), 1.5))
		var at: Vector2 = _in_woods(_rng.randf(), out)
		var high: float = _rng.randf_range(5.0, 11.0) * lerpf(0.75, 1.25, inverse_lerp(WOODS.x, WOODS.y, out))
		var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(high * _rng.randf_range(0.85, 1.15), high, high))
		many.set_instance_transform(i, Transform3D(turn, Vector3(at.x, _ground(out) - 0.4, at.y)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## A spot a share of the way round, this far outside the ice.
func _in_woods(share: float, out: float) -> Vector2:
	var way := Vector2.from_angle(share * TAU)
	var half := Vector2(_rink.half_width() + out, _rink.half_length() + out)
	# An egg shape that is always at least that far out.
	return Vector2(way.x * half.x, way.y * half.y) * lerpf(1.0, 1.22, absf(way.x * way.y) * 2.0)


func _hang_lamps() -> void:
	var wood: StandardMaterial3D = Materials.flat(Color(0.16, 0.10, 0.06), 0.9)
	var wire: StandardMaterial3D = Materials.flat(Color(0.03, 0.03, 0.03), 0.8)
	var spots: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var tops: Array[Vector3] = []
		for i: int in POLES_ALONG:
			var z: float = lerpf(-1.0, 1.0, i / float(POLES_ALONG - 1)) * (_rink.half_length() - _rink.corner_radius)
			var foot := Vector3((_rink.half_width() + POLE_OUT) * side, 0.0, z)
			Materials.add(self, Materials.cylinder(0.07, POLE_HIGH, 8), wood, foot + Vector3(0, POLE_HIGH * 0.5, 0))
			tops.append(foot + Vector3(0, POLE_HIGH - 0.1, 0))
		for i: int in tops.size() - 1:
			var long: float = tops[i].distance_to(tops[i + 1])
			var many: int = ceili(long / BULB_GAP)
			var last: Vector3 = tops[i]
			for k: int in range(1, many + 1):
				var t: float = float(k) / many
				var at: Vector3 = tops[i].lerp(tops[i + 1], t) - Vector3(0, 4.0 * t * (1.0 - t) * 1.1, 0)
				var bit: MeshInstance3D = Materials.add(self, Materials.cylinder(0.012, 1.0, 4), wire)
				Materials.span(bit, last, at)
				if k < many:
					spots.append(Transform3D(Basis(), at - Vector3(0, 0.09, 0)))
				last = at
	var glow: StandardMaterial3D = Materials.flat(BULB, 0.4)
	glow.emission_enabled = true
	glow.emission = BULB
	glow.emission_energy_multiplier = 5.0
	var ball := SphereMesh.new()
	ball.radius = 0.075
	ball.height = 0.17
	ball.radial_segments = 8
	ball.rings = 5
	var bulbs := MultiMesh.new()
	bulbs.transform_format = MultiMesh.TRANSFORM_3D
	bulbs.mesh = ball
	bulbs.instance_count = spots.size()
	for i: int in spots.size():
		bulbs.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = bulbs
	node.material_override = glow
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Somebody lives here, and has the light on.
func _build_cabin() -> void:
	var house := Node3D.new()
	add_child(house)
	var out: float = 6.5
	house.position = Vector3(_rink.half_width() * -0.55, _ground(out) - 0.1, -_rink.half_length() - out)
	house.rotation.y = 0.18
	var logs: StandardMaterial3D = Materials.flat(Color(0.22, 0.12, 0.065), 0.95)
	for i: int in 9:
		Materials.add(house, Materials.capsule(0.17, 6.6), logs, Vector3(0, 0.17 + i * 0.3, 2.0)).rotation.z = PI * 0.5
	Materials.add(house, Materials.box(Vector3(6.0, 2.8, 4.0)), logs, Vector3(0, 1.4, 0))
	var roof := PrismMesh.new()
	roof.size = Vector3(5.2, 1.7, 7.2)
	var snow: StandardMaterial3D = Materials.flat(Color(0.86, 0.91, 0.98), 0.9)
	Materials.add(house, roof, snow, Vector3(0, 3.55, 0.1)).rotation.y = PI * 0.5
	Materials.add(house, Materials.box(Vector3(0.7, 1.6, 0.7)), Materials.flat(Color(0.25, 0.22, 0.21), 0.9), Vector3(1.8, 4.3, -0.6))
	var warm: StandardMaterial3D = Materials.flat(BULB, 0.5)
	warm.emission_enabled = true
	warm.emission = BULB
	warm.emission_energy_multiplier = 2.4
	var frame: StandardMaterial3D = Materials.flat(Color(0.75, 0.72, 0.66), 0.8)
	for x: float in [-1.8, 1.8]:
		Materials.add(house, Materials.box(Vector3(1.15, 0.95, 0.06)), warm, Vector3(x, 1.65, 2.2))
		Materials.add(house, Materials.box(Vector3(0.06, 0.95, 0.09)), frame, Vector3(x, 1.65, 2.21))
		Materials.add(house, Materials.box(Vector3(1.15, 0.06, 0.09)), frame, Vector3(x, 1.65, 2.21))
	Materials.add(house, Materials.box(Vector3(1.0, 2.0, 0.08)), Materials.flat(Color(0.42, 0.06, 0.05), 0.8), Vector3(0, 1.0, 2.2))


func _let_it_snow() -> void:
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(_rink.half_width() + 14.0, 1.0, _rink.half_length() + 14.0)
	fall.direction = Vector3(0.25, -1.0, 0.1)
	fall.spread = 12.0
	fall.initial_velocity_min = 1.1
	fall.initial_velocity_max = 1.9
	fall.gravity = Vector3.ZERO
	fall.scale_min = 0.6
	fall.scale_max = 1.5
	var flake := QuadMesh.new()
	flake.size = Vector2(0.055, 0.055)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.albedo_color = Color(0.95, 0.97, 1.0, 0.85)
	var round_off := GradientTexture2D.new()
	round_off.width = 32
	round_off.height = 32
	round_off.fill = GradientTexture2D.FILL_RADIAL
	round_off.fill_from = Vector2(0.5, 0.5)
	round_off.fill_to = Vector2(0.5, 0.0)
	var soft := Gradient.new()
	soft.set_color(0, Color.WHITE)
	soft.set_color(1, Color(1, 1, 1, 0))
	round_off.gradient = soft
	paint.albedo_texture = round_off
	# One right in front of the picture would be a big white ball.
	paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	paint.distance_fade_min_distance = 1.0
	paint.distance_fade_max_distance = 3.5
	flake.material = paint
	var snow := GPUParticles3D.new()
	snow.amount = FLAKES
	snow.lifetime = 9.0
	snow.preprocess = 9.0
	snow.process_material = fall
	snow.draw_pass_1 = flake
	snow.position.y = 12.0
	snow.visibility_aabb = AABB(Vector3(-40, -14, -60), Vector3(80, 16, 120))
	add_child(snow)


func let_loose(_chaos: float) -> void:
	pass
