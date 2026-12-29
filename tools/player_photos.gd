extends Node
## Photographs players inside the real arena for the menu pictures, with whatever
## jerseys, crests and gear they wear now. Run it again when any of that changes:
## godot --path . --windowed --resolution 640x360 res://tools/player_photos.tscn
## Name shots after "--" (lineup, faceoff, helmet, low, hero, stage, solo, stands) to
## do only those. The rink is in tools/menu_photos.gd, the big hits in tools/slider_photos.gd.

const OUT := "res://assets/menu/"
const BIG := Vector2i(1920, 1080)
## Menu picture: the shot it is cut from, its size, where its top left corner is and
## how much of the shot's height it keeps.
const CUTS: Dictionary[String, Array] = {
	"play": ["stage_0", Vector2i(1160, 1000), Vector2(0.348, 0.015), 0.985],
	"sound": ["stage_0", BIG, Vector2(0.0, 0.015), 0.985],
	"practice": ["stage_1", Vector2i(296, 486), Vector2(0.35, 0.13), 0.85],
	"versus": ["stage_1", BIG, Vector2.ZERO, 1.0],
	"host": ["solo_0", Vector2i(1056, 809), Vector2(0.2, 0.1), 0.9],
	"offside": ["solo_0", BIG, Vector2(0.0, 0.15), 0.8],
	"join": ["solo_1", Vector2i(691, 809), Vector2(0.27, 0.1), 0.9],
	"icing": ["chase", BIG, Vector2(0.08, 0.2), 0.7],
	"crowd": ["stands", BIG, Vector2(0.0, 0.05), 0.9],
	"level": ["low", BIG, Vector2(0.03, 0.03), 0.94],
	"tutorial": ["low", Vector2i(296, 486), Vector2(0.53, 0.1), 0.9],
	"graphics": ["helmet_0", BIG, Vector2.ZERO, 1.0],
	"settings": ["helmet_1", Vector2i(296, 486), Vector2(0.50, 0.2), 0.8],
	"screen": ["hero_wide", BIG, Vector2.ZERO, 1.0],
	"players": ["lineup_0", BIG, Vector2(0.019, 0.15), 0.697],
	"controls": ["lineup_1", BIG, Vector2(0.019, 0.15), 0.697],
	"online": ["faceoff", Vector2i(934, 485), Vector2(0.13, 0.22), 0.68],
	"periods": ["faceoff", BIG, Vector2(0.003, 0.2), 0.72],
}

var _main: Main
var _port: SubViewport
var _eye: Camera3D
var _env: Environment
var _lights: Array[Node] = []
var _t: SimTuning
var _scene := SkaterView.Scene.new()
var _views: Array[SkaterView] = []
var _holder: Node3D
var _only: PackedStringArray
var _ice: ShaderMaterial

func _ready() -> void:
	_only = OS.get_cmdline_user_args()
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	await get_tree().process_frame
	_main.settings.team = 0; _main.settings.foe = 1; _main.settings.away = false; _main.settings.wear = Vector2i(0, 0)
	_main.start(false)
	AudioServer.set_bus_mute(0, true)
	for i: int in 5:
		await get_tree().process_frame
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.hud.visible = false
	_main._players.visible = false
	_main._preview.visible = false
	_main.light.set_quality(2)
	for n: Node in _main.find_children("*", "", true, false):
		if n is Officials or n is GoalieView or n is PuckView:
			(n as Node3D).visible = false
		if n is GPUParticles3D:
			(n as Node3D).visible = false
	_t = load("res://tuning/sim.tres") as SimTuning
	_scene.rink = _main.sim.rink
	_env = _main.light._picture
	_port = SubViewport.new()
	_port.size = Vector2i(2560, 1440)
	_port.world_3d = get_viewport().world_3d
	_port.msaa_3d = Viewport.MSAA_4X
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_port)
	_eye = Camera3D.new()
	_port.add_child(_eye)
	get_viewport().disable_3d = true
	_holder = Node3D.new()
	add_child(_holder)
	_tame()
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	_port.positional_shadow_atlas_size = 4096
	await _take_all()
	get_tree().quit()


