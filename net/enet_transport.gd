class_name EnetTransport
extends Transport
## Godot's built-in ENet over UDP. Works on one PC, in one house, over Tailscale
## and through an opened router port: only the address differs.

const CHANNELS: int = 2
## One for every friend, and some to spare.
const SLOTS: int = 64
const GIVE_UP_MSEC: int = 8000


## One other PC.
class Line:
	extends Transport
	var _peer: ENetPacketPeer
	var _net: ENetConnection
	var _inbox: Array[PackedByteArray] = []

	func _init(peer: ENetPacketPeer, net: ENetConnection) -> void:
		_peer = peer
		_net = net
		_peer.set_timeout(32, GIVE_UP_MSEC / 2, GIVE_UP_MSEC)
		# ENet throws messages away by itself when the ping wobbles. We would rather have them.
		_peer.throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)
		state = State.OPEN

	func send(data: PackedByteArray, reliable: bool) -> void:
		if state != State.OPEN or _peer.get_state() != ENetPacketPeer.STATE_CONNECTED:
			return
		_peer.send(0 if reliable else 1, data,
			ENetPacketPeer.FLAG_RELIABLE if reliable else ENetPacketPeer.FLAG_UNSEQUENCED)
		# Out now, not on the next tick.
		_net.flush()

	func receive() -> Array[PackedByteArray]:
		var got: Array[PackedByteArray] = _inbox
		_inbox = []
		return got

	func drop() -> void:
		if state == State.OPEN:
			state = State.CLOSED
			_inbox.clear()
			_peer.peer_disconnect_later()
			_net.flush()

	func close() -> void:
		drop()

	func ping() -> float:
		return _peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) if state == State.OPEN else 0.0

	func wobble() -> float:
		return _peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE) if state == State.OPEN else 0.0


## The host has one. A joiner has one for each address, because one can only
## call one place, and keeps the first that answers.
var _nets: Array[ENetConnection] = []
var _hosting: bool = false
## Host: everybody who is in, and who just came. Joiner: only the host.
var _lines: Dictionary[ENetPacketPeer, Line] = {}
var _came: Array[Transport] = []
var _mine: Line
## Joiner: where each of them calls, and the address that answered.
var _where: Dictionary[ENetConnection, String] = {}
var answered: String = ""


func host(port: int, bind: String = "*") -> Error:
	close()
	var net := ENetConnection.new()
	var error: Error = net.create_host_bound(bind, port, SLOTS, CHANNELS)
	if error != OK:
		return error
	_nets.append(net)
	_hosting = true
	state = State.OPENING
	return OK


func join(addresses: PackedStringArray, port: int) -> Error:
	close()
	_hosting = false
	for address: String in addresses:
		var net := ENetConnection.new()
		if net.create_host(1, CHANNELS) == OK and net.connect_to_host(address, port, CHANNELS) != null:
			_nets.append(net)
			_where[net] = address
	if _nets.is_empty():
		return ERR_CANT_CONNECT
	state = State.OPENING
	return OK


func arrivals() -> Array[Transport]:
	var got: Array[Transport] = _came
	_came = []
	return got


func send(data: PackedByteArray, reliable: bool) -> void:
	if _mine != null:
		_mine.send(data, reliable)


func receive() -> Array[PackedByteArray]:
	if _mine != null:
		return _mine.receive()
	return []


func poll(_now: float) -> void:
	for net: ENetConnection in _nets.duplicate():
		if net in _nets:
			_serve(net)


func _serve(net: ENetConnection) -> void:
	while net in _nets:
		var event: Array = net.service(0)
		var kind: ENetConnection.EventType = event[0]
		var who: ENetPacketPeer = event[1]
		match kind:
			ENetConnection.EVENT_CONNECT:
				_meet(who, net)
			ENetConnection.EVENT_DISCONNECT:
				if _lines.has(who):
					_lines[who].state = State.CLOSED
					_lines.erase(who)
				if _hosting:
					continue
				if _mine != null:
					state = _mine.state
				else:
					# Nobody at this address.
					_nets.erase(net)
					net.destroy()
					if _nets.is_empty():
						state = State.CLOSED
			ENetConnection.EVENT_RECEIVE:
				var data: PackedByteArray = who.get_packet()
				if _lines.has(who) and _lines[who].state == State.OPEN:
					_lines[who]._inbox.append(data)
			_:
				return


func drop() -> void:
	if _mine != null:
		_mine.drop()
		state = State.CLOSED


func close() -> void:
	for line: Line in _lines.values():
		line.state = State.CLOSED
	for net: ENetConnection in _nets:
		for other: ENetPacketPeer in net.get_peers():
			if other.get_state() != ENetPacketPeer.STATE_DISCONNECTED:
				other.peer_disconnect_now()
		net.flush()
		net.destroy()
	_nets.clear()
	_where.clear()
	_lines.clear()
	_came.clear()
	_mine = null
	state = State.CLOSED


func ping() -> float:
	return _mine.ping() if _mine != null else 0.0


func wobble() -> float:
	return _mine.wobble() if _mine != null else 0.0


func _meet(who: ENetPacketPeer, net: ENetConnection) -> void:
	if not _hosting and _mine != null:
		who.peer_disconnect_now()
		return
	var line := Line.new(who, net)
	_lines[who] = line
	if _hosting:
		_came.append(line)
		return
	_mine = line
	answered = _where.get(net, "")
	state = State.OPEN
	for other: ENetConnection in _nets:
		if other != net:
			other.destroy()
	_nets = [net]
	_where.clear()
