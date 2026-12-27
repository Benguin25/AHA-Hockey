class_name Link
extends RefCounted
## What the host's and the friend's end have in common: hello, ready, pause and
## goodbye. HostLink and JoinLink add their half of the match.

signal friend_joined
signal friend_left(why: String)
signal friend_paused(on: bool)
signal failed(why: String)
## The host says it is time for a replay.
signal replay_called
## A name, a status or what the host picked is different now.
signal lobby_changed

enum Say { HELLO, WELCOME, REFUSE, START, READY, INPUT, SNAPSHOT, PAUSE, BYE, SETUP, STAGE, REPLAY, SEEN, SKIP, KNOCK, PICK, GUEST }
## Where somebody is. Loading and paused follow from the match itself.
enum Stage { LOBBY, READY, PLAYING, RESULTS }
enum Mode { VERSUS, COOP }
## Sent many times a second, so losing one does not matter.
const STREAMS: Array[int] = [Say.INPUT, Say.SNAPSHOT]
const PORT: int = 24816
## Where a friend waits when the host is the one who calls.
const FRIEND_PORT: int = 24817
## Whoever connects and does not say the right thing is dropped after this.
const HELLO_MSEC: float = 4000.0
## Change this whenever messages or rules change, so two different versions
## never try to play each other.
const PROTOCOL: int = 18
const MAGIC: int = 0x41484121

var net: Transport
var tuning: NetTuning
var line: LineQuality
## From the invite or the friend code. Whoever does not know it stays out.
var code: int = 0
var mode: Mode = Mode.VERSUS
var side: Side
## Counts matches, so late messages from the last one are ignored.
var match_number: int = 0
var ready_here: bool = false
var ready_there: bool = false
var paused_here: bool = false
var paused_there: bool = false
var connected: bool = false
var name_here: String = "PLAYER"
## Empty until he has said it.
var name_there: String = ""
var stage_here: Stage = Stage.LOBBY
var stage_there: Stage = Stage.LOBBY
## What the host picked. Null on the friend's side until he hears it.
var setup: LobbySetup
## Counts changes to its rules, so READY never counts for something he had not seen yet.
var setup_number: int = 0
## Who is done with the replay, or wants to skip it.
var seen_here: bool = true
var seen_there: bool = true
var skip_here: bool = false
var skip_there: bool = false
## Who wants to skip the men who mend the glass.
var hurry_here: bool = false
var hurry_there: bool = false
var _now: float = 0.0


func _init(p_net: Transport, p_tuning: NetTuning) -> void:
	net = p_net
	tuning = p_tuning
	line = LineQuality.new(tuning)


static func version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", ""))


func poll(now: float) -> void:
	_now = now
	net.poll(now)
	for data: PackedByteArray in net.receive():
		if data.is_empty():
			continue
		var p: Packet = Packet.from(data)
		if data[0] in STREAMS:
			line.heard(now)
		_hear(p.get_u8(), p)
	if connected and net.state != Transport.State.OPEN:
		_lose("The connection was lost.")
	line.step(now, ping(), playing() and not paused() and not in_replay() and stage_here == Stage.PLAYING and stage_there == Stage.PLAYING)


## Both games are drawn and their intros are over.
func playing() -> bool:
	return connected and ready_here and ready_there


func paused() -> bool:
	return paused_here or paused_there


func set_ready() -> void:
	if ready_here:
		return
	ready_here = true
	_send_flag(Say.READY, true)


func set_paused(on: bool) -> void:
	if paused_here != on:
		paused_here = on
		_send_flag(Say.PAUSE, on)


## Nobody plays on until both have seen the replay.
func in_replay() -> bool:
	return connected and not (seen_here and seen_there)


## Both have had enough.
func skipped() -> bool:
	return skip_here and skip_there


func call_replay() -> void:
	_start_replay()
	_send_flag(Say.REPLAY, true)


func _start_replay() -> void:
	seen_here = false
	seen_there = false
	skip_here = false
	skip_there = false


func set_seen() -> void:
	if not seen_here:
		seen_here = true
		_send_flag(Say.SEEN, true)


func set_skip() -> void:
	if not skip_here and not seen_here:
		skip_here = true
		_send_flag(Say.SKIP, true)


## The same for the glass. A skip that is not about a replay.
func set_hurry() -> void:
	if not hurry_here:
		hurry_here = true
		_send_flag(Say.SKIP, false)


func hurried() -> bool:
	return hurry_here and hurry_there


func forget_hurry() -> void:
	hurry_here = false
	hurry_there = false


func set_stage(stage: Stage) -> void:
	if stage_here != stage:
		stage_here = stage
		send_stage()
		lobby_changed.emit()


func send_stage() -> void:
	if not connected:
		return
	var p := Packet.new()
	p.put_u8(Say.STAGE)
	for value: int in [match_number, setup_number, stage_here]:
		p.put_u8(value)
	var name: String = name_here.left(GameSettings.NAME_LENGTH)
	p.put_u8(name.length())
	for letter: String in name:
		p.put_u16(mini(letter.unicode_at(0), 0xffff))
	net.send(p.bytes, true)


func _hear_stage(p: Packet) -> void:
	var in_match: int = p.get_u8()
	var seen: int = p.get_u8()
	var stage: int = p.get_u8()
	var count: int = p.get_u8()
	if count > GameSettings.NAME_LENGTH:
		return
	var words: String = ""
	for i: int in count:
		var letter: int = p.get_u16()
		# Half of a character is none.
		if letter >= 32 and (letter < 0xd800 or letter > 0xdfff):
			words += char(letter)
	if p.bad or stage >= Stage.size():
		return
	name_there = GameSettings.clean_name(words)
	# Said before he heard that a match began: he is in it by now.
	if in_match == match_number:
		stage_there = stage as Stage
		if stage_there == Stage.READY and seen != setup_number:
			stage_there = Stage.LOBBY
	lobby_changed.emit()


func leave() -> void:
	if connected:
		_send(Say.BYE)
		net.poll(_now)
	connected = false
	net.drop()
	net.close()


func ping() -> float:
	return net.ping()


func _hear(what: int, p: Packet) -> void:
	if not connected:
		return
	match what:
		Say.READY:
			if p.get_u8() == match_number:
				ready_there = true
		Say.PAUSE:
			p.get_u8()
			paused_there = p.get_u8() == 1
			friend_paused.emit(paused_there)
		Say.REPLAY:
			if p.get_u8() == match_number:
				_start_replay()
				replay_called.emit()
		Say.SEEN:
			if p.get_u8() == match_number:
				seen_there = true
		Say.SKIP:
			if p.get_u8() == match_number:
				if p.get_u8() == 1:
					skip_there = true
				else:
					hurry_there = true
		Say.STAGE:
			_hear_stage(p)
		Say.BYE:
			_lose("Your friend left.")


func _lose(why: String) -> void:
	connected = false
	paused_there = false
	seen_there = true
	friend_left.emit(why)


func _begin_match() -> void:
	line = LineQuality.new(tuning)
	stage_here = Stage.PLAYING
	stage_there = Stage.PLAYING
	ready_here = false
	ready_there = false
	paused_here = false
	paused_there = false
	forget_hurry()
	seen_here = true
	seen_there = true


func _send(what: Say) -> void:
	var p := Packet.new()
	p.put_u8(what)
	net.send(p.bytes, true)


func _send_flag(what: Say, on: bool) -> void:
	var p := Packet.new()
	p.put_u8(what)
	p.put_u8(match_number)
	p.put_u8(int(on))
	net.send(p.bytes, true)
