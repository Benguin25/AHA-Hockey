class_name CameraRig
extends Camera3D
## End-to-end camera: behind and above your own end, always looking up the ice.

var tuning: CameraTuning
## +1 when attacking -z. The other team sees the same view from its own end.
var _behind: float = 1.0
var _focus := Vector2.ZERO


func setup(p_tuning: CameraTuning, attack_dir: float, start: Vector2) -> void:
	tuning = p_tuning
	_behind = -attack_dir
	_focus = start
	_place()


## Follows a mix of the puck and your skater, so you never lose yourself.
func follow(puck: Vector3, puck_vel: Vector3, skater: Vector2, dt: float) -> void:
	var puck_flat := Vector2(puck.x + puck_vel.x * tuning.lead_time, puck.z + puck_vel.z * tuning.lead_time)
	# Your skater must stay on screen even when the puck is far away.
	var target: Vector2 = skater + (puck_flat - skater).limit_length(tuning.puck_pull)
	_focus = _focus.lerp(target, 1.0 - exp(-tuning.follow_speed * dt))
	_place()


func _place() -> void:
	fov = tuning.field_of_view
	var z: float = minf(_focus.y * _behind + tuning.distance, tuning.furthest_back)
	var x: float = _focus.x * tuning.side_follow
	position = Vector3(x, tuning.height, z * _behind)
	var look_z: float = z - tuning.distance - tuning.look_ahead
	look_at(Vector3(x, 0.0, look_z * _behind))
