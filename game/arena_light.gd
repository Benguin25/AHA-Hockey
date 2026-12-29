class_name ArenaLight
extends Node3D
## Lights and picture settings for the whole arena. Bright on the ice, dim in the
## stands, with several soft shadows under each player like real rink lighting.

const ICE_LAYER: int = 1
const DARK := Color(0.012, 0.014, 0.02)
const DUSK := Color(0.13, 0.19, 0.33)

var _lamps: Array[DirectionalLight3D] = []
## What each lamp has by itself, before the home team's rink leans it a little.
var _plain: Array[Color] = []
var _spill: DirectionalLight3D
var _picture: Environment
## The one in the ice, once there is ice, and whether this graphics level has it.
var mirror: IceMirror
var mirrors: bool = false


## 0 low, 1 medium, 2 high. Low draws fewer pixels and one shadow, medium drops
## the soft shading in corners. Only high has men and boards mirrored in the ice.
func set_quality(level: int) -> void:
	var view: Viewport = get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if level == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = 0.67 if level == 0 else 1.0
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	view.mesh_lod_threshold = [4.0, 2.0, 1.0][level]
	_picture.ssao_enabled = level == 2
	_picture.glow_enabled = level > 0
	mirrors = level == 2
	if is_instance_valid(mirror):
		mirror.turn_on(mirrors)
	for i: int in _lamps.size():
		_lamps[i].shadow_enabled = i == 0 or level > 0
	# Too few samples and the soft edge of a shadow breaks up into dots.
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][level])
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][level], true)


## The light of the home team's own building.
func wear(look: RinkLook) -> void:
	_spill.light_color = look.stand_light
	_spill.light_energy = look.stand_glow
	for i: int in _lamps.size():
		_lamps[i].light_color = _plain[i] * look.lamps


## A winter evening instead of a roof: the last light of the sky, and the lamps round the pond.
func go_outside(on: bool) -> void:
	_picture.background_color = DUSK if on else DARK
	_picture.ambient_light_color = Color(0.62, 0.74, 1.0) if on else Color(0.82, 0.88, 1.0)
	_picture.ambient_light_energy = 0.42 if on else 0.20
	_picture.fog_enabled = on
	_picture.fog_light_color = DUSK
	_picture.fog_density = 0.0085
	_picture.fog_sky_affect = 0.0
	if on:
		for i: int in _lamps.size():
			_lamps[i].light_color = _plain[i] * (Color(1.0, 0.86, 0.68) if i == 0 else Color(0.80, 0.90, 1.0))


func picture() -> Environment:
	return _picture


func _ready() -> void:
	# One light from nearly overhead and two from the sides.
	_lamp(Vector3(-66, 24, 0), 0.62, Color(1.0, 0.985, 0.95), 2.2)
	_lamp(Vector3(-50, 128, 0), 0.24, Color(0.96, 0.98, 1.0), 3.5)
	_lamp(Vector3(-50, -118, 0), 0.24, Color(0.96, 0.98, 1.0), 3.5)
	# The stands get what spills off the ice.
	var spill := DirectionalLight3D.new()
	spill.rotation_degrees = Vector3(-58, 0, 0)
	spill.light_cull_mask = ArenaView.STANDS_LAYER
	add_child(spill)
	_spill = spill
	wear(RinkLook.new())

	var picture := Environment.new()
	_picture = picture
	picture.background_mode = Environment.BG_COLOR
	picture.background_color = DARK
	picture.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	picture.ambient_light_color = Color(0.82, 0.88, 1.0)
	picture.ambient_light_energy = 0.20
	picture.tonemap_mode = Environment.TONE_MAPPER_AGX
	picture.tonemap_exposure = 1.1
	picture.ssao_enabled = true
	picture.ssao_radius = 0.7
	picture.ssao_intensity = 2.2
	picture.glow_enabled = true
	picture.glow_intensity = 0.35
	picture.glow_hdr_threshold = 1.15
	picture.adjustment_enabled = true
	picture.adjustment_contrast = 1.06
	picture.adjustment_saturation = 1.12
	var world := WorldEnvironment.new()
	world.environment = picture
	add_child(world)


func _lamp(turn: Vector3, energy: float, colour: Color, softness: float) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = turn
	lamp.light_energy = energy
	lamp.light_color = colour
	lamp.light_angular_distance = softness
	lamp.light_cull_mask = ICE_LAYER | IceMirror.FLAT_LAYER
	lamp.shadow_enabled = true
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	lamp.directional_shadow_max_distance = 62.0
	lamp.shadow_blur = 1.4
	lamp.shadow_normal_bias = 1.6
	add_child(lamp)
	_lamps.append(lamp)
	_plain.append(colour)
