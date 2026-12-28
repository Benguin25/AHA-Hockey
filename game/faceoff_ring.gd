class_name FaceoffRing
extends Node3D
## A ring on the ice that closes on the dot while the linesman holds the puck, and turns
## green when it drops: now press.

const SIZE: float = 5.0
## Metres: how big it is at the drop, and how much bigger for each second before it.
const LEAST: float = 0.55
const PER_SECOND: float = 1.15

var _paint := ShaderMaterial.new()


func build() -> void:
	_paint.shader = load("res://game/shaders/faceoff_ring.gdshader") as Shader
	_paint.set_shader_parameter("size", SIZE)
	var ground := PlaneMesh.new()
	ground.size = Vector2(SIZE, SIZE)
	var ring: MeshInstance3D = Materials.add(self, ground, _paint)
	ring.layers = IceMirror.FLAT_LAYER
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Round your own stick when it lies somewhere: go and get it.
func show_stick(s: SkaterState, on: bool, time: float) -> void:
	visible = on and s.stickless and s.stun_left == 0.0 and s.place == SkaterState.Place.ICE
	if not visible:
		return
	position = Vector3(s.stick_at.x, 0.018, s.stick_at.y)
	_paint.set_shader_parameter("radius", 1.0 + 0.12 * sin(time * 7.0))
	_paint.set_shader_parameter("least", 0.05)
	_paint.set_shader_parameter("full", 0.0)
	_paint.set_shader_parameter("tint", UiKit.GOLD)


func show_state(sim: MatchSim, on: bool, early: bool) -> void:
	visible = on
	if not on:
		return
	position = Vector3(sim.faceoff_spot.x, 0.018, sim.faceoff_spot.y)
	var dropped: bool = sim.faceoff_timer <= 0.0
	_paint.set_shader_parameter("radius", minf(LEAST + PER_SECOND * maxf(sim.faceoff_timer, 0.0), SIZE * 0.47))
	_paint.set_shader_parameter("least", LEAST)
	_paint.set_shader_parameter("full", 1.0 if dropped and not early else 0.0)
	_paint.set_shader_parameter("tint", UiKit.RED if early else UiKit.GREEN if dropped else UiKit.GOLD)
