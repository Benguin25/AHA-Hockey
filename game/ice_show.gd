class_name IceShow
extends Node3D
## A few men who skate where they are told, on the real ice, with a camera of their own. The
## three stars and the cup are made of it. For show only: no sim, no puck.

const WARM_UP: int = 24
const NOT_IN_IT: int = 1000


## One of them. Players hold a stick, or anything else with their bare hands.
class Man:
	extends RefCounted
	var skater: SkaterView
	var goalie: GoalieView
	var pos := Vector2.ZERO
	var facing: float = 0.0
	## With empty hands: where each hand goes, seen from him. Up is y, and he faces -z.
	var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var palms: Array[Vector3] = [Vector3.UP, Vector3.UP]
	var holds: float = 0.0
	var _now := SkaterState.new()
	var _keeper := GoalieState.new()
	var _placed: bool = false

	func node() -> Node3D:
		return goalie if goalie != null else skater

	func place() -> Transform3D:
		return Transform3D(Basis(Vector3.UP, -facing - PI * 0.5), Vector3(pos.x, 0.0, pos.y))

	## Put somewhere else, so he does not race there.
	func jump(to: Vector2, turned: float) -> void:
		pos = to
		facing = turned
		_placed = false


var eye: Camera3D
var men: Array[Man] = []
var _rink: RinkSpec
var _tuning: SimTuning
var _scene := SkaterView.Scene.new()
var _clock: float = 0.0


func build(rink: RinkSpec, tuning: SimTuning) -> void:
	_rink = rink
	_tuning = tuning
	_scene.rink = rink
	_scene.bodies = PackedVector2Array()
	eye = Camera3D.new()
	eye.near = 0.1
	eye.far = 200.0
	add_child(eye)


## A man of this team. With a stick he shoots the way he always does.
func add_player(kit: TeamData, spot: int, stick: bool) -> Man:
	var man := Man.new()
	if stick:
		man.skater = SkaterView.stand_in(self)
		man.skater.build(kit, spot, kit.face_of(spot, spot))
		if spot in kit.lefties:
			man._now.left = true
			# Before he is told to do anything: it makes him forget all of that.
			man.skater._take_hand(true)
	else:
		var bare := OfficialView.new()
		add_child(bare)
		bare.build_bare(kit, spot, kit.face_of(spot, spot))
		man.skater = bare
	# Not the one with the puck: that is nobody, or -1.
	man._now.id = NOT_IN_IT
	man._now.man = spot
	men.append(man)
	return man


func add_goalie(side: int) -> Man:
	var man := Man.new()
	man.goalie = GoalieView.new()
	add_child(man.goalie)
	man.goalie.build(side)
	man._keeper.out = GoalieState.Out.LEAVING
	man._keeper.hands = [Vector2(-_tuning.goalie_hand_out, _tuning.goalie_hand_height), Vector2(_tuning.goalie_hand_out, _tuning.goalie_hand_height)]
	men.append(man)
	return man


func draw_men(dt: float) -> void:
	for man: Man in men:
		if not man.node().visible and man._placed:
			continue
		_draw(man, dt)


func _draw(man: Man, dt: float) -> void:
	var fresh: bool = not man._placed
	man._placed = true
	if man.goalie != null:
		var g: GoalieState = man._keeper
		g.vel = Vector2.ZERO if fresh or dt <= 0.0 else (man.pos - g.pos) / dt
		g.pos = man.pos
		g.facing = man.facing
		GoalieBrain.place_parts(g, _tuning)
		var ahead: Vector3 = man.place() * Vector3(0.0, 1.5, -6.0)
		for i: int in WARM_UP if fresh else 1:
			man.goalie.remember(g)
			man.goalie.remember(g)
			man.goalie.show_state(1.0, ahead, 0.05 if fresh else dt)
		return
	var s: SkaterState = man._now
	s.vel = Vector2.ZERO if fresh or dt <= 0.0 else (man.pos - s.pos) / dt
	s.pos = man.pos
	s.facing = man.facing
	_scene.puck = man.place() * Vector3(0.0, 1.5, -8.0)
	var bare := man.skater as OfficialView
	if bare != null:
		var at: Transform3D = man.place()
		for h: int in 2:
			bare.hands[h] = at * man.hands[h]
			bare.palms[h] = at.basis * man.palms[h]
			bare.held[h] = man.holds
	for i: int in WARM_UP if fresh else 1:
		man.skater.show_state(s, s, 1.0, _tuning, 0.05 if fresh else dt, _scene)


## The way there is on a line that is skated at an even speed.
static func along(line: Curve2D, far: float) -> Vector2:
	var at: float = clampf(far, 0.0, line.get_baked_length() - 0.1)
	return (line.sample_baked(at + 0.1) - line.sample_baked(at)).normalized()


## A stick of his own, held round its middle.
static func loose_stick(parent: Node3D) -> Node3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	var both: Node3D = (load("res://assets/models/stick.glb") as PackedScene).instantiate() as Node3D
	var shaft: Node3D = both.get_node("Shaft") as Node3D
	var blade: Node3D = both.get_node("Blade") as Node3D
	for piece: Node3D in [shaft, blade]:
		piece.owner = null
		both.remove_child(piece)
		holder.add_child(piece)
		(piece as MeshInstance3D).material_override = Materials.painted(0.42)
	both.free()
	ClipPlayer._place(shaft, blade, Vector3(0.0, -SkaterView.SHAFT_LENGTH * 0.6, 0.0), Vector3.UP, Vector3.RIGHT)
	return holder


## Returns false once it is over.
func advance(_dt: float) -> bool:
	return false
