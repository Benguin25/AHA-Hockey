class_name PuckView
extends Node3D
## Draws the puck a little oversized, with a halo round it so it reads from far away.

const DRAW_SCALE: float = 1.5

var _disc: MeshInstance3D
var _ring: MeshInstance3D


func build(t: SimTuning) -> void:
	_disc = Materials.add(self, Materials.cylinder(t.puck_radius, t.puck_half_height * 2.0),
		Materials.flat(Color(0.02, 0.02, 0.03), 0.5))
	_disc.scale = Vector3.ONE * DRAW_SCALE
	# Drawn over everything, so a crowd in front of the net never hides the puck.
	var halo := ShaderMaterial.new()
	halo.shader = load("res://game/shaders/puck_mark.gdshader") as Shader
	var ground := PlaneMesh.new()
	ground.size = Vector2(0.86, 0.86)
	_ring = Materials.add(self, ground, halo)
	_ring.layers = IceMirror.FLAT_LAYER
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Its radius and half its height as it is drawn.
static func size_of(t: SimTuning) -> Vector2:
	return Vector2(t.puck_radius, t.puck_half_height) * DRAW_SCALE


func show_mark(on: bool) -> void:
	_ring.visible = on


## Where it was drawn last.
func spot() -> Vector3:
	return _disc.position


func show_state(at: Vector3) -> void:
	_disc.position = at
	_disc.position.y = at.y * DRAW_SCALE if at.y < 0.05 else at.y
	_ring.position = Vector3(at.x, 0.014, at.z)
