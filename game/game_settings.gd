class_name GameSettings
extends RefCounted
## What the player picked in the menu, remembered between sessions.

const FILE := "user://settings.cfg"
const LEVELS: Array[String] = ["rookie", "pro", "all_star"]
const LEVEL_NAMES: Array[String] = ["Rookie", "Pro", "All-Star"]
const MINUTES: Array[int] = [2, 3, 4, 5, 8, 10]
const PLAYERS: Array[int] = [3, 5]
const CONFIGS: Array[String] = ["res://tuning/match.tres", "res://tuning/match_5.tres"]
## How much the referee lets go, and the share of fouls he calls.
const REFS: Array[String] = ["Off", "Lenient", "Normal", "Strict"]
const STRICTNESS: Array[float] = [0.0, 0.4, 0.7, 1.0]
const GRAPHICS: Array[String] = ["Low", "Medium", "High"]

var level: int = 1
## Minutes per period.
var minutes: int = 4
## Which of PLAYERS: 3 on 3 or 5 on 5.
var players: int = 0
var refs: int = 2
## One for 3 on 3 and one for 5 on 5.
var offside: Array[bool] = [false, true]
var icing: Array[bool] = [false, true]
## 0 to 10.
var volume: int = 7
var crowd: int = 7
var graphics: int = 2
var fullscreen: bool = true
## Which of the two teams is yours.
var team: int = 0
## The first-game hints have been shown.
var taught: bool = false


## Everything the other end of an online game needs to play by the same rules.
func rules() -> Array[int]:
	return [players, refs, int(offside[players]), int(icing[players])]


func config() -> MatchConfig:
	return config_for(minutes, rules())


static func good_rules(all: Array[int]) -> bool:
	return all.size() == 4 and all[0] < PLAYERS.size() and all[1] < REFS.size() and all[2] < 2 and all[3] < 2


static func config_for(period_minutes: int, all: Array[int]) -> MatchConfig:
	var made: MatchConfig = (load(CONFIGS[all[0]]) as MatchConfig).duplicate() as MatchConfig
	made.period_seconds = period_minutes * 60.0
	made.ref_strictness = STRICTNESS[all[1]]
	made.offside = all[2] == 1
	made.icing = all[3] == 1
	return made


func read() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) != OK:
		return
	level = clampi(int(file.get_value("game", "level", level)), 0, LEVELS.size() - 1)
	minutes = int(file.get_value("game", "minutes", minutes))
	if minutes not in MINUTES:
		minutes = 4
	team = clampi(int(file.get_value("game", "team", team)), 0, 1)
	taught = bool(file.get_value("game", "taught", taught))
	players = clampi(int(file.get_value("rules", "players", players)), 0, PLAYERS.size() - 1)
	refs = clampi(int(file.get_value("rules", "refs", refs)), 0, REFS.size() - 1)
	for i: int in PLAYERS.size():
		offside[i] = bool(file.get_value("rules", "offside_%d" % PLAYERS[i], offside[i]))
		icing[i] = bool(file.get_value("rules", "icing_%d" % PLAYERS[i], icing[i]))
	volume = clampi(int(file.get_value("sound", "volume", volume)), 0, 10)
	crowd = clampi(int(file.get_value("sound", "crowd", crowd)), 0, 10)
	graphics = clampi(int(file.get_value("picture", "graphics", graphics)), 0, GRAPHICS.size() - 1)
	fullscreen = bool(file.get_value("picture", "fullscreen", fullscreen))


func write() -> void:
	var file := ConfigFile.new()
	file.set_value("game", "level", level)
	file.set_value("game", "minutes", minutes)
	file.set_value("game", "team", team)
	file.set_value("game", "taught", taught)
	file.set_value("rules", "players", players)
	file.set_value("rules", "refs", refs)
	for i: int in PLAYERS.size():
		file.set_value("rules", "offside_%d" % PLAYERS[i], offside[i])
		file.set_value("rules", "icing_%d" % PLAYERS[i], icing[i])
	file.set_value("sound", "volume", volume)
	file.set_value("sound", "crowd", crowd)
	file.set_value("picture", "graphics", graphics)
	file.set_value("picture", "fullscreen", fullscreen)
	file.save(FILE)
