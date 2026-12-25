class_name GoalieView
extends Node3D
## Draws a goalie. The body, pads and arms are the exact shapes that stop pucks.

var _parts: Array[MeshInstance3D] = []
var _head: Node3D
var _stick: MeshInstance3D
var _stick_blade: MeshInstance3D


func build(team: int, t: SimTuning) -> void:
	var jersey: StandardMaterial3D = Materials.flat(SkaterView.TEAM_COLOURS[team])
	var white: StandardMaterial3D = Materials.flat(Color(0.95, 0.95, 0.97))
	var tan: StandardMaterial3D = Materials.flat(Color(0.55, 0.36, 0.20))
	var dark: StandardMaterial3D = Materials.flat(Color(0.10, 0.11, 0.14))
	var radii: Array[float] = [
		t.goalie_body_radius, t.goalie_pad_radius, t.goalie_hand_radius, t.goalie_hand_radius]
	var looks: Array[StandardMaterial3D] = [jersey, white, jersey, jersey]
	for i: int in 4:
		_parts.append(Materials.add(self, Materials.cylinder(radii[i], 1.0), looks[i]))
	for i: int in [2, 3]:
		# Glove on the left, blocker on the right.
		var hand: MeshInstance3D = Materials.add(self, Materials.sphere(t.goalie_hand_radius * 1.15), tan if i == 2 else white)
		_parts.append(hand)
	_head = Node3D.new()
	add_child(_head)
	Materials.add(_head, Materials.sphere(0.17), white)
	Materials.add(_head, Materials.box(Vector3(0.20, 0.14, 0.08)), dark, Vector3(0, -0.02, -0.14))
	_stick = Materials.add(self, Materials.cylinder(0.025, 1.0), tan)
	_stick_blade = Materials.add(self, Materials.box(Vector3(0.42, 0.12, 0.05)), tan)


func show_state(now: GoalieState, t: SimTuning) -> void:
	for i: int in 4:
		Materials.span(_parts[i], now.parts[i].a, now.parts[i].b)
	_parts[4].position = now.parts[2].b
	_parts[5].position = now.parts[3].b
	var top: Vector3 = now.parts[0].b
	_head.position = top + Vector3(0, t.goalie_body_radius + 0.12, 0)
	_head.rotation.y = -now.facing - PI * 0.5
	var ahead := Vector3(now.forward().x, 0, now.forward().y) * 0.35
	var foot: Vector3 = now.to_world(0.05, 0.06) + ahead
	Materials.span(_stick, now.parts[3].b, foot)
	_stick_blade.position = foot
	_stick_blade.rotation.y = -now.facing - PI * 0.5
