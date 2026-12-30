extends Node
## Photographs every team's empty rink in its own light, for behind the men on team
## select (game/menu_men.gd). Run it again when the arena changes, or a team is added:
## godot --path . --windowed --resolution 640x360 res://tools/menu_photos.tscn
## Name teams after "--" to do only those. "quick" is for a machine without a graphics card:
## a smaller picture, scaled up, which hardly shows since the rink is out of focus.

const OUT := "res://assets/menu/"
const SIZE := Vector2i(1920, 1080)
const COLD := Color(0.62, 0.80, 1.0)
const WARM := Color(1.0, 0.86, 0.68)

var _main: Main
var _quick: bool = false
var _port: SubViewport
var _stage: Node3D


func _ready() -> void:
	GameSettings.keep_file = true
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	await get_tree().process_frame
	AudioServer.set_bus_mute(0, true)
	var only: PackedStringArray = OS.get_cmdline_user_args()
	_quick = "quick" in only
	if _quick:
		only.remove_at(only.find("quick"))
	_build_camera()
	for which: int in League.size():
		var file: String = League.CLUBS[which].get_file().get_basename()
		if only.is_empty() or file in only:
			await _open_rink(which)
			await _photograph(which, "rink_" + file)
	get_tree().quit()


## The home team's own building, with nobody on the ice.
func _open_rink(which: int) -> void:
	_main.settings.team = which
	_main.settings.foe = (which + 1) % League.size()
	_main.settings.away = false
	_main.process_mode = Node.PROCESS_MODE_INHERIT
	_main.start(false)
	for i: int in 5:
		await get_tree().process_frame
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.hud.visible = false
	_main._players.visible = false
	_main._preview.visible = false
	_main.light.set_quality(2)
	for node: Node in _main.find_children("*", "Node3D", true, false):
		if node is Officials or node is GoalieView or node is PuckView or node is GPUParticles3D:
			(node as Node3D).visible = false
	_dim_the_arena()


func _build_camera() -> void:
	_port = SubViewport.new()
	_port.size = SIZE / 2 if _quick else SIZE
	_port.world_3d = get_viewport().world_3d
	_port.msaa_3d = Viewport.MSAA_DISABLED if _quick else Viewport.MSAA_4X
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_port.positional_shadow_atlas_size = 4096
	add_child(_port)
	get_viewport().disable_3d = true
	var eye := Camera3D.new()
	_port.add_child(eye)
	eye.look_at_from_position(MenuMen.EYE, MenuMen.AIM)
	eye.fov = MenuMen.WIDE
	eye.near = 0.03
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = 5.0
	lens.dof_blur_far_transition = 4.1
	lens.dof_blur_amount = 0.08
	eye.attributes = lens
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_HIGH, true)


func _dim_the_arena() -> void:
	var base: Array[float] = [0.62, 0.24, 0.24]
	for node: Node in _main.light.get_children():
		if node is DirectionalLight3D:
			(node as DirectionalLight3D).light_energy = 0.0165
	for i: int in 3:
		_main.light._lamps[i].light_energy = base[i] * 0.03
	var air: Environment = _main.light._picture
	air.ambient_light_energy = 0.02
	air.volumetric_fog_enabled = true
	air.volumetric_fog_density = 0.008
	air.volumetric_fog_albedo = Color(0.8, 0.9, 1.0)
	air.volumetric_fog_length = 60.0
	air.volumetric_fog_ambient_inject = 0.0
	air.glow_intensity = 0.4
	air.glow_hdr_threshold = 1.3
	air.adjustment_saturation = 1.05
	air.adjustment_contrast = 1.18
	air.ssr_enabled = true
	# The lamps in the ice would glare between the two men.
	for node: Node in _main.find_children("*", "MeshInstance3D", true, false):
		var paint := (node as MeshInstance3D).material_override as ShaderMaterial
		if paint != null and paint.shader.resource_path.ends_with("ice.gdshader"):
			var dull := Shader.new()
			dull.code = paint.shader.code.replace("	EMISSION = glow;", "	EMISSION = glow * 0.1;")
			paint.shader = dull


## The same light on both sides: the menu shows the left half of one picture and
## the right half of another.
func _photograph(which: int, file: String) -> void:
	if _stage != null:
		_stage.free()
	_stage = Node3D.new()
	add_child(_stage)
	for side: float in [-1.0, 1.0]:
		_spot(Vector3(side * 8, 6, 5), Vector3(side * 1.75, 1.2, 0.4), 11, League.club(which).glow_colour, 13)
		_spot(Vector3(side * 3, 8, -7), Vector3(side * 1.75, 1.2, 0.4), 16, COLD, 12)
	_spot(Vector3(0, 4, 9), Vector3(0, 1, 0), 4.5, WARM, 22)
	for i: int in 9 if _quick else 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = _port.get_texture().get_image()
	picture.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	picture.save_jpg(OUT + file + ".jpg", 0.9)
	print(file)


func _spot(from: Vector3, at: Vector3, energy: float, colour: Color, wide: float) -> void:
	var lamp := SpotLight3D.new()
	_stage.add_child(lamp)
	lamp.look_at_from_position(from, at)
	lamp.light_energy = energy
	lamp.light_color = colour
	lamp.spot_range = 60.0
	lamp.spot_angle = wide
	lamp.spot_attenuation = 0.6
	lamp.spot_angle_attenuation = 0.8
	lamp.shadow_enabled = true
	lamp.light_size = 0.1
	lamp.light_volumetric_fog_energy = 1.2
