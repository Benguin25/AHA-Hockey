extends "res://tools/capture.gd"
## Film strips of the biggest moments, set up by hand and played tick by tick in
## the real game. Run: godot --path . --windowed --resolution 800x450 res://tools/smash_look.tscn
## Add "-- open_ice bench" to make only some of them.

const CELL := Vector2i(480, 400)
const COLUMNS: int = 4

var _eye: Camera3D
var _idle: Array[SkaterInput] = []


func _ready() -> void:
	GameSettings.keep_file = true
	# Drawing is only switched on for the pictures: it is very slow without a graphics card.
	RenderingServer.render_loop_enabled = false
	super._ready()


func _play() -> void:
	print("ready after %d ms" % Time.get_ticks_msec())
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	# Nobody is judging the stands here, and they are most of the drawing.
	_main.light.set_quality(0)
	for node: Node in _main.arena.find_children("*", "MultiMeshInstance3D", true, false):
		(node as Node3D).visible = node is GlassShards
	_eye = Camera3D.new()
	add_child(_eye)
	_eye.fov = 34.0
	_main.hud.visible = false
	for s: SkaterState in _main.sim.skaters:
		_idle.append(SkaterInput.new())
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for shot: Dictionary in _list():
		if only.is_empty() or shot["name"] in only:
			await _strip(shot)
	get_tree().quit()


## name, where the victim stands, how he moves, how the hitter comes, how hard,
## where the camera is from him, ticks between pictures, pictures, tuning.
func _list() -> Array[Dictionary]:
	var wide: float = _main.sim.rink.half_width()
	var far: float = _main.sim.rink.half_length()
	return [
		{"name": "open_ice", "at": Vector2(0, -8), "vel": Vector2(0, -6), "way": Vector2(0.3, 1), "force": 14.0, "eye": Vector3(4.5, 2.0, 3.5), "gap": 10, "count": 16},
		{"name": "from_side", "at": Vector2(0, -8), "vel": Vector2(0, -7), "way": Vector2(1, 0.1), "force": 13.0, "eye": Vector3(1.5, 2.2, -6), "gap": 10, "count": 16},
		{"name": "bench", "at": Vector2(-wide + 1.6, 3.5), "vel": Vector2(0, 2), "way": Vector2(-1, 0.1), "force": 13.0, "eye": Vector3(5.5, 2.8, 3.0), "gap": 13, "count": 16, "over": true},
		{"name": "glass", "at": Vector2(wide - 1.6, -9), "vel": Vector2(0, -2), "way": Vector2(1, -0.1), "force": 13.0, "eye": Vector3(-5.5, 2.6, 3.0), "gap": 13, "count": 16, "over": true},
		{"name": "glass_end", "at": Vector2(5, -far + 1.8), "vel": Vector2(1, 0), "way": Vector2(0.1, -1), "force": 13.0, "eye": Vector3(-3, 2.6, 5.5), "gap": 9, "count": 16, "over": false},
		{"name": "goalie", "shot": true, "eye": Vector3(2.6, 1.8, 5.0), "gap": 7, "count": 16},
		{"name": "save_glove", "shot": true, "puck": Vector3(0.75, 5.0, -30.0) , "from": Vector2(-2.0, 9.0), "eye": Vector3(2.2, 1.4, 4.2), "gap": 3, "count": 12},
		{"name": "save_blocker", "shot": true, "puck": Vector3(-0.75, 5.0, -30.0), "from": Vector2(2.0, 9.0), "eye": Vector3(-2.2, 1.4, 4.2), "gap": 3, "count": 12},
		{"name": "save_low", "shot": true, "puck": Vector3(0.80, 0.0, -30.0), "from": Vector2(0.0, 9.0), "eye": Vector3(1.0, 1.4, 4.6), "gap": 3, "count": 12},
	]


func _tick() -> void:
	if _main._replay.showing:
		_main._process(MatchSim.DT)
		return
	_main._remember()
	_main._step(_idle)
	_main._process(MatchSim.DT)
	_main.benches._process(MatchSim.DT)
	for particles: Node in _main.find_children("*", "GPUParticles3D", true, false):
		(particles as GPUParticles3D).speed_scale = 1.0


