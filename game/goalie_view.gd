class_name GoalieView
extends Node3D
## Draws a goalie. Body, pads and arms sit on the exact shapes that stop pucks.

const PARTS: int = 4

var _body: MeshInstance3D
var _pads: Array[MeshInstance3D] = []
var _thighs: Array[MeshInstance3D] = []
var _arms: Array[MeshInstance3D] = []
var _hands: Array[MeshInstance3D] = []
var _head: Node3D
var _stick: MeshInstance3D
var _stick_blade: MeshInstance3D
## Both ends of every part, last tick and this tick.
var _before := PackedVector3Array()
var _now := PackedVector3Array()
var _look := Vector2.ZERO
var _drops := Vector2.ZERO


func build(team: int, t: SimTuning) -> void:
	var colour: Color = SkaterView.TEAM_COLOURS[team % SkaterView.TEAM_COLOURS.size()]
	var jersey: StandardMaterial3D = Materials.flat(colour)
	var white: StandardMaterial3D = Materials.flat(Color(0.94, 0.94, 0.96))
	var tan: StandardMaterial3D = Materials.flat(Color(0.55, 0.36, 0.20))
	var dark: StandardMaterial3D = Materials.flat(Color(0.10, 0.11, 0.14))
	_body = Materials.add(self, Materials.capsule(t.goalie_body_radius, 1.0), jersey)
	for i: int in 2:
		_thighs.append(Materials.add(self, Materials.capsule(0.13, 1.0), dark))
		var pad: MeshInstance3D = Materials.add(self, Materials.box(Vector3(0.28, 1.0, t.goalie_pad_radius * 1.6)), white)
		Materials.add(pad, Materials.box(Vector3(0.29, 0.10, t.goalie_pad_radius * 1.65)), jersey, Vector3(0, 0.18, 0))
		_pads.append(pad)
		_arms.append(Materials.add(self, Materials.capsule(t.goalie_hand_radius * 0.85, 1.0), jersey))
	# Round glove on the left, flat blocker on the right.
	_hands.append(Materials.add(self, Materials.sphere(t.goalie_hand_radius * 1.15), tan))
	_hands.append(Materials.add(self, Materials.box(Vector3(0.24, 0.36, 0.13)), white))
	_head = Node3D.new()
	add_child(_head)
	Materials.add(_head, Materials.sphere(0.17), white)
	Materials.add(_head, Materials.box(Vector3(0.20, 0.15, 0.08)), dark, Vector3(0, -0.02, -0.14))
	_stick = Materials.add(self, Materials.cylinder(0.025, 1.0), tan)
	_stick_blade = Materials.add(self, Materials.box(Vector3(0.42, 0.12, 0.05)), tan)


## Call once per tick, so drawing can blend between ticks.
func remember(g: GoalieState) -> void:
	_before = _now
	_now = PackedVector3Array()
	for part: GoalieState.Part in g.parts:
		_now.append(part.a)
		_now.append(part.b)
	if _before.is_empty():
		_before = _now
		_look.y = g.facing
		_drops.y = g.drop
	_look = Vector2(_look.y, g.facing)
	_drops = Vector2(_drops.y, g.drop)


func show_state(blend: float) -> void:
	var at := PackedVector3Array()
	for i: int in PARTS * 2:
		at.append(_before[i].lerp(_now[i], blend))
	var yaw: float = -lerp_angle(_look.x, _look.y, blend) - PI * 0.5
	var drop: float = lerpf(_drops.x, _drops.y, blend)
	var facing := Basis(Vector3.UP, yaw)
	var up := Vector3(0, 0.12, 0)
	Materials.span(_body, at[0] - up * 1.6, at[1] + up * 1.6)

	var middle: Vector3 = (at[2] + at[3]) * 0.5
	for i: int in 2:
		var foot: Vector3 = at[2 + i]
		# Standing, the pads run from knee to skate. Down, they lie along the ice.
		var hip: Vector3 = middle.lerp(foot, 0.4) + Vector3(0, 0.55, 0)
		var knee: Vector3 = (foot + Vector3(0, 0.42, 0)).lerp(middle.lerp(foot, 0.12) + facing * Vector3(0, 0, -0.10), drop)
		var toe: Vector3 = (foot + Vector3(0, -0.12, 0)).lerp(foot + (foot - middle).normalized() * 0.12, drop)
		Materials.span(_thighs[i], hip, knee)
		_lay_pad(_pads[i], knee, toe, facing * Vector3.FORWARD)
		Materials.span(_arms[i], at[4 + i * 2], at[5 + i * 2])
		_hands[i].transform = Transform3D(facing, at[5 + i * 2])
	_head.transform = Transform3D(facing, at[1] + Vector3(0, 0.40, 0) + facing * Vector3(0, 0, -0.05))
	var blade: Vector3 = middle + facing * Vector3(0.05, 0, -0.42)
	blade.y = 0.06
	Materials.span(_stick, at[7], blade)
	_stick_blade.transform = Transform3D(facing, blade)


## Stretches a flat pad between two points with its face to the front.
static func _lay_pad(pad: Node3D, from: Vector3, to: Vector3, front: Vector3) -> void:
	var along: Vector3 = to - from
	var up: Vector3 = along.normalized()
	var side: Vector3 = up.cross(front).normalized()
	pad.transform = Transform3D(Basis(side, up * (along.length() + 0.15), side.cross(up)), (from + to) * 0.5)
