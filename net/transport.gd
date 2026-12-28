class_name Transport
extends RefCounted
## The one way in and out of another PC. Everything above it only knows these
## calls, so how two games find each other can change without touching the game.

enum State { CLOSED, OPENING, OPEN }

var state: State = State.CLOSED


## Waits for friends on a port: see arrivals. Bind to "127.0.0.1" to stay on this PC.
func host(_port: int, _bind: String = "*") -> Error:
	return ERR_UNAVAILABLE


## Tries every address at once and keeps the first that answers.
func join(_addresses: PackedStringArray, _port: int) -> Error:
	return ERR_UNAVAILABLE


## Who came in since the last call. Each is a connection of his own with its own messages and
## ping, so nobody has to wait for anybody else. Only for a transport that hosts.
func arrivals() -> Array[Transport]:
	return []


## Unreliable messages may get lost or arrive out of order. Reliable ones do not.
func send(_data: PackedByteArray, _reliable: bool) -> void:
	pass


## Everything that arrived since the last call.
func receive() -> Array[PackedByteArray]:
	return []


func close() -> void:
	state = State.CLOSED


## Moves messages. Call often. The time is in milliseconds.
func poll(_now: float) -> void:
	pass


## Lets go of the other end, after what was already sent to him.
func drop() -> void:
	pass


## There and back, in milliseconds.
func ping() -> float:
	return 0.0


## How much the ping goes up and down, in milliseconds.
func wobble() -> float:
	return 0.0
