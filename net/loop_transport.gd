class_name LoopTransport
extends Transport
## Two ends joined inside one program, for tests.

var other: LoopTransport
var _came: Array[Transport] = []
var _inbox: Array[PackedByteArray] = []


static func pair() -> Array[LoopTransport]:
	var ends: Array[LoopTransport] = [LoopTransport.new(), LoopTransport.new()]
	ends[0].other = ends[1]
	ends[1].other = ends[0]
	for end: LoopTransport in ends:
		end.state = State.OPEN
	return ends


## One that hosts: see let_in.
static func hall() -> LoopTransport:
	var made := LoopTransport.new()
	made.state = State.OPENING
	return made


## Somebody comes in. This is his end.
func let_in() -> LoopTransport:
	var ends: Array[LoopTransport] = pair()
	_came.append(ends[0])
	return ends[1]


func arrivals() -> Array[Transport]:
	var got: Array[Transport] = _came
	_came = []
	return got


func send(data: PackedByteArray, _reliable: bool) -> void:
	if state == State.OPEN and other != null and other.state == State.OPEN:
		other._inbox.append(data)


func receive() -> Array[PackedByteArray]:
	var got: Array[PackedByteArray] = _inbox
	_inbox = []
	return got


func close() -> void:
	state = State.CLOSED
	if other != null:
		other.state = State.CLOSED
	# Both hold on to each other, and would never be let go.
	other = null


func drop() -> void:
	close()
