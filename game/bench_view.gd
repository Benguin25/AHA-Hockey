class_name BenchView
extends Node3D
## Both team benches with players and a coach, and the penalty boxes and
## scorer's table across the ice. The players jump up when their team scores.

const PLAYERS: int = 5
const FLOOR: float = 0.20
const SEAT_TOP: float = 0.62
## Metres outside the boards: the seats and the coach.
const SEAT_AT: float = 1.25
const COACH_AT: float = 2.25
const RUBBER := Color(0.05, 0.05, 0.055)
## Men this near to somebody who lands at the bench get up and step back and aside.
const ROOM: float = 1.15
const ASIDE := Vector2(0.80, 0.35)
const TABLE_HALF: float = 1.7
## How far he steps up to the boards to do it.
const STEP_UP: float = 0.42


## One man on the bench.
class Sitter:
	extends RefCounted
	var rig: PlayerRig
	var team: int
	var phase: float
	## 0 sitting, 1 on his feet.
	var up: float = 0.0
	## 1 when he is up and out of the way of a man who came over the boards.
	var dodge: float = 0.0
	## 1 with his fist out to somebody who skates past.
	var bumps: float = 0.0
	var side: float = 1.0
	var holder: Node3D
	var seat := Vector3.ZERO
	var kit: TeamData
	var man: int


var _sitters: Array[Sitter] = []
var _joy: Array[float] = [0.0, 0.0]
var _clock: float = 0.0
## How far along the boards somebody is who wants his fist bumped.
var _passing: Array[float] = []
var _until_pose: float = 0.0
## Where men are lying behind the boards, by skater.
var _landed: Dictionary[int, Vector3] = {}
## Whose line changes the benches follow, if there are any.
var _sim: MatchSim
## -1 when the whole thing is turned half way round, for a friend who sees it from behind.
var _turn: float = 1.0


## First is the first name on the roster who is not on the ice.
func build(rink: RinkSpec, teams: Array[TeamData], first: int) -> void:
	_turn = -rink.bench_side
	rotation.y = 0.0 if _turn > 0.0 else PI
	var length: float = (rink.half_length() - rink.corner_radius) / 3.0
	var depth: float = ArenaView.row_offset(ArenaView.BENCH_ROWS) - 0.35
	var wall: float = rink.half_width()
	var people: Node3D = (load("res://assets/models/fans.glb") as PackedScene).instantiate() as Node3D
	var suit: Mesh = (people.get_node("StandFold") as MeshInstance3D).mesh
	var official: Mesh = (people.get_node("SitMan") as MeshInstance3D).mesh
	people.free()
	for team: int in 2:
		var end: float = -MatchSim.attack_dir(team) * _turn
		var kit: TeamData = teams[team]
		var middle: float = end * length * 0.5
		_box(Vector3(-wall - 0.12 - depth * 0.5, FLOOR * 0.5, middle), Vector3(depth, FLOOR, length - 0.1), RUBBER)
		_box(Vector3(-wall - SEAT_AT, SEAT_TOP - 0.03, middle + end * 0.1), Vector3(0.42, 0.07, length - 1.2), Color(0.42, 0.27, 0.13))
		_box(Vector3(-wall - SEAT_AT, FLOOR + 0.18, middle + end * 0.1), Vector3(0.10, 0.36, length - 1.4), Color(0.12, 0.12, 0.13))
		# Team colours on the wall behind them.
		_box(Vector3(-wall - depth + 0.03, 0.75, middle), Vector3(0.05, 1.05, length - 0.1), kit.brand_colour * 0.8)
		_box(Vector3(-wall - depth + 0.06, 1.20, middle), Vector3(0.05, 0.08, length - 0.1), kit.trim_colour * 0.8)
		# A panel between the two benches.
		_box(Vector3(-wall - 1.4, 1.1, end * 0.35), Vector3(2.4, 1.9, 0.03), Color(0.75, 0.85, 0.90, 0.16))
		for i: int in PLAYERS:
			var holder := Node3D.new()
			holder.position = Vector3(-wall - SEAT_AT, 0.0, end * (1.25 + i * (length - 2.0) / (PLAYERS - 1)))
			holder.rotation.y = -PI * 0.5
			add_child(holder)
			var man := Sitter.new()
			man.rig = PlayerRig.new(holder, "res://assets/models/skater.glb", kit, first + i, i * 5 + team * 2)
			man.holder = holder
			man.seat = holder.position
			man.team = team
			man.kit = kit
			man.man = first + i
			man.phase = i * 1.9 + team
			_sitters.append(man)
			_pose(man)
		_person(suit, Vector3(-wall - COACH_AT, FLOOR, end * length * 0.55), -PI * 0.5)

	# Penalty boxes either side of the scorer's table, behind glass.
	_box(Vector3(wall + 0.12 + depth * 0.5, FLOOR * 0.5, 0), Vector3(depth, FLOOR, length * 2.0), RUBBER)
	_box(Vector3(wall + depth - 0.03, 0.75, 0), Vector3(0.05, 1.05, length * 2.0), Color(0.20, 0.22, 0.26))
	_box(Vector3(wall + 0.75, 1.02, 0), Vector3(0.75, 0.05, TABLE_HALF * 2.0), Color(0.30, 0.31, 0.33))
	_box(Vector3(wall + 0.42, 0.6, 0), Vector3(0.05, 0.85, TABLE_HALF * 2.0), Color(0.05, 0.055, 0.07))
	for i: int in 3:
		_person(official, Vector3(wall + 1.45, FLOOR + 0.18, -1.1 + i * 1.1), PI * 0.5)
		_box(Vector3(wall + 0.70, 1.16, -1.1 + i * 1.1), Vector3(0.04, 0.24, 0.40), Color(0.03, 0.03, 0.035))
	for side: float in [-1.0, 1.0]:
		_box(Vector3(wall + 1.5, SEAT_TOP - 0.03, side * (TABLE_HALF + 2.4)), Vector3(0.42, 0.07, 3.4), Color(0.42, 0.27, 0.13))
		for z: float in [TABLE_HALF + 0.1, length - 0.15]:
			_box(Vector3(wall + 1.35, 1.25, side * z), Vector3(2.4, 2.0, 0.03), Color(0.75, 0.85, 0.90, 0.16))


