class_name BadNet
extends Transport
## Wraps another transport and makes it worse: delay, jitter, stalls and lost messages,
## both ways. Turning it on for one of two games is enough. The amounts are in
## the F1 panel (Net), so they can change during a game.


class Held:
	extends RefCounted
	var due: float
	var data: PackedByteArray
	var reliable: bool

	func _init(p_due: float, p_data: PackedByteArray, p_reliable: bool) -> void:
		due = p_due
		data = p_data
		reliable = p_reliable


var inner: Transport
var tuning: NetTuning
var lost: int = 0
var _rng := RandomNumberGenerator.new()
var _now: float = 0.0
var _out: Array[Held] = []
var _in: Array[Held] = []
var _last_reliable: float = 0.0
var _stall_until: float = 0.0
var _next_stall: float = 0.0


func _init(p_inner: Transport, p_tuning: NetTuning, seed_value: int = 1) -> void:
	inner = p_inner
	tuning = p_tuning
	_rng.seed = seed_value
	state = inner.state


func host(port: int, bind: String = "*") -> Error:
	var error: Error = inner.host(port, bind)
	state = inner.state
	return error


func join(addresses: PackedStringArray, port: int) -> Error:
	var error: Error = inner.join(addresses, port)
	state = inner.state
	return error


func arrivals() -> Array[Transport]:
	var got: Array[Transport] = []
	for line: Transport in inner.arrivals():
		got.append(BadNet.new(line, tuning, _rng.randi()))
	return got


func send(data: PackedByteArray, reliable: bool) -> void:
	var wait: float = _delay()
	if _rng.randf() * 100.0 < tuning.fake_loss:
		lost += 1
		if not reliable:
			return
		# A real one would notice and send it again.
		wait += tuning.fake_ping * 1.5 + 30.0
	if wait <= 0.0 and _out.is_empty():
		inner.send(data, reliable)
		return
	var due: float = _now + wait
	if reliable:
		_last_reliable = maxf(_last_reliable, due)
		due = _last_reliable
	_out.append(Held.new(due, data, reliable))


func receive() -> Array[PackedByteArray]:
	var got: Array[PackedByteArray] = []
	for held: Held in _take_due(_in):
		got.append(held.data)
	return got


func poll(now: float) -> void:
	_now = now
	for held: Held in _take_due(_out):
		inner.send(held.data, held.reliable)
	inner.poll(now)
	state = inner.state
	for data: PackedByteArray in inner.receive():
		# The first byte says what it is: only the constant streams get lost.
		var reliable: bool = data.is_empty() or data[0] not in Link.STREAMS
		if not reliable and _rng.randf() * 100.0 < tuning.fake_loss:
			lost += 1
			continue
		var due: float = now + _delay()
		if reliable and not _in.is_empty():
			for held: Held in _in:
				if held.reliable:
					due = maxf(due, held.due)
		_in.append(Held.new(due, data, reliable))


func drop() -> void:
	# Say goodbye properly before hanging up.
	for held: Held in _out:
		if held.reliable:
			inner.send(held.data, true)
	_out.clear()
	_in.clear()
	inner.drop()
	state = inner.state


func close() -> void:
	drop()
	inner.close()
	state = State.CLOSED


func ping() -> float:
	return inner.ping() + tuning.fake_ping


func wobble() -> float:
	return inner.wobble() + tuning.fake_jitter * 0.5


func _delay() -> float:
	var wait: float = tuning.fake_ping * 0.5 + _rng.randf() * tuning.fake_jitter
	if tuning.fake_stall > 0.0:
		if _now >= _next_stall:
			_stall_until = _now + tuning.fake_stall * _rng.randf_range(0.5, 1.0)
			_next_stall = _stall_until + _rng.randf_range(1500.0, 4500.0)
		wait += maxf(_stall_until - _now, 0.0)
	return wait


## Takes out what has waited long enough, oldest first.
func _take_due(from: Array[Held]) -> Array[Held]:
	var due: Array[Held] = []
	for held: Held in from:
		if held.due <= _now:
			due.append(held)
	for held: Held in due:
		from.erase(held)
	due.sort_custom(func(a: Held, b: Held) -> bool: return a.due < b.due)
	return due
