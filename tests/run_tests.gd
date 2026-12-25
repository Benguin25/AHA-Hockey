extends SceneTree
## Headless test runner: runs every tests/test_*.gd, or just the files named
## after "--" ("test_x.gd", or "test_x.gd:test_method" for a single one). Exit code 1 on any failure.


func _initialize() -> void:
	var failed: int = 0
	var count: int = 0
	var only: Dictionary[String, String] = {}
	for arg: String in OS.get_cmdline_user_args():
		only[arg.get_slice(":", 0)] = arg.get_slice(":", 1) if ":" in arg else ""
	for file: String in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd") or file == "test_case.gd":
			continue
		if not only.is_empty() and not only.has(file):
			continue
		var script: GDScript = load("res://tests/" + file) as GDScript
		if script == null or not script.can_instantiate():
			print("FAIL  %s does not load" % file)
			failed += 1
			continue
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_") or only.get(file, "") not in ["", method_name]:
				continue
			var case: TestCase = script.new() as TestCase
			var started: int = Time.get_ticks_msec()
			case.call(method_name)
			count += 1
			var took: int = Time.get_ticks_msec() - started
			if case.failures.is_empty():
				print("ok    %s  (%d ms)" % [method_name, took])
			else:
				failed += 1
				print("FAIL  %s  (%d ms)" % [method_name, took])
				for message: String in case.failures:
					print("      " + message)
	print("%d tests, %d failed" % [count, failed])
	quit(1 if failed > 0 or count == 0 else 0)