func _take_all() -> void:
	for title: String in ["lineup", "faceoff", "helmet", "low", "hero", "stage", "solo", "stands"]:
		if _only.is_empty() or title in _only:
			_clear()
			await call("shot_" + title)


func _tame() -> void:
	for n: Node in _main.find_children("*", "MeshInstance3D", true, false):
		var m: ShaderMaterial = (n as MeshInstance3D).material_override as ShaderMaterial
		if m == null and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).mesh.get_surface_count() > 0:
			m = (n as MeshInstance3D).get_active_material(0) as ShaderMaterial
		if m == null or m.shader == null:
			continue
		if m.shader.resource_path.ends_with("ice.gdshader"):
			_ice = m
			var sh := Shader.new()
			var c: String = m.shader.code
			c = c.replace("uniform vec2 half_size;", "uniform vec2 half_size;\nuniform float mirror = 0.1;")
			c = c.replace("	EMISSION = glow;", "	EMISSION = glow * mirror;")
			sh.code = c
			m.shader = sh


func _clear() -> void:
	for n: Node in _lights:
		n.queue_free()
	_lights.clear()
	for n: Node in _holder.get_children():
		n.free()
	_views.clear()
	_mood(0.05, 0.03)


func _mood(lamps: float, ambient: float, fog: float = 0.012) -> void:
	var base: Array[float] = [0.62, 0.24, 0.24]
	for i: int in 3:
		_main.light._lamps[i].light_energy = base[i] * lamps
	for n: Node in _main.light.get_children():
		if n is DirectionalLight3D and n not in _main.light._lamps:
			(n as DirectionalLight3D).light_energy = 0.55 * lamps
	_env.ambient_light_energy = ambient
	_env.volumetric_fog_enabled = fog > 0.0
	_env.volumetric_fog_density = fog
	_env.volumetric_fog_albedo = Color(0.8, 0.9, 1.0)
	_env.volumetric_fog_length = 60.0
	_env.volumetric_fog_ambient_inject = 0.0
	_env.glow_intensity = 0.4
	_env.glow_hdr_threshold = 1.3
	_env.adjustment_saturation = 1.05
	_env.adjustment_contrast = 1.18
	_env.ssr_enabled = true


func _spot(from: Vector3, at: Vector3, energy: float, colour: Color, wide: float = 25.0, shadow: bool = true) -> SpotLight3D:
	var l := SpotLight3D.new()
	add_child(l)
	l.look_at_from_position(from, at, Vector3.UP if absf((at - from).normalized().y) < 0.98 else Vector3.RIGHT)
	l.light_energy = energy
	l.light_color = colour
	l.spot_range = 60.0
	l.spot_angle = wide
	l.spot_attenuation = 0.6
	l.spot_angle_attenuation = 0.8
	l.shadow_enabled = shadow
	l.light_size = 0.1
	l.light_volumetric_fog_energy = 1.2
	_lights.append(l)
	return l


func _man(team: int, man: int, at: Vector2, face: float, how: Dictionary = {}) -> SkaterView:
	var view: SkaterView = SkaterView.stand_in(_holder)
	view.build((how["kit"] if how.has("kit") else League.club(team)) as TeamData, man, how.get("id", man))
	var s := SkaterState.new()
	s.man = man
	s.id = 100
	s.left = how.get("left", man in League.club(team).lefties)
	s.facing = PI * 0.5 - deg_to_rad(face)
	s.pos = at
	s.vel = s.facing_dir() * float(how.get("speed", 0.0))
	s.sprinting = how.get("sprint", false)
	s.stopping = how.get("stop", false)
	s.stick_angle = how.get("stick", 0.0)
	s.windup = how.get("windup", 0.0)
	var look: Vector2 = at + s.facing_dir() * 6.0
	_scene.puck = how.get("puck", Vector3(look.x, 0.0, look.y))
	_scene.carrier = -1
	for i: int in int(how.get("frames", 90)):
		view.show_state(s, s, 1.0, _t, 1.0 / 60.0, _scene)
	if how.has("move"):
		view.play(how["move"], s.facing, s.facing_dir())
		for i: int in int(how.get("at", 6)):
			view.show_state(s, s, 1.0, _t, 1.0 / 60.0, _scene)
	_views.append(view)
	return view


