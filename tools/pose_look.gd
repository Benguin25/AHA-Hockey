extends SceneTree
## One man in the middle of each move, seen from in front and from the side, without
## the arena, so that hands, elbows, sticks and skates can be judged up close.
## Run: godot --path . --windowed --resolution 640x360 -s res://tools/pose_look.gd -- [shots|hits|skating] [left]

const CELL := Vector2i(300, 330)

## name, then what he is doing: wind-up, move and seconds into it, speed, with the puck.
const SHEETS: Dictionary[String, Array] = {
	"shots": [{"windup": 0.12}, {"windup": 0.3}, {"windup": 0.9}, {"move": &"slap", "at": 0.03}, {"move": &"slap", "at": 0.07}, {"move": &"slap", "at": 0.11}, {"move": &"slap", "at": 0.15}, {"move": &"slap", "at": 0.30},
		{"move": &"wrist", "at": 0.03}, {"move": &"wrist", "at": 0.12}, {"move": &"wrist", "at": 0.25}, {"move": &"wrist", "at": 0.45}, {"move": &"pass", "at": 0.05}, {"move": &"pass", "at": 0.15}, {"move": &"saucer", "at": 0.15}, {"move": &"receive", "at": 0.1}],
	"hits": [{"check": 0.2}, {"move": &"hit", "at": 0.03}, {"move": &"hit", "at": 0.12}, {"move": &"hit", "at": 0.25}, {"move": &"hit", "at": 0.45}, {"move": &"hit", "at": 0.7}, {"move": &"cross", "at": 0.05}, {"move": &"cross", "at": 0.15},
		{"move": &"slash", "at": 0.07}, {"move": &"slash", "at": 0.2}, {"move": &"lift", "at": 0.15}, {"poke": 0.1}, {"move": &"stagger", "at": 0.1}, {"move": &"stagger", "at": 0.2}, {"move": &"stagger", "at": 0.35}, {"move": &"stagger", "at": 0.5}],
	"climb": [{"past": 0.45}, {"past": 0.36}, {"past": 0.28}, {"past": 0.20}, {"past": 0.12}, {"past": 0.04}, {"past": -0.04}, {"past": -0.10}, {"past": -0.16}, {"past": -0.22}, {"past": -0.28}, {"past": -0.34}],
	"skating": [{"speed": 0.0}, {"speed": 0.0, "puck": true}, {"speed": 5.0, "frames": 90}, {"speed": 5.0, "frames": 100}, {"speed": 5.0, "frames": 110}, {"speed": 9.0, "puck": true, "frames": 90}, {"speed": 9.0, "puck": true, "frames": 105}, {"speed": 9.0, "sprint": true, "frames": 92},
		{"speed": 9.0, "sprint": true, "frames": 106}, {"speed": -5.0, "back": true, "frames": 90}, {"speed": -5.0, "back": true, "frames": 115}, {"speed": 6.0, "stop": true}, {"speed": 3.0, "stick": 1.0, "puck": true}, {"speed": 3.0, "stick": -1.0, "puck": true}, {"speed": 5.0, "stick": 0.8}, {"speed": 5.0, "stick": -0.8}],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var port := SubViewport.new()
	port.size = CELL * 2
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var place := WorldEnvironment.new()
	place.environment = Environment.new()
	place.environment.background_mode = Environment.BG_COLOR
	place.environment.background_color = Color(0.62, 0.68, 0.74)
	place.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	place.environment.ambient_light_color = Color.WHITE
	place.environment.ambient_light_energy = 0.7
	port.add_child(place)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.shadow_enabled = true
	port.add_child(sun)
	var floor := MeshInstance3D.new()
	floor.mesh = PlaneMesh.new()
	(floor.mesh as PlaneMesh).size = Vector2(60, 60)
	port.add_child(floor)
	var eye := Camera3D.new()
	eye.fov = 26.0
	port.add_child(eye)
	var t: SimTuning = load("res://tuning/sim.tres") as SimTuning
	for title: String in SHEETS:
		if not args.is_empty() and title not in args:
			continue
		var list: Array = SHEETS[title]
		var sheet: Image = Image.create(CELL.x * list.size() / 2, CELL.y * 4, false, Image.FORMAT_RGB8)
		for i: int in list.size():
			var holder := Node3D.new()
			port.add_child(holder)
			var view: SkaterView = _man(holder, list[i], t, args.has("left"))
			for side: int in 2:
				var from: Vector3 = Vector3(1.6, 1.3, -5.0) if side == 0 else Vector3(5.0, 1.3, 0.6)
				if title == "climb":
					from = Vector3(5.0, 1.6, 1.6) if side == 0 else Vector3(0.6, 1.3, 5.0)
				var middle: Vector3 = view.global_position + Vector3(0, 0.95, 0)
				eye.look_at_from_position(middle + from, middle)
				for k: int in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				var picture: Image = port.get_texture().get_image()
				picture.convert(Image.FORMAT_RGB8)
				picture.resize(CELL.x, CELL.y)
				sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % (list.size() / 2) * CELL.x, (i / (list.size() / 2) * 2 + side) * CELL.y))
			holder.free()
		sheet.save_png(ProjectSettings.globalize_path("res://screenshots/pose_%s.png" % title))
		print(title)
	quit()


