class_name MocapClip
extends RefCounted
## A Mixamo FBX put onto our 17 bones, for tools/bake_mocap.gd.
## Turns are carried over bone by bone, measured from both resting poses, and the
## hips move in proportion to the length of the legs.

## Ours, theirs, and for the limbs the joint that shows which way the bone points.
const PAIRS: Array[Array] = [
	[&"hips", "Hips"], [&"spine", "Spine"], [&"chest", "Spine2"], [&"neck", "Neck"], [&"head", "Head"],
	[&"upper_arm_L", "LeftArm", &"forearm_L", "LeftForeArm"], [&"forearm_L", "LeftForeArm", &"hand_L", "LeftHand"], [&"hand_L", "LeftHand"],
	[&"upper_arm_R", "RightArm", &"forearm_R", "RightForeArm"], [&"forearm_R", "RightForeArm", &"hand_R", "RightHand"], [&"hand_R", "RightHand"],
	[&"thigh_L", "LeftUpLeg", &"shin_L", "LeftLeg"], [&"shin_L", "LeftLeg", &"foot_L", "LeftFoot"], [&"foot_L", "LeftFoot"],
	[&"thigh_R", "RightUpLeg", &"shin_R", "RightLeg"], [&"shin_R", "RightLeg", &"foot_R", "RightFoot"], [&"foot_R", "RightFoot"]]
## They face the other way.
const AROUND := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))

var length: float = 0.0
var node: Node3D
var _player: AnimationPlayer
var _bones: Skeleton3D
var _title: StringName
var _found: Dictionary[String, int] = {}
## Where he stands and is at rest never changes, so it is worked out once.
var _resting: Dictionary[String, Transform3D] = {}


func _init(file: String, parent: Node) -> void:
	var document := FBXDocument.new()
	var state := FBXState.new()
	var error: Error = document.append_from_file(ProjectSettings.globalize_path(file), state)
	assert(error == OK, "Cannot read " + file)
	node = document.generate_scene(state, 60.0) as Node3D
	parent.add_child(node)
	node.visible = false
	_bones = node.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_player = node.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	# Some files also hold an empty "Take 001".
	_title = &"mixamo_com"
	assert(_player.has_animation(_title), "No captured movement in " + file)
	length = _player.get_animation(_title).length
	_player.play(_title)
	_player.pause()


func _index(theirs: String) -> int:
	if _found.has(theirs):
		return _found[theirs]
	for i: int in _bones.get_bone_count():
		if _bones.get_bone_name(i).trim_prefix("mixamorig").trim_prefix("_").trim_prefix(":") == theirs:
			_found[theirs] = i
			return i
	push_error("No bone " + theirs)
	return -1


func _at(theirs: String, resting: bool) -> Transform3D:
	if resting and _resting.has(theirs):
		return _resting[theirs]
	var i: int = _index(theirs)
	var pose: Transform3D = _bones.get_bone_global_rest(i) if resting else _bones.get_bone_global_pose(i)
	pose = _bones.global_transform * pose
	pose = Transform3D(AROUND * pose.basis.orthonormalized(), AROUND * pose.origin)
	if resting:
		_resting[theirs] = pose
	return pose


## Puts the whole man in the pose at this moment.
func pose(rig: PlayerRig, time: float) -> void:
	_player.seek(clampf(time, 0.0, length - 0.001), true)
	var turns: Dictionary[StringName, Basis] = {}
	var bent := Basis.IDENTITY
	for pair: Array in PAIRS:
		var theirs: String = pair[1]
		# Our arms hang, theirs are straight out: bring ours to theirs first.
		if pair.size() > 2:
			var ours: Vector3 = (rig.rest[pair[2]] - rig.rest[pair[0]]).normalized()
			var other: Vector3 = (_at(pair[3], true).origin - _at(theirs, true).origin).normalized()
			bent = Basis(Quaternion(ours, other))
		elif not String(pair[0]).begins_with("hand"):
			bent = Basis.IDENTITY
		turns[pair[0]] = _at(theirs, false).basis * _at(theirs, true).basis.transposed() * bent
	var size: float = rig.rest[&"hips"].y / _at("Hips", true).origin.y
	var moved: Vector3 = (_at("Hips", false).origin - _at("Hips", true).origin) * size
	var places: Dictionary[StringName, Vector3] = {&"hips": rig.rest[&"hips"] + moved}
	var parents: Dictionary[StringName, StringName] = {&"spine": &"hips", &"chest": &"spine", &"neck": &"chest", &"head": &"neck"}
	for word: String in ["_L", "_R"]:
		parents[StringName("upper_arm" + word)] = &"chest"
		parents[StringName("forearm" + word)] = StringName("upper_arm" + word)
		parents[StringName("hand" + word)] = StringName("forearm" + word)
		parents[StringName("thigh" + word)] = &"hips"
		parents[StringName("shin" + word)] = StringName("thigh" + word)
		parents[StringName("foot" + word)] = StringName("shin" + word)
	for pair: Array in PAIRS:
		var bone: StringName = pair[0]
		if parents.has(bone):
			places[bone] = places[parents[bone]] + turns[parents[bone]] * rig.offset(parents[bone], bone)
	# Our skates touch the ice whenever his shoes touch the floor.
	var low: float = minf(places[&"foot_L"].y - rig.rest[&"foot_L"].y, places[&"foot_R"].y - rig.rest[&"foot_R"].y)
	var wanted: float = maxf(minf(_at("LeftFoot", false).origin.y - _at("LeftFoot", true).origin.y,
		_at("RightFoot", false).origin.y - _at("RightFoot", true).origin.y) * size, 0.0)
	for pair: Array in PAIRS:
		rig.set_bone(pair[0], turns[pair[0]], places[pair[0]] + Vector3.UP * (wanted - low))