func _shoot(title: String, from: Vector3, at: Vector3, fov: float, focus: float = 0.0, blur: float = 0.08, roll: float = 0.0) -> void:
	_eye.look_at_from_position(from, at)
	_eye.rotate_object_local(Vector3.BACK, deg_to_rad(roll))
	_eye.fov = fov
	_eye.near = 0.03
	var lens := CameraAttributesPractical.new()
	if focus > 0.0:
		lens.dof_blur_far_enabled = true
		lens.dof_blur_far_distance = focus + 0.4
		lens.dof_blur_far_transition = focus * 0.9
		lens.dof_blur_near_enabled = true
		lens.dof_blur_near_distance = maxf(focus - 0.5, 0.05)
		lens.dof_blur_near_transition = focus * 0.35
		lens.dof_blur_amount = blur
	_eye.attributes = lens
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_HIGH, true)
	for f: int in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot: Image = _port.get_texture().get_image()
	for file: String in CUTS:
		if CUTS[file][0] != title:
			continue
		var size: Vector2i = CUTS[file][1]
		var corner: Vector2 = CUTS[file][2] * Vector2(shot.get_size())
		var tall: float = CUTS[file][3] * shot.get_height()
		var piece: Image = shot.get_region(Rect2i(Vector2i(corner), Vector2i(roundi(tall * size.x / size.y), roundi(tall))))
		piece.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		piece.save_jpg(OUT + file + ".jpg", 0.9)
		print(file)


const COLD := Color(0.62, 0.80, 1.0)
const WARM := Color(1.0, 0.86, 0.68)


func shot_lineup() -> void:
	for team: int in 2:
		_clear()
		_mood(0.03, 0.025, 0.018)
		for i: int in 5:
			var x: float = (i - 2) * 1.35
			_man(team, i, Vector2(x, absf(i - 2) * -0.25), 0.0, {"id": [4, 1, 2, 3, 0][i]})
			_spot(Vector3(x, 9, -5), Vector3(x, 1, 0), 14, COLD, 9)
		_spot(Vector3(-5, 5, 9), Vector3(0, 1, 0), 5, WARM, 26)
		await _shoot("lineup_%d" % team, Vector3(0, 1.0, 9.5), Vector3(0, 0.95, 0), 27, 9.5, 0.06)


func shot_faceoff() -> void:
	_mood(0.04, 0.02, 0.010)
	_man(0, 1, Vector2(-0.95, 0), 90.0)
	_man(1, 3, Vector2(0.95, 0), -90.0)
	_spot(Vector3(0, 14, -3), Vector3(0, 0, 0), 30, COLD, 14)
	_spot(Vector3(-7, 4, -5), Vector3(-0.8, 1, 0), 16, Color(0.35, 0.65, 1.0), 14)
	_spot(Vector3(7, 4, -5), Vector3(0.8, 1, 0), 18, Color(1.0, 0.25, 0.22), 14)
	await _shoot("faceoff", Vector3(0, 0.45, 4.6), Vector3(0, 0.95, 0), 32, 4.6, 0.10)


func shot_helmet() -> void:
	_mood(0.03, 0.02, 0.02)
	_man(0, 3, Vector2(0, 0), 90.0, {"id": 3})
	_man(1, 3, Vector2(8, 0), 90.0, {"id": 4})
	for x: float in [0.0, 8.0]:
		_spot(Vector3(x + 3, 3.4, -3), Vector3(x, 1.5, 0), 11, COLD, 16)
		_spot(Vector3(x + 1.4, 2.2, 3), Vector3(x, 1.5, 0), 1.6, WARM, 16)
	await _shoot("helmet_0", Vector3(0.35, 1.45, 1.5), Vector3(0.05, 1.42, 0), 30, 1.5, 0.12)
	await _shoot("helmet_1", Vector3(8.35, 1.45, 1.5), Vector3(8.05, 1.42, 0), 30, 1.5, 0.12)


