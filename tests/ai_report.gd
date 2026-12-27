class_name AiReport
extends RefCounted
## Adds up the batches from ai_games.gd and prints them next to the targets.


## Returns false if a game crashed, never finished or broke a number.
static func print_report(files: PackedStringArray) -> bool:
	var games: Array = []
	for file: String in files:
		var text: String = FileAccess.get_file_as_string(file)
		if text.is_empty():
			print("MISSING BATCH (crashed?): " + file)
			return false
		games.append_array(JSON.parse_string(text) as Array)
	var n: float = games.size()
	var totals: Dictionary[String, float] = {}
	for key: String in ["shots", "on_goal", "saves", "passes", "passes_done", "hits", "knock_downs", "steals", "blocks"]:
		totals[key] = 0.0
		for g: Dictionary in games:
			totals[key] += float(g[key][0]) + float(g[key][1])
	var wins: Array[int] = [0, 0]
	var by_team: Array[float] = [0.0, 0.0]
	var most: int = 0
	var ties: int = 0
	var overtimes: int = 0
	var still: float = 0.0
	var bad: int = 0
	var unfinished: int = 0
	var minutes: float = 0.0
	var freezes: float = 0.0
	var one_timers: float = 0.0
	var goals: Array = []
	for g: Dictionary in games:
		var a: int = int(g["score"][0])
		var b: int = int(g["score"][1])
		by_team[0] += a
		by_team[1] += b
		most = maxi(most, maxi(a, b))
		if a == b:
			ties += 1
		else:
			wins[0 if a > b else 1] += 1
		overtimes += int(g["overtime"])
		still = maxf(still, g["still"])
		bad += int(g["bad"])
		unfinished += int(not g["finished"])
		minutes += g["minutes"]
		freezes += g["freezes"]
		one_timers += g["one_timers"]
		goals.append_array(g["goals"])
	print("%d games, %.1f real minutes each, %d to overtime" % [n, minutes / n, overtimes])
	print("  wins %d / %d, ties %d, team goals %.2f / %.2f, most by one team %d" % [
		wins[0], wins[1], ties, by_team[0] / n, by_team[1] / n, most])
	_line("goals per team", (by_team[0] + by_team[1]) / n / 2.0, 3.0, 6.0)
	_line("save percentage", 100.0 * totals["saves"] / maxf(totals["on_goal"], 1.0), 78.0, 88.0)
	_line("pass completion", 100.0 * totals["passes_done"] / maxf(totals["passes"], 1.0), 65.0, 80.0)
	_line("longest puck still", still, 0.0, 3.0)
	print("  per team per game: %.1f shots, %.1f on goal, %.1f passes, %.1f hits (%.1f knock-downs), %.1f steals" % [
		totals["shots"] / n / 2, totals["on_goal"] / n / 2, totals["passes"] / n / 2,
		totals["hits"] / n / 2, totals["knock_downs"] / n / 2, totals["steals"] / n / 2])
	var holds: float = 0.0
	var passed_on: float = 0.0
	for g: Dictionary in games:
		holds += g["holds"]
		passed_on += g["goalie_passes"]
	print("  per game: goalies held it %.1f times and passed %.1f" % [holds / n, passed_on / n])
	print("  per game: %.1f freezes, %.1f one-timers.  bad numbers %d, unfinished %d" % [
		freezes / n, one_timers / n, bad, unfinished])
	var loose: Array[float] = [0.0, 0.0, 0.0]
	for g: Dictionary in games:
		loose[0] += g["bobbles"]
		loose[1] += g["deflections"]
		loose[2] += g["body_hits"]
	print("  per game: %.1f bobbled passes, %.1f deflections, %.1f off a body.  shots blocked per team: %.1f" % [loose[0] / n, loose[1] / n, loose[2] / n, totals["blocks"] / n / 2])
	_calls(games)
	_moments(games)
	_flow(games)
	_goal_table(goals)
	return bad == 0 and unfinished == 0


