class_name GameSettings
extends RefCounted
## What the player picked in the menu, remembered between sessions.

const FILE := "user://settings.cfg"
const LEVELS: Array[String] = ["rookie", "pro", "all_star"]
const LEVEL_NAMES: Array[String] = ["Rookie", "Pro", "All-Star"]
const NAME_LENGTH: int = 12
const MINUTES: Array[int] = [2, 3, 4, 5, 8, 10]
const PLAYERS: Array[int] = [3, 5]
const CONFIGS: Array[String] = ["res://tuning/match.tres", "res://tuning/match_5.tres"]
## How much the referee lets go, and the share of fouls he calls.
const REFS: Array[String] = ["Off", "Lenient", "Normal", "Strict"]
const STRICTNESS: Array[float] = [0.0, 0.4, 0.7, 1.0]
const GRAPHICS: Array[String] = ["Low", "Medium", "High"]

## The check tools set this, so they never change the player's own settings.
static var keep_file: bool = false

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
## Your team and the other one, as League.CLUBS numbers them. Never the same.
var team: int = 0
var foe: int = 1
## You play in the other team's building.
var away: bool = false
## What each of the two wears.
var wear := Vector2i(League.Wear.HOME, League.Wear.AWAY)
## What friends see online. Never taken from the PC, so nobody's real name gets out by itself.
var player_name: String = "PLAYER"
## The first-game hints have been shown.
var taught: bool = false


func matchup() -> League.Matchup:
	return League.Matchup.new(team, foe, 1 if away else 0, wear)


## The next team up or down for you (0) or the other side (1). If their jerseys
## would look alike, the new team puts on another one.
func cycle_team(side: int, way: int) -> void:
	if side == 0:
		team = League.next(team, way, foe)
	else:
		foe = League.next(foe, way, team)
	_settle(side)


## Puts a side in this jersey. The other side changes if that looks too much like theirs.
func put_on(side: int, jersey: int) -> void:
	wear[side] = posmod(jersey, League.Wear.size())
	_settle(1 - side)


## Your team from an online game stays yours.
func keep_team(which: int) -> void:
	team = which
	if foe == team:
		foe = League.next(foe, 1, team)
	_settle(1)


## This side wants another team, in this jersey. False if the other side has that team.
func take(side: int, which: int, jersey: int) -> bool:
	if which == (foe if side == 0 else team):
		return false
	if side == 0:
		team = which
	else:
		foe = which
	put_on(side, jersey)
	return true


## The home and away jerseys go with the place. A special one stays on.
func swap_sides() -> void:
	away = not away
	for side: int in 2:
		if wear[side] != League.Wear.SPECIAL:
			wear[side] = League.Wear.AWAY if wear[side] == League.Wear.HOME else League.Wear.HOME
	_settle(0 if away else 1)


func dressed(side: int) -> TeamData:
	return League.dressed(foe if side == 1 else team, wear[side] as League.Wear)


func _settle(side: int) -> void:
	wear[side] = League.fitting(foe if side == 1 else team, wear[side] as League.Wear, dressed(1 - side))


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


static func clean_name(words: String) -> String:
	var kept: String = ""
	for letter: String in words.to_upper():
		if letter.unicode_at(0) >= 32 and letter.unicode_at(0) != 127:
			kept += letter
	kept = kept.strip_edges().left(NAME_LENGTH).strip_edges()
	return kept if kept != "" else "PLAYER"


func read() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) != OK:
		return
	level = clampi(int(file.get_value("game", "level", level)), 0, LEVELS.size() - 1)
	minutes = int(file.get_value("game", "minutes", minutes))
	if minutes not in MINUTES:
		minutes = 4
	team = clampi(int(file.get_value("game", "team", team)), 0, League.size() - 1)
	foe = clampi(int(file.get_value("game", "foe", League.next(0, 0, team))), 0, League.size() - 1)
	if foe == team:
		foe = League.next(team, 1, team)
	away = bool(file.get_value("game", "away", away))
	for side: int in 2:
		var usual: int = League.Wear.HOME if (side == 1) == away else League.Wear.AWAY
		wear[side] = clampi(int(file.get_value("game", "jersey_%d" % side, usual)), 0, League.Wear.size() - 1)
	_settle(1)
	player_name = clean_name(str(file.get_value("game", "name", player_name)))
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
	if keep_file:
		return
	var file := ConfigFile.new()
	file.set_value("game", "level", level)
	file.set_value("game", "minutes", minutes)
	file.set_value("game", "team", team)
	file.set_value("game", "foe", foe)
	file.set_value("game", "away", away)
	for side: int in 2:
		file.set_value("game", "jersey_%d" % side, wear[side])
	file.set_value("game", "name", player_name)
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