## Puts everyone in place and lands the hit or the shot. Returns where it happened.
func _set_up(shot: Dictionary) -> Vector3:
	var sim: MatchSim = _main.sim
	var t: SimTuning = _main.sim.tuning
	var places := PackedVector2Array()
	for s: SkaterState in sim.skaters:
		places.append(Vector2(-6.0 + s.id * 2.4, 20.0))
		s.hurt = false
		s.place = SkaterState.Place.ICE
	sim.count_players()
	sim.arrange(places, PuckState.NOBODY)
	sim.clock = 200.0
	var victim: SkaterState = sim.skaters[3]
	var hitter: SkaterState = sim.skaters[0]
	var middle := Vector3(0, 0.8, -sim.rink.goal_line_z())
	t.over_chance = 1.0 if shot.get("over", false) else 0.0
	t.glass_break_chance = 1.0
	t.goalie_knock_chance = 1.0
	t.injury_chance = 0.0
	if not shot.get("shot", false):
		var way: Vector2 = (shot["way"] as Vector2).normalized()
		victim.pos = shot["at"]
		victim.vel = shot["vel"]
		victim.facing = victim.vel.angle()
		hitter.pos = victim.pos - way * 0.95
		hitter.vel = way * 7.0
		hitter.facing = way.angle()
		middle = Vector3(victim.pos.x, 0.7, victim.pos.y)
		_main._remember()
		for i: int in 3:
			_main._process(MatchSim.DT)
		_main.sim.events.clear()
		Contact._hit(sim, hitter, victim, shot["force"])
		_main._tell_everyone(sim.events.duplicate())
	else:
		sim.puck.pos = Vector3(0.1, 0.1, -sim.rink.goal_line_z() + 7.0)
		sim.puck.vel = Vector3(0.0, 1.6, -39.0)
		if shot.has("puck"):
			# At a spot in the net, slow enough for him to get there. x is across, y the speed up.
			t.goalie_knock_chance = 0.0
			var from: Vector2 = shot["from"]
			var way: Vector3 = shot["puck"]
			sim.puck.pos = Vector3(from.x, 0.1, -sim.rink.goal_line_z() + from.y)
			sim.puck.vel = Vector3((way.x - from.x) / from.y * -way.z, way.y, way.z)
		sim._shot_live = true
		sim.puck.last_touch = 0
		_main._remember()
	return middle


func _strip(shot: Dictionary) -> void:
	var sim: MatchSim = _main.sim
	var t: SimTuning = sim.tuning
	var victim: SkaterState = sim.skaters[3]
	var kept: Array[float] = [t.over_chance, t.glass_break_chance, t.goalie_knock_chance, t.injury_chance]
	var middle: Vector3 = _set_up(shot)
	var count: int = shot["count"]
	var strip: Image = Image.create(CELL.x * COLUMNS, CELL.y * ceili(float(count) / COLUMNS), false, Image.FORMAT_RGB8)
	for i: int in count:
		RenderingServer.render_loop_enabled = false
		for k: int in int(shot["gap"]):
			_tick()
		var watch: Vector3 = middle
		if not shot.get("shot", false):
			watch = middle.lerp(Vector3(victim.pos.x, 0.7, victim.pos.y), 0.8)
		_eye.look_at_from_position(watch + (shot["eye"] as Vector3), watch)
		_eye.current = true
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		var picture: Image = get_viewport().get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(CELL.y * 16 / 9, CELL.y)
		strip.blit_rect(picture, Rect2i(Vector2i((picture.get_width() - CELL.x) / 2, 0), CELL), Vector2i(i % COLUMNS * CELL.x, i / COLUMNS * CELL.y))
	print("%d ms" % Time.get_ticks_msec())
	strip.save_png(_out + "smash_%s.png" % shot["name"])
	print("%s: %s, %s at %s" % [shot["name"], SkaterState.Place.keys()[victim.place], "down" if victim.down else "up", victim.pos])
	t.over_chance = kept[0]
	t.glass_break_chance = kept[1]
	t.goalie_knock_chance = kept[2]
	t.injury_chance = kept[3]
