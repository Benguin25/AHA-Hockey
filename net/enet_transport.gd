class_name EnetTransport
extends Transport
## Godot's built-in ENet over UDP. Works on one PC, in one house, over Tailscale
## and through an opened router port: only the address differs.

const CHANNELS: int = 2
const SLOTS: int = 4
const GIVE_UP_MSEC: int = 8000

## The host has one. A joiner has one for each address, because one can only
## call one place, and keeps the first that answers.
var _nets: Array[ENetConnection] = []
var _peer: ENetPacketPeer
var _inbox: Array[PackedByteArray] = []
var _hosting: bool = false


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
	if _nets.is_empty():
		return ERR_CANT_CONNECT
	state = State.OPENING
	return OK


func send(data: PackedByteArray, reliable: bool) -> void:
	if _peer == null or _peer.get_state() != ENetPacketPeer.STATE_CONNECTED:
		return
	_peer.send(0 if reliable else 1, data,
		ENetPacketPeer.FLAG_RELIABLE if reliable else ENetPacketPeer.FLAG_UNSEQUENCED)
	# Out now, not on the next tick.
	_flush()


func receive() -> Array[PackedByteArray]:
	var got: Array[PackedByteArray] = _inbox
	_inbox = []
	return got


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
				if who == _peer:
					_peer = null
					state = State.OPENING if _hosting else State.CLOSED
				elif not _hosting and _peer == null:
					# Nobody at this address.
					_nets.erase(net)
					net.destroy()
					if _nets.is_empty():
						state = State.CLOSED
			ENetConnection.EVENT_RECEIVE:
				var data: PackedByteArray = who.get_packet()
				if who == _peer:
					_inbox.append(data)
			_:
				return


func drop() -> void:
	if _peer != null:
		_peer.peer_disconnect_later()
		_peer = null
	_inbox.clear()
	_flush()
	if not _nets.is_empty():
		state = State.OPENING if _hosting else State.CLOSED


func close() -> void:
	for net: ENetConnection in _nets:
		for other: ENetPacketPeer in net.get_peers():
			if other.get_state() == ENetPacketPeer.STATE_CONNECTED:
				other.peer_disconnect_now()
		net.flush()
		net.destroy()
	_nets.clear()
	_peer = null
	_inbox.clear()
	state = State.CLOSED


func ping() -> float:
	return _peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) if _peer != null else 0.0


func _flush() -> void:
	for net: ENetConnection in _nets:
		net.flush()


func _meet(who: ENetPacketPeer, net: ENetConnection) -> void:
	if _peer != null:
		who.peer_disconnect_now()
		return
	_peer = who
	_peer.set_timeout(32, GIVE_UP_MSEC / 2, GIVE_UP_MSEC)
	# ENet throws messages away by itself when the ping wobbles. We would rather have them.
	_peer.throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)
	state = State.OPEN
	if not _hosting:
		for other: ENetConnection in _nets:
			if other != net:
				other.destroy()
		_nets = [net]
