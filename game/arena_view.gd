class_name ArenaView
extends Node3D
## The building round the rink: glass, stands, crowd, stairs, ribbon boards.
## Everything is laid out from the rink's own outline, so it fits any rink.

## Things in the stands are lit by their own dim lights, not the ice lights.
const STANDS_LAYER: int = 2
const ROWS: int = 21
const UPPER_ROWS: int = 12
## Metres from the boards to the front row, and the size of each step.
const FIRST_ROW: float = 0.75
const ROW_DEPTH: float = 0.80
const ROW_RISE: float = 0.40
const FIRST_HEIGHT: float = 0.10
const SEAT_WIDTH: float = 0.52
const AISLE: float = 1.15
const FILLED: float = 0.93
const CORNER_PARTS: int = 2
const SIDE_PARTS: int = 6
const STEPS_ALONG: int = 6
## Metres of ribbon board one run of the message covers.
const MESSAGE: float = 26.0
const BARE := Color(0.23, 0.235, 0.25)
const STAIR := Color(0.33, 0.33, 0.34)
## How deep the team benches and penalty boxes are, in rows of seats.
const BENCH_ROWS: int = 3
## Share of the fans who get out of their seats when it gets loud.
const STANDERS: float = 0.5
## The body of each kind of fan, for the ones with joints.
const BODIES: Array[String] = ["Man", "Man", "Big", "Woman", "Woman", "Man"]
## How much of the walls' colour the bare concrete takes on.
const TINT: float = 0.45


## One block of seats between two aisles: a straight run or part of a corner.
class Block:
	extends RefCounted
	var corner: bool = false
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var normal := Vector2.ZERO
	var centre := Vector2.ZERO
	var radius: float = 0.0
	var from: float = 0.0
	var to: float = 0.0
	## Rows in front of this one are left out, for the benches and penalty boxes.
	var first: int = 0

	## The spot a share t of the way along, d metres outside the boards.
	func at(t: float, d: float) -> Vector2:
		if corner:
			return centre + Vector2.from_angle(lerpf(from, to, t)) * (radius + d)
		return a.lerp(b, t) + normal * d

	func out(t: float) -> Vector2:
		return Vector2.from_angle(lerpf(from, to, t)) if corner else normal

	func length(d: float) -> float:
		return absf(to - from) * (radius + d) if corner else a.distance_to(b)


var _rink: RinkSpec
var _look: RinkLook
var _concrete: Color
var _home: TeamData
var _away: TeamData
var _blocks: Array[Block] = []
var _wear: Texture2D
var _rng := RandomNumberGenerator.new()
var _fan_paint: ShaderMaterial
var _stand_paint: ShaderMaterial
## People on their feet with their arms up, a man and a woman.
var _standers: Array[Mesh] = []
## Every group of fans: the MultiMesh, which body they have, if it is the ones on their feet,
## and where each one sits and what dresses him.
var _groups: Array = []
## The frozen ones whose seats were taken by fans with joints: MultiMesh, number, place.
var _moved: Array = []
var _alive: Array[MovingFan] = []
## 0 quiet, 1 the roof comes off.
var _home_noise: float = 0.0
var _away_noise: float = 0.0
var _tension: float = 0.0
var _hold: float = 0.0
var _beacons: Array[MeshInstance3D] = []
var _beacon_lights: Array[OmniLight3D] = []
var _beacon_left: Array[float] = [0.0, 0.0]
var _clock: float = 0.0
const PANE: float = 1.22
const MOST_BROKEN: int = 8
var _glass_paint: ShaderMaterial
var _broken := PackedFloat32Array()
var _shards: GlassShards
var _signs: CrowdSigns


func build(rink: RinkSpec, home: TeamData, away: TeamData) -> void:
	_rink = rink
	_home = home
	_look = home.rink
	_concrete = BARE.lerp(_look.walls * 2.5, TINT)
	_away = away
	_rng.seed = 11
	_wear = load("res://assets/textures/ice_wear.png") as Texture2D
	for end: float in [-1.0, 1.0]:
		_plan_end(end)
	_build_glass()
	_build_steps()
	_build_stairs()
	_build_upper()
	_build_crowd()
	_build_beacons()


