extends SceneTree
## Plays AI-vs-AI games at full speed and writes one JSON file per batch.
## Use tools/ai_games.ps1, which runs several of these at once.
## Args after "--": first_seed count team0_level team1_level out_file

## Add "five" at the end for 5-on-5 on the wide rink.
static var five: bool = false
## "style=sim" or "style=arcade" anywhere plays with that preset.
## After that "left" makes team 0 all lefties and team 1 all righties, and "right" has no lefties.
static var hands: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args[0] == "report":
		quit(0 if AiReport.print_report(args.slice(1)) else 1)
		return
	five = args.has("five")
	hands = "left" if args.has("left") else "right" if args.has("right") else ""
	var levels: Array[AiLevel] = [_level(args[2]), _level(args[3])]
	var games: Array[Dictionary] = []
	for i: int in int(args[1]):
		games.append(_play(int(args[0]) + i, levels))
	FileAccess.open(args[4], FileAccess.WRITE).store_string(JSON.stringify(games))
	quit(0)


static func _style() -> RulePreset:
	for i: int in GameSettings.PRESETS.size():
		if OS.get_cmdline_user_args().has("style=" + GameSettings.preset(i).words.to_lower()):
			return GameSettings.preset(i)
	return GameSettings.preset(GameSettings.NORMAL)


## "ai.mark_near=4" or "sim.wrist_error=1" tries a value without touching the files.
static func _try_out(ai: AiTuning, tuning: SimTuning) -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("ai.") or arg.begins_with("sim."):
			var into: Resource = ai if arg.begins_with("ai.") else tuning
			var key: String = arg.get_slice("=", 0).get_slice(".", 1)
			assert(key in into, "No such value: " + key)
			into.set(key, float(arg.get_slice("=", 1)))


static func _level(name: String) -> AiLevel:
	return load("res://tuning/ai_%s.tres" % name) as AiLevel


static func _play(seed_value: int, levels: Array[AiLevel]) -> Dictionary:
	var config: MatchConfig = load("res://tuning/match_5.tres" if five else "res://tuning/match.tres") as MatchConfig
	var style: RulePreset = _style()
	config.ref_strictness = GameSettings.strictness(style.refs)
	config.powerups = style.powerups
	config.chaos = style.chaos / float(RuleSlider.MOST)
	var tuning := SimTuning.new()
	GameSettings.sliders().apply(load("res://tuning/sim.tres") as SimTuning, style.picks, tuning)
	var ai: AiTuning = load(config.ai_file) as AiTuning
	_try_out(ai, tuning)
	var sim := MatchSim.new(load(config.rink_file) as RinkSpec, tuning, config, seed_value, levels, ai)
	if hands != "right":
		var both: Array[PackedInt32Array] = []
		for name: String in ["krackers", "hotwings"]:
			both.append((load("res://data/teams/%s.tres" % name) as TeamData).lefties)
		if hands == "left":
			# Everybody on team 0 against nobody on team 1, to see whether it is fair.
			both = [PackedInt32Array(range(20)), PackedInt32Array()]
		sim.set_lefties(both)
	# "teams=fryers,hotwings" plays with the players of those teams instead of average ones.
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("teams="):
			var all: Array[Array] = []
			var keepers: Array[PackedInt32Array] = []
			for name: String in arg.trim_prefix("teams=").split(","):
				var kit: TeamData = load("res://data/teams/%s.tres" % name) as TeamData
				all.append(kit.all_skills())
				keepers.append(kit.goalie_skills)
			sim.set_skills(all, keepers)
	if "lines" in OS.get_cmdline_user_args():
		# As in Be a Pro: three lines each, average men unless there are teams.
		ProLines.fit(config)
		sim = MatchSim.new(sim.rink, tuning, config, seed_value, levels, ai)
		var average: Array[PackedInt32Array] = []
		for man: int in config.dressed:
			average.append(PackedInt32Array([75, 75, 75, 75, 75, 75]))
		sim.set_skills([average, average], [PackedInt32Array([75, 75, 75]), PackedInt32Array([75, 75, 75])])
		var backs := PackedInt32Array([12, 13, 14, 15, 16, 17])
		sim.set_lines([ProLines.draw_up(average, backs, config.skaters_team_0), ProLines.draw_up(average, backs, config.skaters_team_1)])
	var stats := MatchStats.new()
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	# Longest possible game plus plenty of whistles.
	var limit: int = 60 * 60 * 40
	while sim.phase != MatchSim.Phase.OVER and sim.tick_count < limit:
		sim.tick(inputs)
		stats.update(sim)
	return {
		"seed": seed_value, "score": sim.score, "finished": sim.phase == MatchSim.Phase.OVER,
		"overtime": sim.is_overtime(), "minutes": sim.tick_count / 3600.0,
		"shots": stats.shots, "on_goal": stats.on_goal, "saves": stats.saves,
		"passes": stats.passes, "passes_done": stats.passes_done, "hits": stats.hits,
		"knock_downs": stats.knock_downs, "steals": stats.steals, "faceoffs": stats.faceoffs,
		"freezes": stats.freezes, "holds": stats.holds, "goalie_passes": stats.goalie_passes, "one_timers": stats.one_timers,
		"bobbles": stats.bobbles, "deflections": stats.deflections, "body_hits": stats.body_hits, "blocks": stats.blocks, "still": stats.longest_still,
		"offsides": stats.offsides, "icings": stats.icings, "penalties": stats.penalties, "power_play_goals": stats.power_play_goals, "short_goals": stats.short_goals,
		"kinds": stats.penalty_kinds, "moments": stats.moments, "solo_tries": stats.solo_tries, "solo_goals": stats.solo_goals, "shootout": sim.shootout != null,
		"carried": stats.carried_time, "loose": stats.loose_time, "possessions": stats.possessions,
		"shot_distances": stats.shot_distances,
		"bad": stats.bad_numbers, "goals": stats.goals,
	}