func cheer(team: int) -> void:
	_joy[team] = 5.0


## With line changes, whoever is resting sits here. He keeps his seat until he goes on.
func follow(sim: MatchSim) -> void:
	_sim = sim
	_reseat()


func _reseat() -> void:
	for team: int in 2:
		var resting: Array[int] = []
		for man: int in _sim.config.dressed:
			if not Shifts.is_out(_sim, team, man) and Shifts.skater_of(_sim, team, man) < 0:
				resting.append(man)
		for s: Sitter in _sitters:
			if s.team == team:
				resting.erase(s.man)
		for s: Sitter in _sitters:
			if s.team == team and Shifts.skater_of(_sim, team, s.man) >= 0 and not resting.is_empty():
				# Whoever came off last sits down first.
				var came: int = resting.pop_at(_last_off(team, resting))
				s.man = came
				s.rig.paint.set_shader_parameter("back_print", null)
				s.rig.be(s.kit.face_of(came, came * 5 + 2))
				KitPrint.put_on(s.rig.paint, self, s.kit, came)


func _last_off(team: int, resting: Array[int]) -> int:
	var best: int = 0
	for i: int in resting.size():
		if _sim.shifts.benches[team].energy[resting[i]] < _sim.shifts.benches[team].energy[resting[best]]:
			best = i
	return best


## Somebody came over the boards: whoever sits there gets out of the way until he is gone.
func make_room(id: int, at: Vector3) -> void:
	_landed[id] = Vector3(at.x * _turn, at.y, at.z * _turn)


func sit_down(id: int) -> void:
	_landed.erase(id)


## The line that skates past after a goal: fists out from both sides of the boards.
func bump(sim: MatchSim, views: Array[SkaterView]) -> void:
	_passing.clear()
	var on: bool = Celly.is_on(sim) and Celly.is_together(sim) and sim.together == Celly.Together.BENCH
	for i: int in views.size():
		var s: SkaterState = sim.skaters[i]
		var side: float = signf(sim.bench_spot(s).y)
		var there: bool = on and s.team == sim.skaters[sim.star].team and sim.rink.at_bench(s.pos) and absf(s.pos.x - sim.rink.bench_x(0.0)) < 1.6 and s.pos.y * side > 0.0 and s.vel.length() > 0.8
		views[i].reach_out(Vector3(sim.rink.bench_x(-0.10), 1.36, views[i].global_position.z) if there else Vector3.INF)
		if there:
			_passing.append(s.pos.y * _turn)


func calm() -> void:
	_landed.clear()
	_joy = [0.0, 0.0]


