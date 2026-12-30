class_name PowerGlow
extends Node3D
## What a powerup looks like on the man who has it: sparks that stay behind him, a light, and a
## glowing patch of ice. Blinks when it is about to run out.

const COLOURS: Array[Color] = [Color.BLACK, Color(1.0, 0.30, 0.04), Color(0.10, 0.62, 1.0), Color(1.0, 0.78, 0.10), Color(0.30, 0.95, 0.25), Color(0.85, 0.30, 1.0)]
const SPARKS: int = 150
## Seconds before the end that it starts to blink, and how quickly.
const BLINKS_FROM: float = 2.0
const BLINK: float = 16.0
const LIGHT: float = 2.6

var _light: OmniLight3D
var _patch: MeshInstance3D
var _paint: StandardMaterial3D
var _sparks: GPUParticles3D
var _spark_paint: StandardMaterial3D
var _kind: int = 0


func _init() -> void:
	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 1.2, 0.0)
	_light.omni_range = 4.5
	_light.shadow_enabled = false
	add_child(_light)
	var flat := PlaneMesh.new()
	flat.size = Vector2(3.0, 3.0)
	_paint = Materials.marker(Color.WHITE)
	_paint.albedo_texture = _soft()
	_patch = Materials.add(self, flat, _paint, Vector3(0, 0.014, 0))
	_patch.layers = IceMirror.FLAT_LAYER
	_patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spark := QuadMesh.new()
	spark.size = Vector2(0.16, 0.16)
	_spark_paint = Materials.marker(Color.WHITE)
	_spark_paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_spark_paint.albedo_texture = _soft()
	spark.material = _spark_paint
	var process := ParticleProcessMaterial.new()
	process.gravity = Vector3(0, 1.2, 0)
	process.direction = Vector3.UP
	process.spread = 40.0
	process.initial_velocity_min = 0.2
	process.initial_velocity_max = 1.1
	process.scale_min = 0.5
	process.scale_max = 1.7
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(0.35, 0.8, 0.35)
	_sparks = GPUParticles3D.new()
	_sparks.amount = SPARKS
	_sparks.lifetime = 0.7
	_sparks.local_coords = false
	_sparks.process_material = process
	_sparks.draw_pass_1 = spark
	_sparks.position = Vector3(0.0, 0.9, 0.0)
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sparks)
	show_power(0, 0.0)


func show_power(kind: int, left: float) -> void:
	visible = kind != 0
	_sparks.emitting = visible
	if not visible:
		_kind = 0
		return
	if kind != _kind:
		_kind = kind
		_light.light_color = COLOURS[kind]
		_spark_paint.albedo_color = COLOURS[kind]
	var bright: float = 1.0 if left > BLINKS_FROM else 0.55 + 0.45 * sin(left * BLINK)
	_light.light_energy = LIGHT * bright
	_paint.albedo_color = Color(COLOURS[kind], 0.75 * bright)


static func _soft() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var made := GradientTexture2D.new()
	made.gradient = fade
	made.fill = GradientTexture2D.FILL_RADIAL
	made.fill_from = Vector2(0.5, 0.5)
	made.fill_to = Vector2(1.0, 0.5)
	made.width = 64
	made.height = 64
	return made
