class_name TuningStore
extends RefCounted
## Loads and saves tuning files. Running from the project folder, saves go to
## tuning/*.tres. An exported .exe cannot write inside itself, so it keeps its
## own copy in the user folder instead.


static func load_tuning(file: String) -> Resource:
	var saved: String = _save_path(file)
	if saved != _shipped_path(file) and FileAccess.file_exists(saved):
		var own: Resource = ResourceLoader.load(saved, "", ResourceLoader.CACHE_MODE_IGNORE)
		if own != null:
			return own
	return load_shipped(file)


static func load_shipped(file: String) -> Resource:
	return ResourceLoader.load(_shipped_path(file), "", ResourceLoader.CACHE_MODE_IGNORE)


static func save_tuning(res: Resource, file: String) -> Error:
	var copy: Resource = res.duplicate()
	return ResourceSaver.save(copy, _save_path(file))


static func save_location() -> String:
	return "tuning/" if OS.has_feature("editor") else ProjectSettings.globalize_path("user://")


static func _shipped_path(file: String) -> String:
	return "res://tuning/" + file


static func _save_path(file: String) -> String:
	return _shipped_path(file) if OS.has_feature("editor") else "user://" + file
