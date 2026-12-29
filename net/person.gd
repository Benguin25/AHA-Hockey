class_name Person
extends RefCounted
## Somebody in an online game, as everybody's screen knows him. The host is at place 0.

enum Hand { KEYS, XBOX, PLAYSTATION }
const FLAGS: Array[StringName] = [&"in_match", &"ready", &"paused", &"seen", &"skip", &"hurry", &"rested", &"seated"]

var place: int = 0
## Empty until he has said it.
var name: String = ""
## 0 plays with the host, 1 against him. The same on everybody's PC.
var team: int = 0
var stage: Link.Stage = Link.Stage.LOBBY
## He plays in the match that is on. Whoever comes in later waits in the lobby.
var in_match: bool = false
## His game is drawn and his intro is over.
var ready: bool = false
var paused: bool = false
## Done with the replay, or wants to skip it.
var seen: bool = true
var skip: bool = false
## Wants to skip the men who mend the glass.
var hurry: bool = false
## Ready for the next period.
var rested: bool = true
## Has picked a side for the next game. Until then he is in the middle.
var seated: bool = true
## The team whose jersey he wears in the lobby, the celly he does there, and how many he has done.
var club: int = 0
var celly: int = 0
var cellies: int = 0
## What he plays with, so the others see it on team select.
var hand: Hand = Hand.KEYS
## To the host and back, in ms. The host has none.
var ping: int = 0
var line: LineQuality.Level = LineQuality.Level.GOOD

## Only he and the host know it. With it he gets his own place back after a broken connection.
var ticket: int = 0
## The code the host called him with, or 0 if he came in by himself. Only the host knows.
var door: int = 0


func _init(p_place: int = 0, p_team: int = 0) -> void:
	place = p_place
	team = p_team


func title() -> String:
	return name if name != "" else "Your friend"


func begin_match() -> void:
	in_match = true
	stage = Link.Stage.PLAYING
	ready = false
	paused = false
	seen = true
	skip = false
	hurry = false
	rested = true


## JOINING, READY, NOT READY, LOADING, PLAYING, PAUSED or AFTER GAME.
func status() -> String:
	if name == "" and place > 0:
		return "JOINING"
	match stage:
		Link.Stage.READY:
			return "READY"
		Link.Stage.PLAYING:
			return "PAUSED" if paused else "PLAYING" if ready else "LOADING"
		Link.Stage.RESULTS:
			return "AFTER GAME"
	# The host decides when it starts, so he is always ready.
	return "READY" if place == 0 else "NOT READY"


func write(p: Packet) -> void:
	p.put_u8(place)
	p.put_u8(team)
	p.put_u8(stage)
	var bits: int = 0
	for i: int in FLAGS.size():
		bits |= int(bool(get(FLAGS[i]))) << i
	p.put_u8(bits)
	p.put_u16(mini(ping, 0xffff))
	p.put_u8(line)
	write_looks(p)
	write_name(p, name)


## Null if it makes no sense.
static func read(p: Packet) -> Person:
	var made := Person.new(p.get_u8(), p.get_u8())
	var raw_stage: int = p.get_u8()
	var bits: int = p.get_u8()
	for i: int in FLAGS.size():
		made.set(FLAGS[i], bits >> i & 1 != 0)
	made.ping = p.get_u16()
	var quality: int = p.get_u8()
	var fine: bool = made.read_looks(p)
	made.name = read_name(p)
	if p.bad or not fine or made.place >= Link.MOST_PEOPLE or made.team > 1 or raw_stage >= Link.Stage.size() or quality >= LineQuality.Level.size():
		return null
	made.stage = raw_stage as Link.Stage
	made.line = quality as LineQuality.Level
	return made


func write_looks(p: Packet) -> void:
	for value: int in [club, celly, cellies, hand]:
		p.put_u8(value)


## False if it makes no sense, and then nothing changes.
func read_looks(p: Packet) -> bool:
	var values: Array[int] = [p.get_u8(), p.get_u8(), p.get_u8(), p.get_u8()]
	if p.bad or values[0] >= League.size() or values[1] > Celly.COUNT or values[3] >= Hand.size():
		return false
	club = values[0]
	celly = values[1]
	cellies = values[2]
	hand = values[3] as Hand
	return true


static func write_name(p: Packet, words: String) -> void:
	p.put_text(words.left(GameSettings.NAME_LENGTH))


static func read_name(p: Packet) -> String:
	var words: String = p.get_text()
	return GameSettings.clean_name(words) if words != "" else ""
