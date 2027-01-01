class_name LobbySetup
extends RefCounted
## What the host has picked for the next game, so both lobbies show the same.

## Where everybody is before a game: standing around, watching the host set the rules, or picking sides.
## NIGHT is a tournament or a season with everybody: see Night.
enum Step { LOBBY, RULES, SIDES, NIGHT }

var mode: Link.Mode = Link.Mode.VERSUS
## The host's team and the other one, as League.CLUBS numbers them.
var team: int = 0
var foe: int = 1
## What each of the two wears, as League.Wear.
var wear := Vector2i(League.Wear.HOME, League.Wear.AWAY)
var minutes: int = 4
var level: int = 1
## What they play and how long: GameSettings.Kind, and one of its LENGTHS.
var kind: GameSettings.Kind = GameSettings.Kind.MATCH
var length: int = 0
## As GameSettings.rules().
var rules: Array[int] = GameSettings.new().rules()
var step: Step = Step.SIDES
## The host's team is on the right of the screen, and the other one is at home.
var away: bool = false
## The host's own keys wait as long as his friends' do.
var fair: bool = false
## What the host points at on the main screen, for the friends who wait.
var box: int = 0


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
	var raw_kind: int = p.get_u8()
	made.length = p.get_u8()
	for i: int in made.rules.size():
		made.rules[i] = p.get_u8()
	var raw_step: int = p.get_u8()
	var turned: int = p.get_u8()
	made.away = turned == 1
	var even: int = p.get_u8()
	made.fair = even == 1
	made.box = p.get_u8()
	if p.bad or raw_step >= Step.size() or turned > 1 or even > 1 or made.box >= MenuBoxes.Box.size() or raw_mode >= Link.Mode.size() or not good_teams(made.team, made.foe, made.wear) or made.minutes not in GameSettings.MINUTES \
			or made.level >= GameSettings.LEVELS.size() or not GameSettings.good_rules(made.rules) or not GameSettings.good_kind(raw_kind, made.length):
		return null
	made.mode = raw_mode as Link.Mode
	made.step = raw_step as Step
	made.kind = raw_kind as GameSettings.Kind
	return made


static func good_teams(ours: int, theirs: int, jerseys: Vector2i) -> bool:
	return ours < League.size() and theirs < League.size() and maxi(jerseys.x, jerseys.y) < League.Wear.size()


func copy() -> LobbySetup:
	var made := LobbySetup.new()
	for name: StringName in [&"mode", &"team", &"foe", &"wear", &"minutes", &"level", &"kind", &"length", &"step", &"away", &"fair", &"box"]:
		made.set(name, get(name))
	made.rules = rules.duplicate()
	return made


func same(other: LobbySetup) -> bool:
	return other != null and _values() == other._values()


## The same rules, whoever plays in whatever jersey.
func same_game(other: LobbySetup) -> bool:
	return other != null and mode == other.mode and minutes == other.minutes and level == other.level and kind == other.kind and length == other.length and rules == other.rules


func size() -> int:
	return GameSettings.PLAYERS[rules[0]]


func words() -> String:
	if kind != GameSettings.Kind.MATCH:
		return "%s, %s\n%s" % [GameSettings.KIND_NAMES[mini(kind, GameSettings.Kind.POND)], "one on one" if kind == GameSettings.Kind.POND_ONE else "versus" if mode == Link.Mode.VERSUS else "co-op",
			GameSettings.length_words(kind, length)]
	return "%s, %d on %d\n%d min periods\n%s, penalties %s\nOffside %s, icing %s" % [
		"Versus" if mode == Link.Mode.VERSUS else "Co-op", size(), size(), minutes, GameSettings.style_name(rules), GameSettings.refs_shown(rules[1]).to_lower(),
		"on" if rules[2] else "off", "on" if rules[3] else "off"]


func _values() -> Array[int]:
	var all: Array[int] = [mode, team, foe, wear.x, wear.y, minutes, level, kind, length]
	all.append_array(rules)
	all.append(step)
	all.append(int(away))
	all.append(int(fair))
	all.append(box)
	return all


## The host goes to the other half of the screen. The teams stay where they are, so they are the
## other way round for him.
func turn() -> void:
	away = not away
	var other: int = team
	team = foe
	foe = other
	wear = Vector2i(wear.y, wear.x)