func _plan_end(end: float) -> void:
	var r: float = _rink.corner_radius
	var cx: float = _rink.half_width() - r
	var cz: float = _rink.half_length() - r
	var back := Block.new()
	back.a = Vector2(-cx, _rink.half_length() * end)
	back.b = Vector2(cx, _rink.half_length() * end)
	back.normal = Vector2(0, end)
	_blocks.append(back)
	for side: float in [-1.0, 1.0]:
		var start: float = 0.0 if side > 0.0 else PI
		var finish: float = PI * 0.5 * end if side > 0.0 else PI * (1.0 - 0.5 * end)
		for i: int in CORNER_PARTS:
			var piece := Block.new()
			piece.corner = true
			piece.centre = Vector2(cx * side, cz * end)
			piece.radius = r
			piece.from = lerpf(start, finish, float(i) / CORNER_PARTS)
			piece.to = lerpf(start, finish, float(i + 1) / CORNER_PARTS)
			_blocks.append(piece)
		for i: int in SIDE_PARTS / 2:
			var run := Block.new()
			run.a = Vector2(_rink.half_width() * side, cz * end * float(i) / (SIDE_PARTS / 2))
			run.b = Vector2(_rink.half_width() * side, cz * end * float(i + 1) / (SIDE_PARTS / 2))
			run.normal = Vector2(side, 0)
			run.first = BENCH_ROWS if i == 0 else 0
			_blocks.append(run)


static func row_offset(row: int) -> float:
	return FIRST_ROW + ROW_DEPTH * row


static func row_height(row: int) -> float:
	return FIRST_HEIGHT + ROW_RISE * row


## The crowd follows the game, and the red lamp goes on behind the net.
func on_event(e: SimEvent, home_team: int) -> void:
	match e.type:
		SimEvent.GOAL:
			if e.team == home_team:
				_home_noise = 1.25
				_hold = 4.5
			else:
				_away_noise = 1.25
				_home_noise = 0.0
			_beacon_left[0 if e.pos.z < 0.0 else 1] = 4.0
		SimEvent.SAVE:
			_home_noise = maxf(_home_noise, clampf(e.power / 45.0, 0.0, 0.62))
		SimEvent.POST:
			_home_noise = maxf(_home_noise, 0.62)
		SimEvent.HIT:
			_home_noise = maxf(_home_noise, 0.9 if e.detail == "smash" else 0.58 if e.flattened() else 0.3)
		SimEvent.GLASS_BREAK, SimEvent.OVER_BOARDS:
			_home_noise = maxf(_home_noise, 1.0)
			if e.type == SimEvent.GLASS_BREAK:
				break_glass(e.pos, e.power)
		SimEvent.GOALIE_DOWN:
			_home_noise = maxf(_home_noise, 0.8)
		SimEvent.FACEOFF_SET, SimEvent.SOLO_SET:
			mend_glass()
		SimEvent.GAME_END:
			_home_noise = 1.0
			_hold = 6.0


## How silly the crowd is, 0 to 1: how high it jumps, and how many hold up a sign.
func let_loose(chaos: float) -> void:
	_stand_paint.set_shader_parameter("bounce", chaos)
	if _signs == null:
		_signs = CrowdSigns.new()
		add_child(_signs)
	var seats: Array[Transform3D] = []
	for group: Array in _groups:
		if not group[2]:
			for spot: Array in group[3]:
				seats.append(spot[0] as Transform3D)
	_signs.hand_out(seats, chaos, _home, _away)


## A sign right in front of the picture helps nobody.
func show_signs(on: bool) -> void:
	if _signs != null:
		_signs.visible = on


## The home crowd on its feet for this long.
func roar(seconds: float) -> void:
	_home_noise = 1.25
	_hold = maxf(_hold, seconds)


