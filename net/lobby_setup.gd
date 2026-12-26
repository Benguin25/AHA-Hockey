class_name LobbySetup
extends RefCounted
## What the host has picked for the next game, so both lobbies show the same.

var mode: Link.Mode = Link.Mode.VERSUS
## Which of the two teams is the host's.
var team: int = 0
var minutes: int = 4
var level: int = 1
## As GameSettings.rules().
var rules: Array[int] = [0, 2, 0, 0]


func write(p: Packet) -> void:
	for value: int in _values():
		p.put_u8(value)


## Null if it makes no sense.
static func read(p: Packet) -> LobbySetup:
	var made := LobbySetup.new()
	var raw_mode: int = p.get_u8()
	made.team = p.get_u8()
	made.minutes = p.get_u8()
	made.level = p.get_u8()
	for i: int in 4:
		made.rules[i] = p.get_u8()
	if p.bad or raw_mode >= Link.Mode.size() or made.team > 1 or made.minutes not in GameSettings.MINUTES \
			or made.level >= GameSettings.LEVELS.size() or not GameSettings.good_rules(made.rules):
		return null
	made.mode = raw_mode as Link.Mode
	return made


func same(other: LobbySetup) -> bool:
	return other != null and _values() == other._values()


func size() -> int:
	return GameSettings.PLAYERS[rules[0]]


func words() -> String:
	return "%s   |   %d ON %d   |   3 x %d MIN\nPENALTIES %s   |   OFFSIDE %s   |   ICING %s" % [
		"VERSUS" if mode == Link.Mode.VERSUS else "CO-OP", size(), size(), minutes, GameSettings.REFS[rules[1]].to_upper(),
		"ON" if rules[2] else "OFF", "ON" if rules[3] else "OFF"]


func _values() -> Array[int]:
	var all: Array[int] = [mode, team, minutes, level]
	all.append_array(rules)
	return all
