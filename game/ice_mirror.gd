class_name IceMirror
extends SubViewport
## What the ice reflects: the men, the nets and the boards, drawn a second time
## by a camera that is as far under the ice as the real one is above it. The ice
## shader lays the picture over itself. The lamps are not in it: those the
## shader works out for itself.

## On the ice's own layer nothing is mirrored: the ice itself, and marks that lie on it.
const FLAT_LAYER: int = 4
## Its picture is this much smaller than the screen. Ice is a soft mirror anyway.
const SCALE: float = 0.5

var _eye := Camera3D.new()
var _ice: ShaderMaterial
var _on: bool = false


func build(ice: ShaderMaterial, light: Environment) -> void:
	_ice = ice
	# After everything else has moved its camera.
	process_priority = 100
	transparent_bg = true
	# The ice wants plain light, not finished colours.
	use_hdr_2d = true
	msaa_3d = Viewport.MSAA_DISABLED
	mesh_lod_threshold = 4.0
	var plain: Environment = light.duplicate() as Environment
	plain.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	plain.tonemap_exposure = 1.0
	plain.ssao_enabled = false
	plain.glow_enabled = false
	plain.adjustment_enabled = false
	_eye.environment = plain
	_eye.cull_mask = ArenaLight.ICE_LAYER
	add_child(_eye)
	_ice.set_shader_parameter("mirror", get_texture())
	turn_on(false)


func turn_on(on: bool) -> void:
	_on = on
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_ice.set_shader_parameter("mirrored", 1.0 if on else 0.0)


func _process(_delta: float) -> void:
	if not _on:
		return
	var view: Viewport = get_parent().get_viewport()
	var seen_by: Camera3D = view.get_camera_3d()
	if seen_by == null:
		return
	var wanted := Vector2i((view.get_visible_rect().size * SCALE).max(Vector2(16, 16)))
	if view is Window:
		wanted = Vector2i((Vector2((view as Window).size) * SCALE).max(Vector2(16, 16)))
	if size != wanted:
		size = wanted
	_eye.current = true
	_eye.fov = seen_by.fov
	_eye.keep_aspect = seen_by.keep_aspect
	_eye.near = seen_by.near
	_eye.far = seen_by.far
	_eye.global_transform = flipped(seen_by.get_camera_transform())


## The same view from under the ice. A true mirror image would turn the camera
## inside out, so its up is turned over too: the picture is upside down, and
## the shader reads it that way.
static func flipped(eye: Transform3D) -> Transform3D:
	var over := Vector3(1, -1, 1)
	var turn: Basis = eye.basis.orthonormalized()
	return Transform3D(Basis(turn.x * over, -(turn.y * over), turn.z * over), eye.origin * over)