func follow_play(sim: MatchSim, dt: float) -> void:
	_clock += dt
	var depth: float = -sim.puck.pos.z / sim.rink.goal_line_z()
	_tension = lerpf(_tension, smoothstep(0.5, 1.0, depth) * 0.42 if sim.phase == MatchSim.Phase.PLAY else 0.0, 1.0 - exp(-1.2 * dt))
	_hold = maxf(_hold - dt, 0.0)
	if _hold == 0.0:
		_home_noise = maxf(_home_noise - dt * 0.35, 0.0)
	_away_noise = maxf(_away_noise - dt * 0.22, 0.0)
	_shards.advance(minf(dt, 0.05))
	if _signs != null:
		_signs.wave(_clock, maxf(_home_noise, _tension))
	for paint: ShaderMaterial in [_fan_paint, _stand_paint]:
		paint.set_shader_parameter("home_noise", maxf(_home_noise, _tension))
		paint.set_shader_parameter("away_noise", _away_noise)
	for i: int in 2:
		_beacon_left[i] = maxf(_beacon_left[i] - dt, 0.0)
		var on: float = (0.55 + 0.45 * sin(_clock * 22.0)) if _beacon_left[i] > 0.0 else 0.0
		_beacon_lights[i].light_energy = on * 5.0
		(_beacons[i].material_override as StandardMaterial3D).emission_energy_multiplier = 0.15 + on * 7.0


## The goal lamp on the glass behind each net.
func _build_beacons() -> void:
	for end: float in [-1.0, 1.0]:
		var paint: StandardMaterial3D = Materials.flat(Color(0.5, 0.01, 0.01), 0.25)
		paint.emission_enabled = true
		paint.emission = Color(1.0, 0.03, 0.02)
		var at := Vector3(0.0, _rink.board_height + _rink.glass_height + 0.16, (_rink.half_length() + 0.16) * end)
		var lamp: MeshInstance3D = Materials.add(self, Materials.capsule(0.11, 0.34), paint, at)
		Materials.add(self, Materials.box(Vector3(0.34, 0.07, 0.24)), Materials.flat(Color(0.05, 0.05, 0.06), 0.5), at - Vector3(0, 0.17, 0))
		_beacons.append(lamp)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.08, 0.05)
		light.omni_range = 11.0
		light.light_energy = 0.0
		light.position = at + Vector3(0, 0.3, -0.8 * end)
		add_child(light)
		_beacon_lights.append(light)


# ---- glass ----

func _build_glass() -> void:
	var loop: PackedVector2Array = _rink.perimeter(24)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around: float = RinkView.strip(tool, loop, 0.09, _rink, _rink.board_height, _rink.board_height + _rink.glass_height, 0.0, _rink.glass_height)
	tool.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/shaders/glass.gdshader") as Shader
	paint.set_shader_parameter("height", _rink.glass_height)
	paint.set_shader_parameter("pane", PANE)
	paint.set_shader_parameter("around", around)
	paint.set_shader_parameter("board_top", _rink.board_height)
	paint.set_shader_parameter("snow_height", BoardSnow.HEIGHT)
	_glass_paint = paint
	_shards = GlassShards.new()
	add_child(_shards)
	_shards.build(_rink)
	mend_glass()
	# No glass in front of the team benches.
	paint.set_shader_parameter("bench_x", _rink.half_width())
	paint.set_shader_parameter("bench_side", _rink.bench_side)
	paint.set_shader_parameter("bench_z", _rink.half_length() / 3.0 - _rink.corner_radius / 3.0)
	paint.set_shader_parameter("wear", _wear)
	var node: MeshInstance3D = Materials.add(self, tool.commit(), paint)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.sorting_offset = 2.0


## The snow on the wall is one picture, for the boards and the glass on top of them.
func show_snow(snow: BoardSnow) -> void:
	_glass_paint.set_shader_parameter("snow", snow.get_texture())


