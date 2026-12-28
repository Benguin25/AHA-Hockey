class_name Guest
extends RefCounted
## One friend, at the host's end: his connection, his inputs and what he still has to
## hear. Everybody has one of his own, so nobody else's bad line slows him down.

## Ticks over which the smallest number of waiting inputs is watched.
const WATCH: int = 30
## Ticks between two inputs left out while catching up after a stall.
const CATCH_UP: int = 2
const FURTHEST: int = 240
const AWAY: int = 45

var net: Transport
var tuning: NetTuning
## Null until he has said the right thing.
var person: Person
var code: int = 0
## The host called him, because the host's own router stays shut.
var called: bool = false
var met_at: float = -1.0
## The player he made, or null.
var star: CreatedPlayer
## His last pick, so he knows which of his picks an answer is about.
var pick: int = 0
var line: LineQuality
var mail := EventMail.new()
## Ticks on which no new input was there yet.
var late: int = 0
## Ticks in a row without one. After a while the AI minds his skater until he is back.
var silent: int = 0
## Number of the newest input that was used.
var used: int = 0
var _frames: Dictionary[int, InputFrame] = {}
var _newest: int = 0
var _last := InputFrame.new()
var _reader := PressReader.new()
var _least: int = 1000
var _watched: int = 0
## How many more waiting inputs to leave out.
var _extra: int = 0


func _init(p_net: Transport, p_tuning: NetTuning, p_code: int) -> void:
	net = p_net
	tuning = p_tuning
	code = p_code
	line = LineQuality.new(tuning)


func is_playing() -> bool:
	return person != null and person.in_match


func begin_match() -> void:
	line = LineQuality.new(tuning)
	mail = EventMail.new()
	late = 0
	silent = 0
	used = 0
	_frames.clear()
	_newest = 0
	_last = InputFrame.new()
	_reader = PressReader.new()
	_least = 1000
	_watched = 0
	_extra = 0


## His input for this tick, or null when he is gone and the AI should play.
func take_order() -> PressReader.Order:
	var waiting: int = _newest - used
	_least = mini(_least, waiting)
	_watched += 1
	if _watched >= WATCH:
		# More in hand than we ever needed only adds delay.
		# After a stall a whole heap arrives at once. Presses are counted, so none is lost.
		_extra = maxi(_least - int(tuning.input_spare), 0)
		_least = 1000
		_watched = 0
	if _extra > 0 and _watched % CATCH_UP == 0:
		_extra -= 1
		_use_next()
	if _use_next():
		silent = 0
	else:
		late += 1
		silent += 1
		if silent > AWAY:
			return null
	return _reader.read(_last)


func _use_next() -> bool:
	while used < _newest:
		used += 1
		if _frames.has(used):
			_last = _frames[used]
			_frames.erase(used)
			return true
	return false


func hear_inputs(p: Packet) -> void:
	var got_events: int = p.get_u32()
	var first: int = p.get_u32()
	var count: int = p.get_u8()
	if count > JoinLink.REPEATS:
		return
	var frames: Array[InputFrame] = []
	for i: int in count:
		frames.append(InputFrame.read(p, first + i))
	if p.bad:
		return
	mail.confirm(got_events)
	for f: InputFrame in frames:
		if f.number > used and f.number <= used + FURTHEST:
			_frames[f.number] = f
			_newest = maxi(_newest, f.number)
