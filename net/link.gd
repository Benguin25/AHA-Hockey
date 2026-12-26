class_name Link
extends RefCounted
## What the host's and the friend's end have in common: hello, ready, pause and
## goodbye. HostLink and JoinLink add their half of the match.

signal friend_joined
signal friend_left(why: String)
signal friend_paused(on: bool)
signal failed(why: String)

enum Say { HELLO, WELCOME, REFUSE, START, READY, INPUT, SNAPSHOT, PAUSE, BYE }
enum Mode { VERSUS, COOP }
## Sent many times a second, so losing one does not matter.
const STREAMS: Array[int] = [Say.INPUT, Say.SNAPSHOT]
const PORT: int = 24816
## Change this whenever messages or rules change, so two different versions
## never try to play each other.
const PROTOCOL: int = 3
const MAGIC: int = 0x41484121

var net: Transport
var tuning: NetTuning
var mode: Mode = Mode.VERSUS
var side: Side
## Counts matches, so late messages from the last one are ignored.
var match_number: int = 0
var ready_here: bool = false
var ready_there: bool = false
var paused_here: bool = false
var paused_there: bool = false
var connected: bool = false
var _now: float = 0.0


func _init(p_net: Transport, p_tuning: NetTuning) -> void:
	net = p_net
	tuning = p_tuning


static func version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", ""))


func poll(now: float) -> void:
	_now = now
	net.poll(now)
	for data: PackedByteArray in net.receive():
		if data.is_empty():
			continue
		var p: Packet = Packet.from(data)
		_hear(p.get_u8(), p)
	if connected and net.state != Transport.State.OPEN:
		_lose("The connection was lost.")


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
		Say.BYE:
			_lose("Your friend left.")


func _lose(why: String) -> void:
	connected = false
	paused_there = false
	friend_left.emit(why)


func _begin_match() -> void:
	ready_here = false
	ready_there = false
	paused_here = false
	paused_there = false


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