## The pane nearest this spot is gone until the next faceoff.
func break_glass(at: Vector3, speed: float) -> void:
	var which: float = floorf(_along_glass(Vector2(at.x, at.z)) / PANE + 0.5)
	if which in _broken:
		return
	_broken[_broken.find(-1.0) if -1.0 in _broken else 0] = which
	_glass_paint.set_shader_parameter("broken", _broken)
	_shards.burst(at, PANE, speed)


## Which panes are out right now, and putting them back that way.
func broken_glass() -> PackedFloat32Array:
	return _broken.duplicate()


## The foot of the first pane that is out, and the way in to the ice from there.
## Empty when they are all whole.
func hole() -> Array[Vector3]:
	var which: float = -1.0
	for pane: float in _broken:
		which = maxf(which, pane)
	if which < 0.0:
		return []
	var left: float = which * PANE
	var loop: PackedVector2Array = _rink.perimeter(24)
	for i: int in loop.size():
		var from: Vector3 = RinkView._off(loop[i], _rink, Vector2(0.09, 0.0))
		var to: Vector3 = RinkView._off(loop[(i + 1) % loop.size()], _rink, Vector2(0.09, 0.0))
		var long: float = Vector2(from.x, from.z).distance_to(Vector2(to.x, to.z))
		if left <= long:
			var at: Vector3 = from.lerp(to, left / long)
			var out: Vector2 = _rink.boards_normal(Vector2(at.x, at.z) * 0.995)
			return [Vector3(at.x, 0.0, at.z), Vector3(-out.x, 0.0, -out.y)]
		left -= long
	return []


func leave_broken(panes: PackedFloat32Array) -> void:
	mend_glass()
	_broken = panes
	_glass_paint.set_shader_parameter("broken", _broken)


func mend_glass() -> void:
	_broken.resize(MOST_BROKEN)
	_broken.fill(-1.0)
	_glass_paint.set_shader_parameter("broken", _broken)
	_shards.clear()


## Metres round the glass to a spot, counted the way RinkView.strip draws it.
func _along_glass(at: Vector2) -> float:
	var loop: PackedVector2Array = _rink.perimeter(24)
	var along: float = 0.0
	var best: float = INF
	var found: float = 0.0
	for i: int in loop.size():
		var from: Vector3 = RinkView._off(loop[i], _rink, Vector2(0.09, 0.0))
		var to: Vector3 = RinkView._off(loop[(i + 1) % loop.size()], _rink, Vector2(0.09, 0.0))
		var a := Vector2(from.x, from.z)
		var b := Vector2(to.x, to.z)
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, a, b)
		if near.distance_to(at) < best:
			best = near.distance_to(at)
			found = along + a.distance_to(near)
		if a.distance_to(b) >= 0.0001:
			along += a.distance_to(b)
	return found


# ---- concrete ----

func _build_steps() -> void:
	var tool: SurfaceTool = _start()
	for block: Block in _blocks:
		# Floor between the boards and the front row.
		_level(tool, block, 0.12, row_offset(block.first) - 0.35, 0.02, _concrete)
		for row: int in range(block.first, ROWS):
			var near: float = row_offset(row) - 0.35
			_riser(tool, block, near, row_height(row - 1) if row > block.first else 0.0, row_height(row), _concrete * 0.8)
			_level(tool, block, near, near + ROW_DEPTH, row_height(row), _concrete)
	_finish(tool)


