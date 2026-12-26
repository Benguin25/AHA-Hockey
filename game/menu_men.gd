class_name MenuMen
extends SubViewportContainer
## Two men standing face to face, alive, drawn over a picture of the empty rink.
## They have a world and lights of their own, so the arena can rest meanwhile.

const SIZE := Vector2i(1920, 1080)
const COLD := Color(0.70, 0.84, 1.0)
const WARM := Color(1.0, 0.93, 0.84)
## Where the camera stands and looks, and how wide it sees. The pictures of the
## empty rink are taken from here too (tools/menu_photos.gd).
const EYE := Vector3(0, 1.25, 4.9)
const AIM := Vector3(0, 1.25, 0)
const WIDE: float = 34.0
## The light on each team, in the order of League.CLUBS.
const GLOW: Array[Color] = [
	Color(0.35, 0.62, 1.0), Color(1.0, 0.28, 0.25), Color(1.0, 0.50, 0.16), Color(0.30, 0.85, 0.50),
	Color(1.0, 0.80, 0.25), Color(0.66, 0.42, 1.0), Color(0.20, 0.90, 0.88), Color(0.80, 0.86, 0.95)]
## How far from the middle each man stands, and how far he is turned from you.
const APART: float = 1.78
const TURNED: float = 34.0
## Which man of each team, and whether he shoots left. They mirror each other.
const SPOT: Array[int] = [1, 3]


class Man:
	extends RefCounted
	var view: SkaterView
	var idle: IdlePose
	var holder: Node3D
	var glow: SpotLight3D
	var left: bool


var _men: Array[Man] = []
## What each of them wears: the team and the jersey.
var _worn: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(-1, -1)]
var _port: SubViewport


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = false
	_port = SubViewport.new()
	_port.size = SIZE
	_port.own_world_3d = true
	_port.transparent_bg = true
	_port.msaa_3d = Viewport.MSAA_4X
	_port.positional_shadow_atlas_size = 4096
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_port)
	visible = false
	resized.connect(_fit)
	_fit()
	var eye := Camera3D.new()
	_port.add_child(eye)
	eye.look_at_from_position(EYE, AIM)
	eye.fov = WIDE
	eye.near = 0.05
	_build_air()
	var ice := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(12, 8)
	ice.mesh = sheet
	var clear := ShaderMaterial.new()
	clear.shader = load("res://game/shaders/shadow_only.gdshader") as Shader
	ice.material_override = clear
	_port.add_child(ice)
	for i: int in 2:
		_add_man(i)
	set_process(false)


## Fills the screen whatever its shape, like the picture behind it.
func _fit() -> void:
	var big: float = maxf(size.x / SIZE.x, size.y / SIZE.y)
	pivot_offset = size * 0.5
	scale = Vector2.ONE * big if big > 0.0 else Vector2.ONE


func _build_air() -> void:
	var air := Environment.new()
	air.background_mode = Environment.BG_CLEAR_COLOR
	# Something for helmets and steel to mirror: lamps above, ice below.
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.16, 0.20, 0.30, 0.34, 0.50, 0.56, 1.0])
	ramp.colors = PackedColorArray([Color(0.05, 0.06, 0.09), Color(0.05, 0.06, 0.09), Color(1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0),
		Color(0.05, 0.07, 0.11), Color(0.05, 0.07, 0.11), Color(0.36, 0.42, 0.50), Color(0.50, 0.56, 0.64)])
	var page := GradientTexture2D.new()
	page.gradient = ramp
	page.fill_to = Vector2(0, 1)
	page.width = 64
	page.height = 256
	var wrap := PanoramaSkyMaterial.new()
	wrap.panorama = page
	air.sky = Sky.new()
	air.sky.sky_material = wrap
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.70, 0.80, 1.0)
	air.ambient_light_energy = 0.30
	air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	air.tonemap_mode = Environment.TONE_MAPPER_AGX
	air.tonemap_exposure = 1.1
	air.ssao_enabled = true
	air.ssao_radius = 0.5
	air.ssao_intensity = 2.5
	air.adjustment_enabled = true
	air.adjustment_contrast = 1.10
	air.adjustment_saturation = 1.08
	var world := WorldEnvironment.new()
	world.environment = air
	_port.add_child(world)


func _add_man(i: int) -> void:
	var side: float = -1.0 if i == 0 else 1.0
	var man := Man.new()
	man.left = i == 1
	man.idle = IdlePose.new(i + 1)
	man.idle.home = Vector2(side * 0.16, 0.0)
	man.holder = Node3D.new()
	man.holder.position = Vector3(side * APART, 0, 0.2)
	# A man faces -z. You are at +z.
	man.holder.rotation_degrees.y = 180.0 - side * TURNED
	_port.add_child(man.holder)
	man.view = SkaterView.stand_in(man.holder)
	man.view.build(League.club(i), SPOT[i], i)
	_men.append(man)
	var spot := Vector3(side * APART, 1.1, 0.2)
	# A big soft lamp from the front, a small one opposite, and one behind for the edge.
	_lamp(Vector3(side * -1.6, 4.4, 4.2), spot, 8.0, WARM, 24, 0.4)
	_lamp(Vector3(side * 6.0, 2.2, 2.4), spot, 2.2, COLD, 24, 0.6)
	man.glow = _lamp(Vector3(side * 4.4, 4.2, -4.0), spot, 9.0, COLD, 20, 0.25)


func _lamp(from: Vector3, at: Vector3, energy: float, colour: Color, wide: float, big: float) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	_port.add_child(lamp)
	lamp.look_at_from_position(from, at)
	lamp.light_energy = energy
	lamp.light_color = colour
	lamp.spot_range = 20.0
	lamp.spot_angle = wide
	lamp.spot_attenuation = 0.7
	lamp.spot_angle_attenuation = 0.7
	lamp.light_size = big
	# The soft light from the side only fills in, so its shadow would never be missed.
	lamp.shadow_enabled = energy > 3.0
	lamp.shadow_blur = 1.6
	# The sky already shines on helmets. A lamp too would draw a white bar on the visor.
	lamp.light_specular = 0.0 if energy < 9.0 else 0.4
	return lamp


## Side 0 is the left man.
func dress(side: int, which: int, wear: League.Wear) -> void:
	if _worn[side] == Vector2i(which, wear):
		return
	_worn[side] = Vector2i(which, wear)
	var kit: TeamData = League.dressed(which, wear)
	var who: int = posmod(which + side * 3, PlayerRig.TONES.size())
	if who == _men[1 - side].view.face():
		who += 1
	_men[side].view.dress(kit, SPOT[side], who)
	_men[side].glow.light_color = GLOW[which].lerp(COLD, 0.35)


## The screens take turns with the same two men.
func sit(slot: Control) -> void:
	if get_parent() != slot:
		reparent(slot, false)
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Live while a screen shows them, and nothing at all otherwise.
func open() -> void:
	visible = true
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	set_process(true)
	_process(0.0)


func close() -> void:
	visible = false
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	set_process(false)


func _process(dt: float) -> void:
	for man: Man in _men:
		man.view.stand_idle(man.idle, man.left, minf(dt, 0.05))


## A small move from the man whose jersey just changed.
func stir(side: int) -> void:
	if _men[side].idle.act == IdlePose.Act.NONE:
		_men[side].idle.start(IdlePose.Act.SHOULDERS)
