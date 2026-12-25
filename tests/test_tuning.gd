extends TestCase


func test_saved_values_are_inside_their_slider_ranges() -> void:
	# Also catches a value missing from the file, which would load as 0.
	for path: String in [SIM_TUNING, "res://tuning/camera.tres"]:
		var res: Resource = load(path)
		for p: Dictionary in res.get_property_list():
			if p["hint"] != PROPERTY_HINT_RANGE or not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var parts: PackedStringArray = String(p["hint_string"]).split(",")
			var value: float = res.get(p["name"])
			check(value >= float(parts[0]) and value <= float(parts[1]),
				"%s %s = %f is outside %s" % [path, p["name"], value, p["hint_string"]])


func test_team_size_comes_from_data() -> void:
	var config := MatchConfig.new()
	config.skaters_team_0 = 5
	config.skaters_team_1 = 4
	config.line_spacing = 3.0
	config.start_back = 4.0
	var sim := MatchSim.new(rink(), tuning(), config, 1)
	var inputs: Array[SkaterInput] = []
	for i: int in 9:
		inputs.append(SkaterInput.new())
	for i: int in 120:
		sim.tick(inputs)
	check(sim.skaters.size() == 9, "expected 9 skaters")


func test_saved_tuning_reads_back_the_same() -> void:
	for path: String in [SIM_TUNING, "res://tuning/camera.tres"]:
		var res: Resource = load(path).duplicate()
		var names: Array[String] = []
		for p: Dictionary in res.get_property_list():
			if p["hint"] == PROPERTY_HINT_RANGE and int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				names.append(p["name"])
				res.set(p["name"], float(res.get(p["name"])) * 1.01)
		var temp := "user://test_tuning.tres"
		check(ResourceSaver.save(res, temp) == OK, "save failed")
		var back: Resource = ResourceLoader.load(temp, "", ResourceLoader.CACHE_MODE_IGNORE)
		for n: String in names:
			check(is_equal_approx(float(back.get(n)), float(res.get(n))), "%s changed on saving" % n)
		DirAccess.remove_absolute(temp)