func shot_low() -> void:
	_mood(0.05, 0.03, 0.008)
	_man(1, 2, Vector2(0.5, 0), 20.0, {"speed": 9.0, "sprint": true, "frames": 97})
	_spot(Vector3(-5, 7, -7), Vector3(0.5, 0.8, 0), 26, COLD, 16)
	_spot(Vector3(7, 6, -5), Vector3(0.5, 0.8, 0), 22, Color(1.0, 0.35, 0.28), 16)
	_spot(Vector3(3, 2.4, 6), Vector3(0.5, 0.9, 0), 3.5, WARM, 14)
	await _shoot("low", Vector3(-0.6, 0.12, 3.2), Vector3(-0.35, 0.95, 0), 46, 3.3, 0.10, -4)


func shot_hero() -> void:
	# From behind, alone at centre under one light, the building dark.
	_mood(0.03, 0.015, 0.009)
	_man(0, 0, Vector2(1.6, 0), 180.0, {"speed": 0.0})
	_spot(Vector3(-1, 13, -9), Vector3(1.6, 1.0, 0), 34, COLD, 16)
	_spot(Vector3(9, 9, -8), Vector3(1.6, 1.0, 0), 16, COLD, 14)
	_spot(Vector3(-6, 5, 8), Vector3(1.6, 1.0, 0), 3, WARM, 14)
	await _shoot("hero_wide", Vector3(-1.0, 0.35, 8.0), Vector3(-0.6, 1.5, 0), 42, 8.2, 0.05)


func _bright() -> void:
	_mood(1.5, 0.34, 0.0)
	_ice.set_shader_parameter("mirror", 0.3)


func shot_stage() -> void:
	_bright()
	_man(0, 1, Vector2(0.4, 4.0), -25.0, {"windup": 0.9, "speed": 3.0})
	_man(1, 3, Vector2(-1.9, 2.0), 20.0, {"speed": 6.0, "frames": 80})
	await _shoot("stage_0", Vector3(-0.6, 0.35, 8.2), Vector3(-0.35, 0.95, 4.0), 33, 4.3, 0.10, 4.0)
	_clear()
	_bright()
	_man(1, 1, Vector2(0.2, 4.0), 30.0, {"speed": 7.0, "move": &"wrist", "at": 5})
	_man(0, 2, Vector2(2.3, 1.6), -15.0, {"speed": 6.0, "frames": 97})
	await _shoot("stage_1", Vector3(0.3, 0.35, 8.2), Vector3(0.45, 0.95, 4.0), 32, 4.3, 0.10, -4.0)


func shot_solo() -> void:
	for team: int in 2:
		_clear()
		_bright()
		_man(team, 0 if team == 0 else 1, Vector2(0.4, 4.0), 35.0 if team == 0 else -30.0, {"speed": 8.0, "sprint": true, "frames": 97 + team * 12})
		await _shoot("solo_%d" % team, Vector3(0.2, 0.35, 8.2), Vector3(0.3, 0.95, 4.0), 30, 4.3, 0.12, 4.0)


func shot_stands() -> void:
	_bright()
	await _shoot("stands", Vector3(3.0, 0.5, 12.0), Vector3(-4.0, 3.2, -8.0), 34, 6.0, 0.05, -4.0)
	_man(1, 2, Vector2(1.6, -14.0), 180.0, {"speed": 8.0, "sprint": true, "frames": 90})
	await _shoot("chase", Vector3(-0.5, 0.45, 8.2), Vector3(0.0, 1.3, -10.0), 30, 9.0, 0.06, 3.0)
