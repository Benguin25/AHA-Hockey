extends SceneTree
## Plays AI-vs-AI games at full speed and writes one JSON file per batch.
## Use tools/ai_games.ps1, which runs several of these at once.
## Args after "--": first_seed count team0_level team1_level out_file

const MATCH := "res://tuning/match.tres"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args[0] == "report":
		quit(0 if AiReport.print_report(args.slice(1)) else 1)
		return
	var levels: Array[AiLevel] = [_level(args[2]), _level(args[3])]
	var games: Array[Dictionary] = []
	for i: int in int(args[1]):
		games.append(_play(int(args[0]) + i, levels))
	FileAccess.open(args[4], FileAccess.WRITE).store_string(JSON.stringify(games))
	quit(0)


static func _level(name: String) -> AiLevel:
	return load("res://tuning/ai_%s.tres" % name) as AiLevel


static func _play(seed_value: int, levels: Array[AiLevel]) -> Dictionary:
	var sim := MatchSim.new(load("res://tuning/rink.tres") as RinkSpec, load("res://tuning/sim.tres") as SimTuning,
		load(MATCH) as MatchConfig, seed_value, levels, load("res://tuning/ai.tres") as AiTuning)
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
		"freezes": stats.freezes, "one_timers": stats.one_timers,
		"bobbles": stats.bobbles, "deflections": stats.deflections, "body_hits": stats.body_hits, "still": stats.longest_still,
		"carried": stats.carried_time, "loose": stats.loose_time, "possessions": stats.possessions,
		"shot_distances": stats.shot_distances,
		"bad": stats.bad_numbers, "goals": stats.goals,
	}
