class_name PoseGlide
extends RefCounted
## Keeps a body moving through a change of pose. When one move cuts into another,
## every part carries on from where it was, at the speed it had, and settles into
## the new move, instead of being somewhere else in the next frame.

const PARTS: Array[StringName] = [&"hip", &"pelvis", &"chest", &"head", &"tip", &"grip", &"palm",
	&"foot_l", &"foot_r", &"skate_l", &"skate_r"]
## Nothing is carried on faster than this, in metres or radians a second.
const FASTEST: float = 9.0

## Seconds the change takes.
var _time: float = 0.1
var _stirred: bool = false
var _fresh: bool = false
var _started: bool = false
## Where each part was drawn and its speed, where the pose had it, and what is
## left of the difference.
var _last := PackedVector3Array()
var _speed := PackedVector3Array()
var _goal := PackedVector3Array()
var _off := PackedVector3Array()
var _off_speed := PackedVector3Array()


func _init() -> void:
	# One more for the two plain numbers of a pose.
	_last.resize(PARTS.size() + 1)
	_speed.resize(PARTS.size() + 1)
	_goal.resize(PARTS.size() + 1)
	_off.resize(PARTS.size() + 1)
	_off_speed.resize(PARTS.size() + 1)


## The next pose is another one, and it takes this long to get there.
func stir(seconds: float) -> void:
	_stirred = true
	_time = seconds


func forget() -> void:
	_started = false
	_stirred = false
	_off.fill(Vector3.ZERO)
	_off_speed.fill(Vector3.ZERO)


func settle(pose: SkaterPose, dt: float) -> void:
	if dt <= 0.0:
		return
	var rate: float = 5.0 / maxf(_time, 0.02)
	for i: int in _last.size():
		var goal: Vector3 = _read(pose, i)
		if not _started:
			_last[i] = goal
			_goal[i] = goal
			_speed[i] = Vector3.ZERO
		elif _stirred:
			_off[i] = _last[i] + _speed[i] * dt - goal
			_off_speed[i] = _speed[i]
		else:
			if _fresh:
				# Only now is it known how fast the new pose moves by itself.
				_off_speed[i] = (_off_speed[i] - (goal - _goal[i]) / dt).limit_length(FASTEST)
			# A spring that settles without swinging past.
			var pull: Vector3 = _off_speed[i] + _off[i] * rate
			var fade: float = exp(-rate * dt)
			_off[i] = (_off[i] + pull * dt) * fade
			_off_speed[i] = (_off_speed[i] - pull * rate * dt) * fade
		var drawn: Vector3 = goal + _off[i]
		_speed[i] = ((drawn - _last[i]) / dt).limit_length(FASTEST)
		_last[i] = drawn
		_goal[i] = goal
		_write(pose, i, drawn)
	_fresh = _stirred
	_stirred = false
	_started = true


func _read(pose: SkaterPose, i: int) -> Vector3:
	return pose.get(PARTS[i]) as Vector3 if i < PARTS.size() else Vector3(pose.hands_apart, pose.free, 0.0)


func _write(pose: SkaterPose, i: int, at: Vector3) -> void:
	if i == PARTS.size():
		pose.hands_apart = at.x
		pose.free = clampf(at.y, 0.0, 1.0)
		return
	if PARTS[i] in [&"foot_l", &"foot_r", &"tip"]:
		at.y = maxf(at.y, 0.0)
	pose.set(PARTS[i], at)
