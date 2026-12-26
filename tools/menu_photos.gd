extends Node
## Photographs a man from every team in each of its three jerseys, for
## the team select. Run it again when a kit or crest changes, or a team is added:
## godot --path . --windowed --resolution 640x360 res://tools/menu_photos.tscn
## Name teams after "--" to do only those.

const OUT := "res://assets/menu/"
const SIZE := Vector2i(1920, 1080)
const COLD := Color(0.62, 0.80, 1.0)
const WARM := Color(1.0, 0.86, 0.68)
## The light on each team, in the order of League.CLUBS.
const GLOW: Array[Color] = [
	Color(0.35, 0.62, 1.0), Color(1.0, 0.28, 0.25), Color(1.0, 0.50, 0.16), Color(0.30, 0.85, 0.50),
	Color(1.0, 0.80, 0.25), Color(0.66, 0.42, 1.0), Color(0.20, 0.90, 0.88), Color(0.80, 0.86, 0.95)]

var _main: Main
var _port: SubViewport
var _stage: Node3D
var _scene := SkaterView.Scene.new()


func _ready() -> void:
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	await get_tree().process_frame
	_main.settings.team = 0
	_main.settings.foe = 1
	_main.settings.away = false
	_main.start(false)
	AudioServer.set_bus_mute(0, true)
	for i: int in 5:
		await get_tree().process_frame
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.hud.visible = false
	_main._players.visible = false
	_main._aim_marker.layers = 0
	_main.light.set_quality(2)
	for node: Node in _main.find_children("*", "Node3D", true, false):
		if node is Officials or node is GoalieView or node is PuckView or node is GPUParticles3D:
			(node as Node3D).visible = false
	_scene.rink = _main.sim.rink
	_scene.carrier = PuckState.NOBODY
	_build_camera()
	_dim_the_arena()
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for which: int in League.size():
		var file: String = League.CLUBS[which].get_file().get_basename()
		if only.is_empty() or file in only:
			for wear: int in League.Wear.size():
				await _photograph(League.dressed(which, wear as League.Wear), which, file + ["", "_away", "_special"][wear])
	get_tree().quit()


func _build_camera() -> void:
	_port = SubViewport.new()
	_port.size = SIZE
	_port.world_3d = get_viewport().world_3d
	_port.msaa_3d = Viewport.MSAA_4X
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_port.positional_shadow_atlas_size = 4096
	add_child(_port)
	get_viewport().disable_3d = true
	var eye := Camera3D.new()
	_port.add_child(eye)
	eye.look_at_from_position(Vector3(0, 0.75, 4.9), Vector3(0, 0.95, 0))
	eye.fov = 35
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


## The same team on both sides: the menu shows the left half of one picture and
## the right half of another.
func _photograph(kit: TeamData, which: int, file: String) -> void:
	if _stage != null:
		_stage.free()
	_stage = Node3D.new()
	add_child(_stage)
	for side: float in [-1.0, 1.0]:
		_stand(kit, 1 if side < 0.0 else 3, Vector2(side * 1.75, 0.4), side * -38.0, side > 0.0, which)
		_spot(Vector3(side * 8, 6, 5), Vector3(side * 1.75, 1.2, 0.4), 11, GLOW[which], 13)
		_spot(Vector3(side * 3, 8, -7), Vector3(side * 1.75, 1.2, 0.4), 16, COLD, 12)
	_spot(Vector3(0, 4, 9), Vector3(0, 1, 0), 4.5, WARM, 22)
	for i: int in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_port.get_texture().get_image().save_jpg(OUT + file + ".jpg", 0.9)
	print(file)


## Turned this many degrees from the camera.
func _stand(kit: TeamData, man: int, at: Vector2, turn: float, left: bool, face: int) -> void:
	var view: SkaterView = SkaterView.stand_in(_stage)
	view.build(kit, man, face)
	var s := SkaterState.new()
	s.man = man
	s.id = 100
	s.left = left
	s.facing = PI * 0.5 - deg_to_rad(turn)
	s.pos = at
	var look: Vector2 = at + s.facing_dir() * 6.0
	_scene.puck = Vector3(look.x, 0.0, look.y)
	for i: int in 90:
		view.show_state(s, s, 1.0, _main.sim.tuning, MatchSim.DT, _scene)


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