func _build_stairs() -> void:
	var tool: SurfaceTool = _start()
	var rail := Materials.flat(Color(0.62, 0.64, 0.67), 0.3)
	rail.metallic = 0.6
	for block: Block in _blocks:
		var half: float = AISLE * 0.5
		for row: int in range(block.first, ROWS):
			for part: int in 2:
				# Each row is two half steps in the aisle.
				var d: float = row_offset(row) - 0.35 + ROW_DEPTH * 0.5 * part
				var h: float = row_height(row) + ROW_RISE * 0.5 * part
				var edge: float = half / block.length(d)
				_patch(tool, block, 0.0, edge, d, d + ROW_DEPTH * 0.5, h + 0.012, STAIR)
				_patch(tool, block, 0.0, edge, d - 0.005, d + 0.07, h + 0.016, _look.steps)
				_face(tool, block, 0.0, edge, d, h - ROW_RISE * 0.5, h + 0.012, STAIR * 0.7)
				edge = 1.0 - edge
				_patch(tool, block, edge, 1.0, d, d + ROW_DEPTH * 0.5, h + 0.012, STAIR)
				_patch(tool, block, edge, 1.0, d - 0.005, d + 0.07, h + 0.016, _look.steps)
				_face(tool, block, edge, 1.0, d, h - ROW_RISE * 0.5, h + 0.012, STAIR * 0.7)
		# A handrail up the middle of the aisle, in short lengths.
		var pieces: int = ROWS / 3
		for i: int in range(ceili(block.first / 3.0), pieces):
			var low: Vector3 = _point(block, 0.0, row_offset(i * 3), row_height(i * 3) + 0.95)
			var high: Vector3 = _point(block, 0.0, row_offset(i * 3 + 2), row_height(i * 3 + 2) + 0.95)
			_tube(rail, low, high)
			_tube(rail, low - Vector3(0, 0.95, 0), low)
			_tube(rail, high - Vector3(0, 0.95, 0), high)
	_finish(tool)


func _tube(paint: Material, a: Vector3, b: Vector3) -> void:
	var node: MeshInstance3D = Materials.add(self, Materials.cylinder(0.022, 1.0, 8), paint)
	Materials.span(node, a, b)
	_in_stands(node)


## Wall with a ribbon board, a row of suites, another ribbon, the upper deck, the back wall.
func _build_upper() -> void:
	var back: float = row_offset(ROWS) - 0.35
	var base: float = row_height(ROWS - 1)
	var walls: SurfaceTool = _start()
	var ribbons: SurfaceTool = _start()
	var suites: SurfaceTool = _start()
	var lip: float = back - 2.2
	for block: Block in _blocks:
		_riser(walls, block, back, base, base + 3.2, _look.walls)
		_strip(suites, block, back - 0.05, base + 1.0, base + 3.1)
		# The balcony front hangs forward over the back rows.
		_level(walls, block, lip, back, base + 3.2, _look.walls)
		_riser(walls, block, lip, base + 3.2, base + 4.6, _look.walls)
		_strip(ribbons, block, lip - 0.04, base + 3.35, base + 4.35)
		for row: int in UPPER_ROWS:
			var near: float = lip + 0.3 + ROW_DEPTH * row
			var low: float = base + 4.3 + 0.52 * row
			_riser(walls, block, near, low - 0.52, low, _concrete * 0.6)
			_level(walls, block, near, near + ROW_DEPTH, low, _concrete * 0.7)
		var far: float = lip + 0.3 + ROW_DEPTH * UPPER_ROWS
		_riser(walls, block, far, base + 4.0, base + 18.0, _look.walls * 0.7)
	_finish(walls)
	var led := ShaderMaterial.new()
	led.shader = load("res://game/shaders/ribbon.gdshader") as Shader
	led.set_shader_parameter("message", load(_home.crest.resource_path.replace("crest_", "ribbon_")))
	_finish(ribbons, led)
	var rooms := ShaderMaterial.new()
	rooms.shader = load("res://game/shaders/suites.gdshader") as Shader
	rooms.set_shader_parameter("light", _look.stand_light)
	_finish(suites, rooms)


# ---- people and seats ----

