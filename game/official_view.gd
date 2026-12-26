class_name OfficialView
extends SkaterView
## A referee, a linesman or one of the rink crew: the skater model without a stick.

## 1 is an arm straight up: a penalty is coming.
var arm_up: bool = false
var _raised: float = 0.0
## 1 is bent right over, holding the puck above the dot.
var stoop: float = 0.0
var _stooped: float = 0.0
## Where each hand is in the world, and how much it is really there.
var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var held: Array[float] = [0.0, 0.0]


func build_official(which: int) -> void:
	build(load("res://data/officials.tres") as TeamData, which, which * 3 + 1)
	_rig.paint.set_shader_parameter("stripes", 1.0)
	_rig.paint.set_shader_parameter("armband", 1.0 if which == 0 else 0.0)
	_shaft.visible = false
	_blade.visible = false


## The men who put new glass in.
func build_crew(which: int) -> void:
	build(load("res://data/crew.tres") as TeamData, which, which * 2 + 3)
	_shaft.visible = false
	_blade.visible = false


func stooped() -> float:
	return _stooped


func _lay_moves(now: SkaterState, t: SimTuning, dt: float) -> void:
	super._lay_moves(now, t, dt)
	_stooped = _ease(_stooped, stoop, 7.0, dt)
	if _stooped > 0.01:
		_pose.pull(&"hip", Vector3(0.0, 0.80, 0.20), _stooped)
		_pose.pull(&"pelvis", Vector3(0.55, 0.0, 0.0), _stooped)
		_pose.pull(&"chest", Vector3(1.02, 0.18, 0.0), _stooped)
		_pose.pull(&"head", Vector3(0.10, 0.0, 0.0), _stooped)
		_pose.pull(&"foot_l", Vector3(-0.27, 0.0, 0.02), _stooped)
		_pose.pull(&"foot_r", Vector3(0.27, 0.0, 0.02), _stooped)


func _bend_arms() -> void:
	_raised = _ease(_raised, 1.0 if arm_up else 0.0, 8.0, get_process_delta_time())
	var pump: float = sin(_gait.phase * TAU + 0.5) * clampf(_effort, 0.0, 1.0)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var hand := Vector3(side * 0.34, -0.42 + 0.05 * absf(pump), -0.14 - 0.24 * pump * side)
		if i == 1:
			hand = hand.lerp(Vector3(0.20, 0.62, -0.06), _raised)
		if i == 0:
			# The other hand rests on his knee.
			hand = hand.lerp(Vector3(-0.16, -0.46, -0.16), _stooped)
		var at: Vector3 = _chest.origin + hand.rotated(Vector3.UP, _pose.chest.y * 0.6)
		if held[i] > 0.0:
			at = at.lerp(global_transform.affine_inverse() * hands[i], held[i])
		_rig.pose_arm(i, _chest, Transform3D(Basis.IDENTITY, at), 1.0)
