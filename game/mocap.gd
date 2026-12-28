class_name Mocap
extends Resource
## A captured movement on our own skeleton: how every bone is turned and where the
## hips are, thirty times a second. Made by tools/bake_mocap.gd. The files are not in
## the public repo, so everything that plays one must manage without it.

const FOLDER: String = "res://assets/private/mocap/"
const RATE: float = 30.0
## Parents before children.
const BONES: Array[StringName] = [&"hips", &"spine", &"chest", &"neck", &"head",
	&"upper_arm_L", &"forearm_L", &"hand_L", &"upper_arm_R", &"forearm_R", &"hand_R",
	&"thigh_L", &"shin_L", &"foot_L", &"thigh_R", &"shin_R", &"foot_R"]
## Where each hangs from, as a place in the list above.
const PARENTS: Array[int] = [-1, 0, 1, 2, 3, 2, 5, 6, 2, 8, 9, 0, 11, 12, 0, 14, 15]

@export var frames: int = 0
## Four numbers a bone, BONES.size() bones a frame.
@export var turns: PackedFloat32Array
@export var hips: PackedVector3Array

static var _loaded: Dictionary[String, Mocap] = {}


## Null when the file is not there.
static func take(title: String) -> Mocap:
	if not _loaded.has(title):
		var file: String = FOLDER + title + ".res"
		_loaded[title] = load(file) as Mocap if ResourceLoader.exists(file) else null
	return _loaded[title]


func length() -> float:
	return (frames - 1) / RATE


func turn(bone: int, time: float) -> Quaternion:
	var at: float = clampf(time * RATE, 0.0, frames - 1.001)
	return _turn(bone, int(at)).slerp(_turn(bone, int(at) + 1), fmod(at, 1.0))


func _turn(bone: int, frame: int) -> Quaternion:
	var i: int = (frame * BONES.size() + bone) * 4
	return Quaternion(turns[i], turns[i + 1], turns[i + 2], turns[i + 3])


func hip(time: float) -> Vector3:
	var at: float = clampf(time * RATE, 0.0, frames - 1.001)
	return hips[int(at)].lerp(hips[int(at) + 1], fmod(at, 1.0))