## What the referee did.
static func _calls(games: Array) -> void:
	var sums: Dictionary[String, float] = {}
	for key: String in ["penalties", "power_play_goals", "short_goals", "solo_tries", "solo_goals"]:
		sums[key] = 0.0
		for g: Dictionary in games:
			sums[key] += float(g[key][0]) + float(g[key][1])
	var kinds: Dictionary[String, int] = {}
	var shootouts: int = 0
	for g: Dictionary in games:
		shootouts += int(g["shootout"])
		for kind: String in g["kinds"]:
			kinds[kind] = kinds.get(kind, 0) + int(g["kinds"][kind])
	print("  per game: %.1f penalties, power play scores on %.0f%%, %.2f short-handed goals.  alone on the goalie: %d of %d, %d shootouts" % [
		sums["penalties"] / games.size(), 100.0 * sums["power_play_goals"] / maxf(sums["penalties"], 1.0),
		sums["short_goals"] / games.size(), sums["solo_goals"], sums["solo_tries"], shootouts])
	var lines: Array[float] = [0.0, 0.0]
	for g: Dictionary in games:
		lines[0] += g["offsides"]
		lines[1] += g["icings"]
	print("    calls: %s, per game %.1f offsides, %.1f icings" % [kinds, lines[0] / games.size(), lines[1] / games.size()])


## The big arcade moments, per game.
static func _moments(games: Array) -> void:
	var sums: Dictionary[String, float] = {}
	for g: Dictionary in games:
		for word: String in g["moments"]:
			sums[word] = sums.get(word, 0.0) + float(g["moments"][word])
	var row: String = "  moments per game:"
	for word: String in sums:
		row += "  %s %.2f" % [word, sums[word] / games.size()]
	print(row)


## How play feels: how long a team keeps the puck, how scrambly it is, and
## where shots are taken from.
static func _flow(games: Array) -> void:
	var carried: float = 0.0
	var loose: float = 0.0
	var possessions: float = 0.0
	var near: float = 0.0
	var far: float = 0.0
	var shots: float = 0.0
	for g: Dictionary in games:
		carried += g["carried"]
		loose += g["loose"]
		possessions += g["possessions"]
		for d: float in g["shot_distances"]:
			shots += 1.0
			near += float(d < 6.0)
			far += float(d > 12.0)
	print("  flow: %.1f s per possession, puck loose %.0f%% of play, shots from under 6 m %.0f%%, over 12 m %.0f%%" % [
		carried / maxf(possessions, 1.0), 100.0 * loose / maxf(carried + loose, 1.0),
		100.0 * near / maxf(shots, 1.0), 100.0 * far / maxf(shots, 1.0)])


static func _line(name: String, value: float, low: float, high: float) -> void:
	print("  %-20s %6.2f   target %.0f to %.0f   %s" % [
		name, value, low, high, "ok" if value >= low and value <= high else "<<< OUT"])


static func _goal_table(goals: Array) -> void:
	var count: float = maxf(goals.size(), 1.0)
	var kinds: Dictionary[String, int] = {}
	var ranges: Dictionary[String, int] = {}
	var angles: Dictionary[String, int] = {}
	var beaten: Dictionary[String, int] = {}
	for g: Dictionary in goals:
		var kind: String = String(g["kind"]) + (" rebound" if g["rebound"] else "")
		kinds[kind] = kinds.get(kind, 0) + 1
		if g["kind"] == "no_shot":
			continue
		var d: float = g["distance"]
		var bucket: String = "0-3 m" if d < 3 else "3-6 m" if d < 6 else "6-10 m" if d < 10 else "10-15 m" if d < 15 else "15+ m"
		ranges[bucket] = ranges.get(bucket, 0) + 1
		var a: float = g["angle"]
		var side: String = "0-25 deg" if a < 25 else "25-50 deg" if a < 50 else "50-75 deg" if a < 75 else "75+ deg"
		angles[side] = angles.get(side, 0) + 1
		var off: float = g["off_line"]
		var gap: String = "goalie on it" if off < 0.4 else "0.4-0.8 m off" if off < 0.8 else "0.8+ m off"
		beaten[gap] = beaten.get(gap, 0) + 1
	print("  %d goals" % goals.size())
	for table: Dictionary in [kinds, ranges, angles, beaten]:
		var keys: Array = table.keys()
		keys.sort_custom(func(x: String, y: String) -> bool: return table[x] > table[y])
		var row: String = "   "
		for key: String in keys:
			row += " %s %.0f%%  " % [key, 100.0 * table[key] / count]
		print(row)
