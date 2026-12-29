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
			for at: int in range(0, RuleSlider.MOST + 1, GameSettings.STEP):
				var value: float = float(tuning().get(name)) * slider.factor(name, at)
				check(value >= float(limits[name][0]) and value <= float(limits[name][1]), "%s at %d puts %s at %f" % [slider.key, at, name, value])
			check(slider.factor(name, 0) != slider.factor(name, 100) or slider.factors[name].size() > 3, "%s does nothing to %s" % [slider.key, name])
		check(ResourceLoader.exists("res://assets/menu/%s.jpg" % slider.picture), "no picture for " + slider.key)


func test_presets_are_real_positions_and_never_turn_anything_off() -> void:
	for i: int in GameSettings.PRESETS.size():
		var preset: RulePreset = GameSettings.preset(i)
		check(GameSettings.sliders().good(preset.picks) and preset.refs <= RuleSlider.MOST, preset.words + " is not valid")
		check(preset.refs > 0, preset.words + " has no referee")
		for k: int in preset.picks.size():
			check(preset.picks[k] > 0, "%s turns off %s" % [preset.words, GameSettings.sliders().all[k].key])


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
	rules[-1] = 101
	check(not GameSettings.good_rules(rules), "a position that does not exist got through")
	check(not GameSettings.good_rules([0, 2, 0, 0] as Array[int]), "rules without sliders got through")


func test_old_settings_keep_their_place() -> void:
	var file := ConfigFile.new()
	file.set_value("rules", "refs", 1)
	for key: String in ["hits", "glass", "over", "injuries", "goalie", "speed"]:
		file.set_value("sliders", key, {"hits": 2, "glass": 3, "over": 3, "injuries": 2, "goalie": 3, "speed": 2}[key])
	var s := GameSettings.new()
	s._read_sliders(file)
	check(GameSettings.style_name(s.rules()) == "Arcade", "Arcade from before is now " + GameSettings.style_name(s.rules()))
	file.set_value("sliders", "glass", 77)
	s._read_sliders(file)
	check(GameSettings.sliders().good(s.picks), "a strange position got through")


func test_more_goalie_skill_makes_better_goalies() -> void:
	var made := SimTuning.new()
	var picks: Array[int] = GameSettings.preset(GameSettings.NORMAL).picks.duplicate()
	var which: int = -1
	for i: int in picks.size():
		if GameSettings.sliders().all[i].key == "saves":
			which = i
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var before: float = INF
	for at: int in [0, 50, 100]:
		picks[which] = at
		GameSettings.sliders().apply(tuning(), picks, made)
		var level: AiLevel = Skills.goalie_level(pro, PackedInt32Array(), made)
		check(level.goalie_reaction < before, "no quicker at %d" % at)
		before = level.goalie_reaction


func test_a_named_preset_keeps_everything_and_survives_the_file() -> void:
	var s := GameSettings.new()
	s.players = 1
	s.minutes = 8
	s.icing[1] = false
	s.sitting_time = 75
	s.set_slider(2, 90)
	s.set_late_hits(MatchConfig.LateHits.ALL)
	check(s.save_style("Friday Night") and s.style_here() == "Friday Night", "it is called " + s.style_here())
	var mine: Array[int] = s.rules()
	s.take_style(GameSettings.NORMAL)
	s.minutes = 4
	s.players = 0
	s.sitting_time = 35
	check(s.style_here() == "Normal", "Normal is called " + s.style_here())
	s.take_style(3)
	check(s.rules() == mine and s.minutes == 8, "it came back changed")
	for name: String in ["", "  ", "normal", "Custom"]:
		check(not s.save_style(name), "'%s' was taken" % name)
	check(s.save_style("friday night") and s.saved.size() == 1, "the same name twice")
	for i: int in GameSettings.MOST_SAVED + 3:
		s.set_slider(0, i * 5)
		s.save_style("P%d" % i)
	check(s.saved.size() == GameSettings.MOST_SAVED, "%d presets" % s.saved.size())
	var file := ConfigFile.new()
	s.put_presets(file)
	file.set_value("presets", "preset_4", {"name": "Broken", "minutes": 4, "rules": {"refs": 700}})
	file.set_value("presets", "preset_5", "nonsense")
	var back := GameSettings.new()
	back._read_saved(file)
	check(back.saved.size() == GameSettings.MOST_SAVED - 2, "%d came back" % back.saved.size())
	check(back.saved[0].rules == mine and back.saved[0].minutes == 8, "not the same after the file")


func test_the_penalty_slider_is_real_seconds() -> void:
	var s := GameSettings.new()
	for seconds: int in [10, 35, 120]:
		s.sitting_time = seconds
		for minutes: int in [2, 10]:
			s.minutes = minutes
			var sim: MatchSim = match_sim(1, s.config())
			check(Referee.length_of(sim, false) == seconds, "%.0f instead of %d" % [Referee.length_of(sim, false), seconds])
