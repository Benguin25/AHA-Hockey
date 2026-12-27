class_name Shuffle
extends RefCounted
## Goes through every number below count in a random order, then again in another one.
## Never the same number twice running. Only for sound: the match has its own dice.

var _count: int = 0
var _left: Array[int] = []
var _last: int = -1


func _init(count: int) -> void:
	_count = count


func next() -> int:
	if _left.is_empty():
		for i: int in _count:
			_left.append(i)
		_left.shuffle()
		if _count > 1 and _left.back() == _last:
			_left.push_front(_left.pop_back())
	_last = _left.pop_back()
	return _last
