class_name Transport
extends RefCounted
## The one way in and out of another PC. Everything above it only knows these
## calls, so how two games find each other can change without touching the game.

enum State { CLOSED, OPENING, OPEN }

var state: State = State.CLOSED


## Waits for one friend on a port. Bind to "127.0.0.1" to stay on this PC.
func host(_port: int, _bind: String = "*") -> Error:
	return ERR_UNAVAILABLE


## Tries every address at once and keeps the first that answers.
func join(_addresses: PackedStringArray, _port: int) -> Error:
	return ERR_UNAVAILABLE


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


## Lets go of whoever is connected but keeps waiting for the next one.
func drop() -> void:
	pass


## There and back, in milliseconds.
func ping() -> float:
	return 0.0
