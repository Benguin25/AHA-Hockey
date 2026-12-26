class_name LineQuality
extends RefCounted
## How good the connection is, told from the gaps between messages that should
## come many times a second, and the ping. Judged once a second.

enum Level { GOOD, UNSTABLE, BAD }
const WORDS: Array[String] = ["GOOD", "UNSTABLE", "BAD"]
## The worst of this many seconds is shown, so it does not flicker.
const REMEMBER: int = 3
const SECOND: float = 1000.0

var level: Level = Level.GOOD
var _tuning: NetTuning
var _heard_at: float = -1.0
var _worst_gap: float = 0.0
var _second_from: float = -1.0
var _lately: Array[Level] = []
var _seconds: Array[int] = [0, 0, 0]
var _ping_sum: float = 0.0


func _init(tuning: NetTuning) -> void:
	_tuning = tuning


func heard(now: float) -> void:
	if _heard_at >= 0.0:
		_worst_gap = maxf(_worst_gap, now - _heard_at)
	_heard_at = now


## Call often. Not running means nothing is sent, as in a pause, so nothing counts.
func step(now: float, ping: float, running: bool) -> void:
	if not running:
		_heard_at = -1.0
		_second_from = -1.0
		_worst_gap = 0.0
		return
	if _heard_at < 0.0:
		_heard_at = now
	if _second_from < 0.0:
		_second_from = now
	if now - _second_from < SECOND:
		return
	_second_from = now
	var gap: float = maxf(_worst_gap, now - _heard_at)
	_worst_gap = 0.0
	var this: Level = Level.GOOD
	if gap > _tuning.bad_gap or ping > _tuning.bad_ping:
		this = Level.BAD
	elif gap > _tuning.good_gap or ping > _tuning.good_ping:
		this = Level.UNSTABLE
	_seconds[this] += 1
	_ping_sum += ping
	_lately.append(this)
	if _lately.size() > REMEMBER:
		_lately.pop_front()
	level = _lately.max() as Level


## For after the game. Empty if there was hardly any of it.
func summary() -> String:
	var all: int = _seconds[0] + _seconds[1] + _seconds[2]
	if all < 5:
		return ""
	return "CONNECTION   %d MS ON AVERAGE.  GOOD %d%%,  UNSTABLE %d%%,  BAD %d%% OF THE GAME" % [roundi(_ping_sum / all),
		roundi(_seconds[0] * 100.0 / all), roundi(_seconds[1] * 100.0 / all), roundi(_seconds[2] * 100.0 / all)]