func _process(delta: float) -> void:
	_clock += delta
	for team: int in 2:
		_joy[team] = maxf(_joy[team] - delta, 0.0)
	# Nobody watches them closely, so half speed will do.
	_until_pose -= delta
	if _until_pose > 0.0:
		return
	_until_pose = 1.0 / 30.0
	if _sim != null:
		_reseat()
	for man: Sitter in _sitters:
		man.up = move_toward(man.up, 1.0 if _joy[man.team] > 0.4 * sin(man.phase) + 0.5 else 0.0, 0.12)
		var close: bool = false
		for at: Vector3 in _landed.values():
			if at.x < 0.0 and absf(at.z - man.seat.z) < ROOM:
				close = true
				man.side = 1.0 if man.seat.z > at.z else -1.0
		man.dodge = move_toward(man.dodge, 1.0 if close else 0.0, 0.11 if close else 0.05)
		var gone: float = smoothstep(0.0, 1.0, man.dodge)
		man.holder.position = man.seat + Vector3(-ASIDE.x, 0.0, man.side * ASIDE.y) * gone
		var met: float = 0.0
		for z: float in _passing:
			met = maxf(met, smoothstep(1.1, 0.5, absf(z - man.seat.z)))
		man.bumps = move_toward(man.bumps, met, 0.14)
		man.holder.position.x += STEP_UP * smoothstep(0.0, 1.0, man.bumps)
		_pose(man)


func _pose(man: Sitter) -> void:
	pose_seated(man.rig, _clock, man.phase, maxf(man.up, man.dodge), man.dodge * (1.0 - man.up), man.bumps)


## Sitting on a bench, or on his feet as up goes to 1.
static func pose_seated(rig: PlayerRig, clock: float, phase: float, stood: float, wary: float = 0.0, bump: float = 0.0) -> void:
	var beat: float = clock * 0.8 + phase
	var hop: float = absf(sin(clock * 8.0 + phase)) * 0.10 * stood * (1.0 - wary) * (1.0 - bump)
	var up: float = smoothstep(0.0, 1.0, stood)
	var hip := Vector3(0, lerpf(SEAT_TOP + 0.13, FLOOR + 0.98, up) + hop, lerpf(0.0, -0.30, up))
	var lean: float = lerpf(0.48 + 0.07 * sin(beat), 0.05, up)
	var pelvis := Basis(Vector3.RIGHT, -lean * 0.4)
	var ribs: Basis = Basis(Vector3.UP, 0.10 * sin(beat * 0.6)) * Basis(Vector3.RIGHT, -lean)
	rig.set_bone(&"hips", pelvis, hip)
	var at: Vector3 = hip + pelvis * rig.offset(&"hips", &"spine")
	rig.set_bone(&"spine", ribs, at)
	at += ribs * rig.offset(&"spine", &"chest")
	rig.set_bone(&"chest", ribs, at)
	var chest := Transform3D(ribs, at)
	at += ribs * rig.offset(&"chest", &"neck")
	var look := Basis(Vector3.UP, 0.35 * sin(beat * 0.45)) * Basis(Vector3.RIGHT, -0.12)
	rig.set_bone(&"neck", look, at)
	rig.set_bone(&"head", look, at + look * rig.offset(&"neck", &"head"))
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var word: String = "_L" if i == 0 else "_R"
		var top: Vector3 = hip + pelvis * rig.offset(&"hips", StringName("thigh" + word))
		var ankle := Vector3(side * 0.17, FLOOR + 0.15 + hop, lerpf(-0.46, -0.28, up))
		rig.pose_limb(StringName("thigh" + word), StringName("shin" + word), StringName("foot" + word), top, ankle,
			Vector3(side * 0.25, 0.4, -1), Vector3.FORWARD)
		rig.set_bone(StringName("foot" + word), Basis(Vector3.UP, -side * 0.15), ankle)
		# Forearms on his knees, or both arms in the air.
		var rest := Vector3(side * 0.13, hip.y + 0.14, -0.50)
		var high: Vector3 = chest.origin + Vector3(side * 0.34, 0.58 + 0.05 * sin(clock * 9.0 + phase), -0.12)
		# Hands up in front of him when somebody lands at his feet.
		high = high.lerp(chest.origin + Vector3(side * 0.24, 0.0, -0.40), wary)
		if i == 1:
			high = high.lerp(Vector3(0.12, 1.36, -0.92), bump)
		rig.pose_arm(i, chest, Transform3D(Basis.IDENTITY, rest.lerp(high, up)), 1.0)


func _person(mesh: Mesh, at: Vector3, yaw: float) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = 1
	many.set_instance_transform(0, Transform3D(Basis(Vector3.UP, yaw), at))
	# These numbers come out as a dark suit over a light shirt.
	many.set_instance_custom_data(0, Color(0.78, 0.3, 0.1 + 0.05 * fmod(absf(at.z), 1.0), 0.1))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/shaders/fan.gdshader") as Shader
	node.material_override = paint
	add_child(node)


func _box(at: Vector3, size: Vector3, colour: Color) -> void:
	Materials.add(self, Materials.box(size), Materials.flat(colour, 0.75), at)
