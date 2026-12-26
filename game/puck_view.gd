class_name PuckView
extends Node3D
## Draws the puck a little oversized, with a ring under it so it reads from far away.

const DRAW_SCALE: float = 1.5

var _disc: MeshInstance3D
var _ring: MeshInstance3D


func build(t: SimTuning) -> void:
	_disc = Materials.add(self, Materials.cylinder(t.puck_radius, t.puck_half_height * 2.0),
		Materials.flat(Color(0.02, 0.02, 0.03), 0.5))
	_disc.scale = Vector3.ONE * DRAW_SCALE
	_ring = Materials.add(self, Materials.ring(0.21, 0.28), Materials.marker(Color(1.0, 0.42, 0.02, 0.95)))
	# Drawn over everything, so a crowd in front of the net never hides the puck.
	(_ring.material_override as StandardMaterial3D).no_depth_test = true
	_ring.scale.y = 0.05
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func show_state(before: PuckState, now: PuckState, blend: float) -> void:
	var at: Vector3 = before.pos.lerp(now.pos, blend)
	_disc.position = at
	_disc.position.y = at.y * DRAW_SCALE if at.y < 0.05 else at.y
	_ring.position = Vector3(at.x, 0.014, at.z)