## He faces -z, as if skating up the ice.
func _man(holder: Node3D, how: Dictionary, t: SimTuning, left: bool) -> SkaterView:
	var view: SkaterView = SkaterView.stand_in(holder)
	view.build(League.club(0), 1, 1)
	var s := SkaterState.new()
	s.id = 0
	s.man = 1
	s.left = left
	s.facing = -PI * 0.5
	var speed: float = how.get("speed", 4.0)
	s.vel = Vector2(0, -speed)
	s.sprinting = how.get("sprint", false)
	s.stopping = how.get("stop", false)
	s.backskating = how.get("back", false)
	s.stick_angle = how.get("stick", 0.0)
	s.windup = how.get("windup", 0.0)
	var scene := SkaterView.Scene.new()
	if how.has("past"):
		s.vel = Vector2.ZERO
		s.place = SkaterState.Place.OVER
	scene.rink = load((load("res://tuning/match.tres") as MatchConfig).rink_file) as RinkSpec
	scene.carrier = 0 if how.get("puck", false) or s.windup > 0.0 else -1
	if how.has("past"):
		# Over the boards at the side, on his way back in.
		s.pos = Vector2(-scene.rink.half_width() - float(how["past"]), 0.0)
		s.facing = 0.0
		var boards := MeshInstance3D.new()
		boards.mesh = BoxMesh.new()
		(boards.mesh as BoxMesh).size = Vector3(0.12, scene.rink.board_height, 3.0)
		holder.add_child(boards)
		boards.position = Vector3(-scene.rink.half_width() - 0.06, scene.rink.board_height * 0.5, 0.0)
	for i: int in int(how.get("frames", 60)):
		s.check_left = how.get("check", 0.0)
		s.poke_left = how.get("poke", 0.0)
		scene.puck = Vector3(s.pos.x, 0.0, s.pos.y) + Vector3(0.3, 0.0, -1.2 if scene.carrier == 0 else -8.0)
		view.show_state(s, s, 1.0, t, 1.0 / 60.0, scene)
	if how.has("move"):
		if how["move"] == &"slap":
			for i: int in 40:
				s.windup = minf(float(i) / 40.0, 0.9) + 0.01
				view.show_state(s, s, 1.0, t, 1.0 / 60.0, scene)
			s.windup = 0.0
		view.play(how["move"], s.facing, s.facing_dir())
		for i: int in int(float(how["at"]) * 60.0) + 1:
			view.show_state(s, s, 1.0, t, 1.0 / 60.0, scene)
	return view
