class_name Link
extends RefCounted
## What the host's and a friend's end have in common: who is in, and who is ready,
## paused or watching a replay. HostLink and JoinLink add their half of the match.
## The host knows everybody and tells everybody. Friends only talk to him.

signal friend_joined(who: Person)
## Somebody left. The game goes on without him.
signal friend_left(who: Person, why: String)
signal friend_paused(on: bool)
## Somebody whose connection broke in this match is in it again.
signal friend_back(who: Person)
## The host is gone, so the game is over for us.
signal host_lost(why: String)
signal failed(why: String)
## The host says it is time for a replay.
signal replay_called
## The host says the period is over.
signal rest_called
## A name, a side, a status or what the host picked is different now.
signal lobby_changed
## The tournament or season you play with everybody has moved on.
signal night_changed
## Somebody else in this match says something.
signal chirped(who: Person, words: String)

enum Say { HELLO, WELCOME, REFUSE, START, READY, INPUT, SNAPSHOT, PAUSE, BYE, SETUP, STAGE, REPLAY, SEEN, SKIP, PICK, GUEST, PEOPLE, SIDE, REST, LOOKS, NIGHT, CHOOSE, SCORE, CHIRP }
## Where somebody is. Loading and paused follow from the match itself.
enum Stage { LOBBY, READY, PLAYING, RESULTS }
## Whether anybody plays against the host.
enum Mode { VERSUS, COOP }
## Sent many times a second, so losing one does not matter.
const STREAMS: Array[int] = [Say.INPUT, Say.SNAPSHOT]
## The host and his friends.
const MOST_PEOPLE: int = 4
## The first of the ports we may wait at: see Phone.
const PORT: int = 24816
## Whoever connects and does not say the right thing is dropped after this.
const HELLO_MSEC: float = 4000.0
## Change this whenever messages or rules change, so two different versions
## never try to play each other.
const PROTOCOL: int = 39
## Between the two halves: he has no side yet.
const MIDDLE: int = 2
const NOBODY: String = "Could not reach the host's game."
const MAGIC: int = 0x41484121

var net: Transport
var tuning: NetTuning
## The host's own code. Whoever does not know it stays out.
var code: int = 0
## Counts matches, so late messages from the last one are ignored.
var match_number: int = 0
## This PC's own player, who is also one of the people.
var myself := Person.new()
## Everybody who is in, by place. The host is always the first.
var people: Array[Person] = [myself]
## Who plays in this match, in the order of the seats. Somebody who left keeps his spot.
var crew: Array[Person] = []
## What the host picked. Null on a friend's side until he hears it.
var setup: LobbySetup
## Counts changes to its rules, so READY never counts for something he had not seen yet.
var setup_number: int = 0
## The tournament or season everybody is in, or null.
var night: Night
## Somebody else is here. In a match, somebody who plays in it.
var connected: bool:
	get:
		return _has_company()
var name_here: String:
	get:
		return myself.name
	set(value):
		myself.name = value.left(GameSettings.NAME_LENGTH)
var _now: float = 0.0


func _init(p_net: Transport, p_tuning: NetTuning) -> void:
	net = p_net
	tuning = p_tuning
	myself.name = "PLAYER"


## Hard to guess, and never 0.
static func new_code() -> int:
	return maxi(Crypto.new().generate_random_bytes(4).decode_u32(0), 1)


static func version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", ""))


func poll(now: float) -> void:
	_now = now


func _has_company() -> bool:
	return false


## Everybody but this PC's own player.
func others() -> Array[Person]:
	var found: Array[Person] = []
	for who: Person in people:
		if who != myself:
			found.append(who)
	return found


## Those in this match, or everybody while there is none.
func _players() -> Array[Person]:
	if not myself.in_match:
		return people
	return people.filter(func(who: Person) -> bool: return who.in_match)


func mode() -> Mode:
	for who: Person in _players():
		if who.team == 1 and who.seated:
			return Mode.VERSUS
	return Mode.COOP


func count_on(team: int) -> int:
	var count: int = 0
	for who: Person in people:
		count += int(who.seated and who.team == team)
	return count


## On which half of the screen he picked: 0 the left one, 1 the right one, or MIDDLE.
func half_of(who: Person) -> int:
	return MIDDLE if not who.seated else who.team ^ int(setup != null and setup.away)