func _build_crowd() -> void:
	var people: Node3D = (load("res://assets/models/fans.glb") as PackedScene).instantiate() as Node3D
	var kinds: Array[Mesh] = []
	# How common each one is.
	var shares := PackedFloat32Array([0.30, 0.18, 0.13, 0.27, 0.06, 0.06])
	for name: String in ["SitMan", "SitManLean", "SitBig", "SitWoman", "ClapWoman", "ClapMan"]:
		kinds.append((people.get_node(name) as MeshInstance3D).mesh)
	for name: String in ["StandCheer", "StandCheerWoman"]:
		_standers.append((people.get_node(name) as MeshInstance3D).mesh)
	people.free()
	_fan_paint = ShaderMaterial.new()
	_fan_paint.shader = load("res://game/shaders/fan.gdshader") as Shader
	_fan_paint.set_shader_parameter("team_colour", _home.brand_colour)
	_fan_paint.set_shader_parameter("team_trim", _home.trim_colour)
	_fan_paint.set_shader_parameter("away_colour", _away.brand_colour)
	_fan_paint.set_shader_parameter("dressed", _look.crowd)
	_fan_paint.set_shader_parameter("shirt_one", _look.shirt_one)
	_fan_paint.set_shader_parameter("shirt_two", _look.shirt_two)
	_fan_paint.set_shader_parameter("half_size", Vector2(_rink.half_width(), _rink.half_length()))
	_stand_paint = _fan_paint.duplicate() as ShaderMaterial
	_stand_paint.set_shader_parameter("standing", true)
	var chair: Mesh = _seat_mesh(_look.seats)
	var cloth := Materials.painted(0.6)
	for block: Block in _blocks:
		_fill(block, kinds, shares, chair, cloth, 0, ROWS)
		_fill(block, kinds, shares, chair, cloth, ROWS, UPPER_ROWS)


## Seats and people for some rows of a block. The upper deck counts on from the lower.
func _fill(block: Block, kinds: Array[Mesh], shares: PackedFloat32Array, chair: Mesh, cloth: Material,
		first: int, count: int) -> void:
	# Small groups, so far ones use simpler models and hidden ones are skipped.
	const GROUP: int = 7
	for start: int in range(first, first + count, GROUP):
		var chairs: Array[Transform3D] = []
		var fans: Array[Array] = []
		for i: int in kinds.size():
			fans.append([])
		var standing: Array[Array] = [[], []]
		for row: int in range(maxi(start, block.first), mini(start + GROUP, first + count)):
			var d: float = row_offset(row)
			var h: float = row_height(row)
			if first > 0:
				d = row_offset(ROWS) - 0.35 - 2.2 + 0.65 + ROW_DEPTH * (row - ROWS)
				h = row_height(ROWS - 1) + 4.3 + 0.52 * (row - ROWS)
			var room: float = block.length(d) - AISLE
			var seats: int = floori(room / SEAT_WIDTH)
			for seat: int in seats:
				var t: float = (AISLE * 0.5 + (seat + 0.5) * room / seats) / block.length(d)
				var spot: Vector2 = block.at(t, d)
				var out: Vector2 = block.out(t)
				var turned := Basis(Vector3(out.y, 0, -out.x), Vector3.UP, Vector3(out.x, 0, out.y))
				var at := Vector3(spot.x, h, spot.y)
				chairs.append(Transform3D(turned, at))
				if _rng.randf() > FILLED:
					continue
				var size: float = _rng.randf_range(0.94, 1.05)
				var wobble := Vector3(_rng.randf_range(-0.03, 0.03), 0, _rng.randf_range(-0.03, 0.05))
				# Everyone looks roughly at the middle of the near end.
				var look := Vector2(0, signf(spot.y) * 16.0) - spot
				var glance: float = clampf(angle_difference((-out).angle(), look.angle()), -0.5, 0.5)
				var pose: Basis = turned.rotated(Vector3.UP, -glance * 0.6 + _rng.randf_range(-0.14, 0.14)).scaled(Vector3.ONE * size)
				var kind: int = _rng.rand_weighted(shares)
				# Four random numbers dress him. The third also says if he will get up.
				var gets_up: bool = _rng.randf() < STANDERS
				var dress := Color(_rng.randf(), _rng.randf(), _rng.randf() * 0.49 + (0.5 if gets_up else 0.0), _rng.randf())
				var spot3 := Transform3D(pose, at + turned * wobble)
				fans[kind].append([spot3, dress])
				if gets_up:
					standing[1 if kind == 3 or kind == 4 else 0].append([spot3, dress])
		_place(chair, chairs, cloth, false)
		for i: int in kinds.size():
			_place(kinds[i], fans[i], _fan_paint, true, BODIES[i])
		for i: int in 2:
			_place(_standers[i], standing[i], _stand_paint, true, ["Man", "Woman"][i], true)


