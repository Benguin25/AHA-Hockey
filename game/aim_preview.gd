class_name AimPreview
extends Node3D
## Shows what the mouse would do now: a red mark on the net where a shot goes, and
## a blue line along the ice to where a pass goes.

const SHOT := Color(0.86, 0.05, 0.07)
const PASS := Color(0.0, 0.16, 0.62)
const LIFT: float = 0.03
## A shot mark while the button is down, against one that only shows where it would go.
const PRESSED: float = 1.25

var _shot: MeshInstance3D
var _spot: MeshInstance3D
var _line: MeshInstance3D
var _line_paint: ShaderMaterial


func _init() -> void:
	_shot = _mark(SHOT, 0.8)
	_spot = _mark(PASS, 0.7)
	_line_paint = ShaderMaterial.new()
	_line_paint.shader = load("res://game/shaders/pass_line.gdshader") as Shader
	var strip := PlaneMesh.new()
	_line = Materials.add(self, strip, _line_paint)
	_line.layers = IceMirror.FLAT_LAYER
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _mark(ink: Color, size: float) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/shaders/aim_mark.gdshader") as Shader
	paint.render_priority = 10
	paint.set_shader_parameter("ink", ink)
	var face := QuadMesh.new()
	face.size = Vector2(size, size)
	var mark: MeshInstance3D = Materials.add(self, face, paint)
	mark.layers = IceMirror.FLAT_LAYER
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mark


## A shot from here is at the net. With pressed, he is taking it.
func show_shot(on: bool, at: Vector3 = Vector3.ZERO, pressed: bool = false) -> void:
	_shot.visible = on
	_shot.position = at
	_shot.scale = Vector3.ONE * (PRESSED if pressed else 1.0)


## Where the mouse is on the ice.
func show_spot(on: bool, at: Vector3 = Vector3.ZERO) -> void:
	_spot.visible = on
	_spot.position = at + Vector3.UP * LIFT


## The way a pass goes, from the puck to the man or the spot it is for.
func show_pass(on: bool, from: Vector3 = Vector3.ZERO, to: Vector3 = Vector3.ZERO) -> void:
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	_line.visible = on and way.length() > 1.0
	if not _line.visible:
		return
	(_line.mesh as PlaneMesh).size = Vector2(0.16, way.length())
	_line_paint.set_shader_parameter("long", way.length())
	_line.position = Vector3(from.x + to.x, 0.0, from.z + to.z) * 0.5 + Vector3.UP * 0.015
	_line.rotation.y = atan2(-way.x, -way.z)


func hide_all() -> void:
	show_shot(false)
	show_spot(false)
	show_pass(false)