func all_seated() -> bool:
	return people.all(func(who: Person) -> bool: return who.seated)


## Everybody else is here and has pressed READY, for whatever comes next.
func all_ready() -> bool:
	return people.size() > 1 and others().all(func(who: Person) -> bool: return who.stage == Stage.READY)


## What the others see of you in the lobby.
func show_looks(club: int, celly: int = 0) -> void:
	if celly > 0:
		myself.cellies = (myself.cellies + 1) & 0xff
		myself.celly = celly
	elif myself.club == club:
		return
	myself.club = club
	_say_looks()


## He picked up a controller, or went back to the keys.
func show_hand(hand: Person.Hand) -> void:
	if myself.hand != hand:
		myself.hand = hand
		_say_looks()


func _say_looks() -> void:
	pass


## You are called this from now on.
func rename(words: String) -> void:
	name_here = words
	_say_stage()


## No side has more people than skaters.
func fits() -> bool:
	return setup == null or maxi(count_on(0), count_on(1)) <= setup.size()


## Everybody's game is drawn and the intros are over.
func playing() -> bool:
	return connected and myself.in_match and _players().all(func(who: Person) -> bool: return who.ready)


func paused() -> bool:
	return _players().any(func(who: Person) -> bool: return who.paused)


## Nobody plays on until all have seen the replay.
func in_replay() -> bool:
	return connected and not _players().all(func(who: Person) -> bool: return who.seen)


## Between two periods, until everybody is ready or the time is up.
func resting() -> bool:
	return connected and not _players().all(func(who: Person) -> bool: return who.rested)


func set_rested() -> void:
	if not myself.rested:
		myself.rested = true
		_tell(Say.REST, true)


func _start_rest() -> void:
	for who: Person in _players():
		who.rested = false


## Everybody has had enough.
func skipped() -> bool:
	return _players().all(func(who: Person) -> bool: return who.skip)


func hurried() -> bool:
	return _players().all(func(who: Person) -> bool: return who.hurry)


## The names of the others in this match of whom something is, or is not, true.
func names_of(flag: StringName, wanted: bool) -> String:
	var names := PackedStringArray()
	for who: Person in _players():
		if who != myself and bool(who.get(flag)) == wanted:
			names.append(who.title())
	return list_names(names)


static func list_names(names: PackedStringArray) -> String:
	if names.size() < 2:
		return names[0] if names.size() == 1 else "Your friends"
	return ", ".join(names.slice(0, -1)) + " and " + names[-1]


func set_ready() -> void:
	if not myself.ready:
		myself.ready = true
		_tell(Say.READY, true)


func set_paused(on: bool) -> void:
	if myself.paused != on:
		myself.paused = on
		_tell(Say.PAUSE, on)


## You want this team in the tournament.
func choose_club(_club: int) -> void:
	pass


## You start a game of the tournament against the computer, or have given it up.
func go_away(_on: bool) -> void:
	pass


## How it ended.
func tell_score(_game: int, _score: Vector2i, _late: bool) -> void:
	pass


func set_seen() -> void:
	if not myself.seen:
		myself.seen = true
		_tell(Say.SEEN, true)


func set_skip() -> void:
	if not myself.skip and not myself.seen:
		myself.skip = true
		_tell(Say.SKIP, true)


## The same for the glass. A skip that is not about a replay.
func set_hurry() -> void:
	if not myself.hurry:
		myself.hurry = true
		_tell(Say.SKIP, false)


func forget_hurry() -> void:
	for who: Person in people:
		who.hurry = false


func set_stage(stage: Stage) -> void:
	if myself.stage != stage:
		myself.stage = stage
		if stage == Stage.LOBBY:
			myself.in_match = false
		_say_stage()
		lobby_changed.emit()


## The others in this match read it over your head.
func chirp(_words: String) -> void:
	pass


## Something about our own player changed.
func _tell(_what: Say, _on: bool) -> void:
	pass


func _say_stage() -> void:
	pass


func _start_replay() -> void:
	for who: Person in _players():
		who.seen = false
		who.skip = false


func leave() -> void:
	pass


func ping() -> float:
	return 0.0


func level() -> LineQuality.Level:
	return LineQuality.Level.GOOD


## How the connection was, for after the game.
func summary() -> String:
	return ""
