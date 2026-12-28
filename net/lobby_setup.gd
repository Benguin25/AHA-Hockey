class_name LobbySetup
extends RefCounted
## What the host has picked for the next game, so both lobbies show the same.

var mode: Link.Mode = Link.Mode.VERSUS
## The host's team and the other one, as League.CLUBS numbers them.
var team: int = 0
var foe: int = 1
## What each of the two wears, as League.Wear.
var wear := Vector2i(League.Wear.HOME, League.Wear.AWAY)
var minutes: int = 4
var level: int = 1
## As GameSettings.rules().
var rules: Array[int] = GameSettings.new().rules()
## The host is done with the rules, so both pick teams now.
var teams_open: bool = true


func write(p: Packet) -> void:
	for value: int in _values():
		p.put_u8(value)


## Null if it makes no sense.
static func read(p: Packet) -> LobbySetup:
	var made := LobbySetup.new()
	var raw_mode: int = p.get_u8()
	made.team = p.get_u8()
	made.foe = p.get_u8()
	made.wear = Vector2i(p.get_u8(), p.get_u8())
	made.minutes = p.get_u8()
	made.level = p.get_u8()
	for i: int in made.rules.size():
		made.rules[i] = p.get_u8()
	var open: int = p.get_u8()
	made.teams_open = open == 1
	if p.bad or open > 1 or raw_mode >= Link.Mode.size() or not good_teams(made.team, made.foe, made.wear) or made.minutes not in GameSettings.MINUTES \
			or made.level >= GameSettings.LEVELS.size() or not GameSettings.good_rules(made.rules):
		return null
	made.mode = raw_mode as Link.Mode
	return made


static func good_teams(ours: int, theirs: int, jerseys: Vector2i) -> bool:
	return ours < League.size() and theirs < League.size() and maxi(jerseys.x, jerseys.y) < League.Wear.size()


func copy() -> LobbySetup:
	var made := LobbySetup.new()
	for name: StringName in [&"mode", &"team", &"foe", &"wear", &"minutes", &"level", &"teams_open"]:
		made.set(name, get(name))
	made.rules = rules.duplicate()
	return made


func same(other: LobbySetup) -> bool:
	return other != null and _values() == other._values()


## The same rules, whoever plays in whatever jersey.
func same_game(other: LobbySetup) -> bool:
	return other != null and mode == other.mode and minutes == other.minutes and level == other.level and rules == other.rules


func size() -> int:
	return GameSettings.PLAYERS[rules[0]]


func words() -> String:
	return "%s, %d on %d\n%d min periods\n%s, penalties %s\nOffside %s, icing %s" % [
		"Versus" if mode == Link.Mode.VERSUS else "Co-op", size(), size(), minutes, GameSettings.style_name(rules), GameSettings.refs_shown(rules[1]).to_lower(),
		"on" if rules[2] else "off", "on" if rules[3] else "off"]


func _values() -> Array[int]:
	var all: Array[int] = [mode, team, foe, wear.x, wear.y, minutes, level]
	all.append_array(rules)
	all.append(int(teams_open))
	return all
