class_name LoopTransport
extends Transport
## Two ends joined inside one program, for tests.

var other: LoopTransport
var _inbox: Array[PackedByteArray] = []


static func pair() -> Array[LoopTransport]:
	var ends: Array[LoopTransport] = [LoopTransport.new(), LoopTransport.new()]
	ends[0].other = ends[1]
	ends[1].other = ends[0]
	for end: LoopTransport in ends:
		end.state = State.OPEN
	return ends


func send(data: PackedByteArray, _reliable: bool) -> void:
	if state == State.OPEN and other.state == State.OPEN:
		other._inbox.append(data)


func receive() -> Array[PackedByteArray]:
	var got: Array[PackedByteArray] = _inbox
	_inbox = []
	return got


func close() -> void:
	state = State.CLOSED
	other.state = State.CLOSED


func drop() -> void:
	close()
