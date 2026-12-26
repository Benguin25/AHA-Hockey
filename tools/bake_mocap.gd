extends SceneTree
## Puts every FBX in assets/private/mixamo on our skeleton and saves the result in
## assets/mocap, where the game and the Windows build find it.
## Run: bash tools/bake_mocap.sh (or with -- NUMBER OF for one share of the files)

const FROM: String = "res://assets/private/mixamo/"
## Clips that start in the air, brought down: seconds, and metres lower.
const LOWER: Dictionary[String, Array] = {
	"stylish_flip": [[0.0, 2.45], [0.2, 1.77], [0.35, 1.9], [0.5, 1.95], [0.7, 1.7], [0.9, 1.45], [1.0, 1.1], [1.1, 0.65], [1.2, 0.2], [1.3, 0.0]]}


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	await process_frame
	var share: PackedStringArray = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Mocap.FOLDER))
	var holder := Node3D.new()
	root.add_child(holder)
	var rig := PlayerRig.new(holder, "res://assets/models/skater.glb", SkaterView.team_data(0), 0, 0)
	var files: PackedStringArray = DirAccess.get_files_at(FROM)
	for number: int in files.size():
		var file: String = files[number]
		if not file.ends_with(".fbx") or (share.size() == 2 and number % int(share[1]) != int(share[0])):
			continue
		var title: String = file.get_basename().to_lower().replace(" ", "_")
		var clip := MocapClip.new(FROM + file, holder)
		var move := Mocap.new()
		move.frames = int(clip.length * Mocap.RATE) + 1
		for frame: int in move.frames:
			clip.pose(rig, frame / Mocap.RATE)
			move.hips.append(rig.place_of(&"hips") - Vector3(0.0, _lower(title, frame / Mocap.RATE), 0.0))
			for bone: StringName in Mocap.BONES:
				var q: Quaternion = rig.pose_of(bone).get_rotation_quaternion()
				move.turns.append_array([q.x, q.y, q.z, q.w])
		var error: Error = ResourceSaver.save(move, Mocap.FOLDER + title + ".res", ResourceSaver.FLAG_COMPRESS)
		print("%-26s %5.2f s  %s" % [title, move.length(), error_string(error)])
		clip.node.queue_free()
	quit()


static func _lower(title: String, time: float) -> float:
	if not LOWER.has(title):
		return 0.0
	return SkaterMoves.Move.at(LOWER[title], time)
