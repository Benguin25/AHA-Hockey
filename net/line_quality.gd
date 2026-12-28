class_name LineQuality
extends RefCounted
## How good the connection is, told from the gaps between messages that should
## come many times a second, and the ping. Judged once a second.

enum Level { GOOD, UNSTABLE, BAD }
const WORDS: Array[String] = ["GOOD", "UNSTABLE", "BAD"]
## The worst of this many seconds is shown, so it does not flicker.
const REMEMBER: int = 3
const SECOND: float = 1000.0
## A late message is about this many times as late as the ping usually varies.
const SWINGS: float = 2.0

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


## While nothing is being sent, as in the lobby: from the ping and how much it goes up and down.
static func guess(ping: float, wobble: float, limits: NetTuning) -> Level:
	var gap: float = SECOND / MatchSim.TICKS_PER_SECOND * limits.send_every + wobble * SWINGS
	if ping > limits.bad_ping or gap > limits.bad_gap:
		return Level.BAD
	return Level.UNSTABLE if ping > limits.good_ping or gap > limits.good_gap else Level.GOOD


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


## For after the game. Empty if there was hardly any of it. With a name it is one short line.
func summary(who: String = "") -> String:
	var all: int = _seconds[0] + _seconds[1] + _seconds[2]
	if all < 5:
		return ""
	if who != "":
		return "%s: %d ms, good %d%% of the game" % [who, roundi(_ping_sum / all), roundi(_seconds[0] * 100.0 / all)]
	return "Connection: %d ms on average\nGood %d%%, unstable %d%%, bad %d%% of the game" % [roundi(_ping_sum / all),
		roundi(_seconds[0] * 100.0 / all), roundi(_seconds[1] * 100.0 / all), roundi(_seconds[2] * 100.0 / all)]
