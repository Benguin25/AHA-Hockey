class_name OfficialView
extends SkaterView
## A referee or linesman: the skater model in stripes, without a stick.

## 1 is an arm straight up: a penalty is coming.
var arm_up: bool = false
var _raised: float = 0.0


func build_official(which: int) -> void:
	build(load("res://data/officials.tres") as TeamData, which, which * 3 + 1)
	_rig.paint.set_shader_parameter("stripes", 1.0)
	_rig.paint.set_shader_parameter("armband", 1.0 if which == 0 else 0.0)
	_shaft.visible = false
	_blade.visible = false


func _bend_arms() -> void:
	_raised = _ease(_raised, 1.0 if arm_up else 0.0, 8.0, get_process_delta_time())
	var pump: float = sin(_gait.phase * TAU + 0.5) * clampf(_effort, 0.0, 1.0)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var hand := Vector3(side * 0.34, -0.42 + 0.05 * absf(pump), -0.14 - 0.24 * pump * side)
		if i == 1:
			hand = hand.lerp(Vector3(0.20, 0.62, -0.06), _raised)
		_rig.pose_arm(i, _chest, Transform3D(Basis.IDENTITY, _chest.origin + hand.rotated(Vector3.UP, _pose.chest.y * 0.6)), 1.0)
