extends TestCase
## The sliders, and the presets that are saved positions of them.


func test_normal_plays_like_the_tuning_file() -> void:
	var made := SimTuning.new()
	GameSettings.sliders().apply(tuning(), GameSettings.preset(GameSettings.NORMAL).picks, made)
	for name: StringName in JoinLink.tuning_names(made):
		check(is_equal_approx(made.get(name), tuning().get(name)), "Normal changes %s" % name)
	var fresh := GameSettings.new()
	check(GameSettings.style_of(fresh.rules()) == GameSettings.NORMAL, "the game does not start on Normal")


## A misspelt name or a value outside what F1 allows would go unnoticed otherwise.
func test_every_position_gives_sane_values() -> void:
	var limits: Dictionary[StringName, PackedStringArray] = {}
	for p: Dictionary in tuning().get_property_list():
		if p["hint"] == PROPERTY_HINT_RANGE:
			limits[p["name"]] = String(p["hint_string"]).split(",")
	for slider: RuleSlider in GameSettings.sliders().all:
		for name: StringName in slider.factors:
			check(limits.has(name), "%s changes %s, which does not exist" % [slider.key, name])
			check(slider.factors[name].size() == slider.steps.size(), "%s: %s has another number of steps" % [slider.key, name])
			for factor: float in slider.factors[name]:
				var value: float = float(tuning().get(name)) * factor
				check(value >= float(limits[name][0]) and value <= float(limits[name][1]), "%s puts %s at %f" % [slider.key, name, value])
		check(ResourceLoader.exists("res://assets/menu/%s.jpg" % slider.picture), "no picture for " + slider.key)


func test_presets_are_real_positions_and_never_turn_anything_off() -> void:
	for i: int in GameSettings.PRESETS.size():
		var preset: RulePreset = GameSettings.preset(i)
		check(GameSettings.sliders().good(preset.picks) and preset.refs < GameSettings.REFS.size(), preset.words + " is not valid")
		check(preset.refs > 0, preset.words + " has no referee")
		for k: int in preset.picks.size():
			check(GameSettings.sliders().all[k].steps[preset.picks[k]] != "Off", "%s turns off %s" % [preset.words, GameSettings.sliders().all[k].key])


func test_applying_twice_does_not_add_up() -> void:
	var made := SimTuning.new()
	var arcade: Array[int] = GameSettings.preset(2).picks
	GameSettings.sliders().apply(tuning(), arcade, made)
	var once: float = made.smash_force
	GameSettings.sliders().apply(tuning(), arcade, made)
	check(made.smash_force == once and once < tuning().smash_force, "smash force went from %f to %f" % [once, made.smash_force])


func test_your_own_mix_survives_trying_the_presets() -> void:
	var s := GameSettings.new()
	s.next_style(1)
	check(GameSettings.style_name(s.rules()) == "Arcade", "after Normal comes " + GameSettings.style_name(s.rules()))
	s.next_style(1)
	check(GameSettings.style_name(s.rules()) == "Sim", "an empty Custom shows up")
	s.turn_slider(1, -1)
	s.turn_refs(-1)
	var mine: Array[int] = s.rules()
	check(GameSettings.style_name(mine) == "Custom", "a mix is called " + GameSettings.style_name(mine))
	for name: String in ["Sim", "Normal", "Arcade", "Custom"]:
		s.next_style(1)
		check(GameSettings.style_name(s.rules()) == name, "%s instead of %s" % [GameSettings.style_name(s.rules()), name])
	check(s.rules() == mine, "the mix came back changed")


func test_rules_from_a_friend_with_a_wrong_slider_are_refused() -> void:
	var rules: Array[int] = GameSettings.new().rules()
	check(GameSettings.good_rules(rules), "good rules refused")
	rules[-1] = 9
	check(not GameSettings.good_rules(rules), "a position that does not exist got through")
	check(not GameSettings.good_rules([0, 2, 0, 0] as Array[int]), "rules without sliders got through")