func _place(mesh: Mesh, spots: Array, paint: Material, dressed: bool, body: String = "", on_feet: bool = false) -> void:
	if spots.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = dressed
	many.mesh = mesh
	many.instance_count = spots.size()
	for i: int in spots.size():
		many.set_instance_transform(i, (spots[i][0] if dressed else spots[i]) as Transform3D)
		if dressed:
			many.set_instance_custom_data(i, spots[i][1] as Color)
	if dressed:
		_groups.append([many, body, on_feet, spots])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = paint
	add_child(node)
	_in_stands(node)


## The fans this near to a spot get joints, so they can do things.
func bring_to_life(at: Vector3, within: float) -> Array[MovingFan]:
	var made: Array[MovingFan] = []
	for group: Array in _groups:
		var many: MultiMesh = group[0]
		var spots: Array = group[3]
		for i: int in spots.size():
			var where: Transform3D = spots[i][0]
			if where.origin.distance_to(at) > within:
				continue
			_moved.append([many, i, where])
			many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), where.origin))
			if group[2]:
				continue
			var fan := MovingFan.new()
			add_child(fan)
			fan.build(group[1], spots[i][1] as Color, _fan_paint, where)
			made.append(fan)
	_alive.append_array(made)
	return made


## The frozen fans are back in their seats.
func settle() -> void:
	for one: Array in _moved:
		(one[0] as MultiMesh).set_instance_transform(one[1], one[2])
	_moved.clear()
	for fan: MovingFan in _alive:
		fan.queue_free()
	_alive.clear()


static func _seat_mesh(colour: Color) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(tool, Vector3(0, 0.42, -0.06), Vector3(0.46, 0.05, 0.40), colour)
	_box(tool, Vector3(0, 0.66, 0.17), Vector3(0.46, 0.46, 0.05), colour)
	_box(tool, Vector3(0, 0.20, 0.10), Vector3(0.05, 0.40, 0.05), Color(0.10, 0.10, 0.11))
	tool.generate_normals()
	return tool.commit()


static func _box(tool: SurfaceTool, centre: Vector3, size: Vector3, colour: Color) -> void:
	tool.set_color(colour)
	for axis: int in 3:
		for way: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = way
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v: Vector3 = n.cross(u)
			var half: Vector3 = size * 0.5
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				tool.add_vertex(centre + (n + u * c.x + v * c.y) * half)


# ---- mesh helpers ----

func _start() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


func _finish(tool: SurfaceTool, paint: Material = null) -> void:
	tool.generate_normals()
	if paint == null:
		var concrete := ShaderMaterial.new()
		concrete.shader = load("res://game/shaders/stands.gdshader") as Shader
		concrete.set_shader_parameter("wear", _wear)
		paint = concrete
	_in_stands(Materials.add(self, tool.commit(), paint))


func _in_stands(node: GeometryInstance3D) -> void:
	node.layers = STANDS_LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _point(block: Block, t: float, d: float, h: float) -> Vector3:
	var p: Vector2 = block.at(t, d)
	return Vector3(p.x, h, p.y)


## Flat piece between two distances from the boards.
func _level(tool: SurfaceTool, block: Block, near: float, far: float, h: float, colour: Color) -> void:
	for i: int in STEPS_ALONG:
		_patch(tool, block, float(i) / STEPS_ALONG, float(i + 1) / STEPS_ALONG, near, far, h, colour)


func _riser(tool: SurfaceTool, block: Block, d: float, low: float, high: float, colour: Color) -> void:
	for i: int in STEPS_ALONG:
		_face(tool, block, float(i) / STEPS_ALONG, float(i + 1) / STEPS_ALONG, d, low, high, colour)


func _patch(tool: SurfaceTool, block: Block, t0: float, t1: float, near: float, far: float, h: float, colour: Color) -> void:
	_quad(tool, _point(block, t0, near, h), _point(block, t1, near, h), _point(block, t1, far, h), _point(block, t0, far, h), colour, Vector3.UP)


func _face(tool: SurfaceTool, block: Block, t0: float, t1: float, d: float, low: float, high: float, colour: Color) -> void:
	var out: Vector2 = block.out((t0 + t1) * 0.5)
	_quad(tool, _point(block, t0, d, low), _point(block, t1, d, low), _point(block, t1, d, high), _point(block, t0, d, high), colour, Vector3(-out.x, 0, -out.y))


## Two triangles whose front faces the given way.
static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color, face: Vector3) -> void:
	tool.set_color(Color(colour, 1.0))
	var flip: bool = (b - a).cross(c - a).dot(face) > 0.0
	for v: Vector3 in ([a, c, b, a, d, c] if flip else [a, b, c, a, c, d]):
		tool.add_vertex(v)


## How far round the building a point is, left to right as seen from the ice.
func _around(p: Vector2, d: float) -> float:
	var r: float = _rink.corner_radius
	var cx: float = _rink.half_width() - r
	var cz: float = _rink.half_length() - r
	var bend: float = (r + d) * PI * 0.5
	var q := Vector2(p.x - clampf(p.x, -cx, cx), p.y - clampf(p.y, -cz, cz))
	# 0 at the far end, then clockwise from above.
	var turn: float = fposmod(q.angle() + PI * 0.5, TAU)
	if turn > TAU - 0.0001:
		turn = 0.0
	var corner: int = floori(turn / (PI * 0.5) + 0.0001) % 4
	var part: float = maxf(turn - corner * PI * 0.5, 0.0) * (r + d)
	var starts: Array[float] = [p.x + cx, 2.0 * cx + bend + p.y + cz, 2.0 * cx + 2.0 * bend + 2.0 * cz + cx - p.x,
		4.0 * cx + 3.0 * bend + 2.0 * cz + cz - p.y]
	if part > 0.001 and part < bend - 0.001:
		return [2.0 * cx, 2.0 * cx + bend + 2.0 * cz, 4.0 * cx + 2.0 * bend + 2.0 * cz, 4.0 * cx + 3.0 * bend + 4.0 * cz][corner] + part
	return starts[corner if part <= 0.001 else (corner + 1) % 4]


## A wall with UVs that run in metres along it and 0 to 1 up it.
func _strip(tool: SurfaceTool, block: Block, d: float, low: float, high: float) -> void:
	# Stretched a touch so the message meets itself where it comes round again.
	var whole: float = 4.0 * (_rink.half_width() + _rink.half_length() - 2.0 * _rink.corner_radius) + TAU * (_rink.corner_radius + d)
	var stretch: float = roundf(whole / MESSAGE) * MESSAGE / whole
	var half: float = whole * 0.5
	for i: int in STEPS_ALONG:
		var t0: float = float(i) / STEPS_ALONG
		var t1: float = float(i + 1) / STEPS_ALONG
		var corners: Array[Vector3] = [_point(block, t0, d, low), _point(block, t1, d, low), _point(block, t1, d, high), _point(block, t0, d, high)]
		var u0: float = _around(block.at(t0, d), d)
		var u1: float = _around(block.at(t1, d), d)
		if absf(u1 - u0) > half:
			u1 += whole * signf(u0 - u1)
		u0 *= stretch
		u1 *= stretch
		var uvs: Array[Vector2] = [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			tool.set_uv(uvs[k])
			tool.add_vertex(corners[k])
