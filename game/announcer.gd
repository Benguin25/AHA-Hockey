class_name Announcer
extends Node
## The arena's own announcer, over the loudspeakers: goals, penalties, the three stars and whatever
## goofy thing is going on. Every line is in assets/audio/pa (tools/make_announcer.py). A sentence is
## put together out of a few of them: the team, "scored by number", 62.

const FOLDER := "res://assets/audio/pa/"
const BUS := &"Announcer"
## Seconds the horn has to itself after a goal, and the whistle after a foul.
const AFTER_HORN: float = 3.4
const AFTER_WHISTLE: float = 0.9
## What still waits this long is old news.
const STALE: float = 9.0
## The end of one piece still echoes when the next begins.
const ECHO: float = 0.72
const BREATH: float = 0.25
## How many ways there are to say each goofy thing.
const WAYS: int = 2


class Speech:
	var parts: PackedStringArray
	var wait: float
	var age: float = 0.0


## Nobody has loudspeakers on a pond.
var outdoors: bool = false
var level: float = 1.0:
	set(value):
		level = value
		AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS), value <= 0.0)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS), linear_to_db(maxf(value, 0.001)))
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _waiting: Array[Speech] = []
## Seconds until he can go on.
var _busy: float = 0.0
var _last_way: Dictionary[String, int] = {}


func _ready() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	for i: int in 3:
		var player := AudioStreamPlayer.new()
		player.bus = BUS
		add_child(player)
		_players.append(player)


func say(parts: PackedStringArray, wait: float = 0.0) -> void:
	if outdoors or parts.is_empty():
		return
	var one := Speech.new()
	one.parts = parts
	one.wait = wait
	_waiting.append(one)


func hush() -> void:
	_waiting.clear()
	_busy = 0.0
	for player: AudioStreamPlayer in _players:
		player.stop()


func on_event(e: SimEvent, sim: MatchSim, stats: MatchStats) -> void:
	match e.type:
		SimEvent.GOAL:
			if sim.config.periods > 0 and e.detail != "shootout":
				_waiting.clear()
				say(goal(e.team, sim.skaters[Hud.scorer_of(e, sim)].man, stats.helpers), AFTER_HORN)
		SimEvent.PENALTY:
			if e.skater >= 0:
				say(penalty(e.team, sim.skaters[e.skater].man, e.detail, e.power, e.power > Referee.length_of(sim, false) * 1.01), AFTER_WHISTLE)
		SimEvent.GOOFY:
			if e.detail == Goofy.FAN_DOWN:
				# Whatever he was going to say about the man, this is better.
				_waiting.clear()
				joke(e.detail, 0.8)


static func goal(team: int, man: int, helpers: Array[int]) -> PackedStringArray:
	var parts: PackedStringArray = [_team(team), "line_goal"]
	if _number(team, man) == "":
		return parts
	parts.append_array(["line_scored_by", _number(team, man)])
	for i: int in helpers.size():
		if _number(team, helpers[i]) != "":
			parts.append_array(["line_helped_by" if i == 0 else "line_and", _number(team, helpers[i])])
	return parts


## No time to serve means a penalty shot.
static func penalty(team: int, man: int, kind: String, time: float, major: bool) -> PackedStringArray:
	if time <= 0.0:
		return ["line_penalty_shot"]
	if _number(team, man) == "" or kind not in Penalty.KINDS:
		return []
	return [_team(team), "line_penalty", _number(team, man), ("major_" if major else "for_") + kind]


## Which is 0 for the first star.
func star(which: int, who: Vector2i) -> void:
	_waiting.clear()
	if who.y == MatchStats.GOALIE:
		say(["line_star_%d_goalie" % which, _team(who.x)], 0.3)
	else:
		say(["line_star_%d" % which, _number(who.x, who.y), _team(who.x)], 0.3)


## Something about what is going on out there, never the same thing twice running.
func joke(what: String, wait: float) -> void:
	var way: int = 3 - _last_way[what] if what in _last_way else randi_range(1, WAYS)
	_last_way[what] = way
	say(["line_%s_%d" % [what, way]], wait)


static func _team(side: int) -> String:
	return "team_" + League.CLUBS[League.now.clubs[side]].get_file().get_basename()


static func _number(team: int, man: int) -> String:
	var numbers: PackedInt32Array = League.team(team).player_numbers
	return "n_%d" % numbers[man] if man >= 0 and man < numbers.size() and numbers[man] >= 1 and numbers[man] <= 99 else ""


func _process(dt: float) -> void:
	_busy = maxf(_busy - dt, 0.0)
	for one: Speech in _waiting:
		one.age += dt
	if _busy > 0.0 or _waiting.is_empty():
		return
	var now: Speech = _waiting[0]
	if now.age < now.wait:
		return
	if now.age > now.wait + STALE:
		_waiting.remove_at(0)
		return
	var part: String = now.parts[0]
	now.parts.remove_at(0)
	# A sentence that has begun is never too old to finish.
	now.age = now.wait
	if now.parts.is_empty():
		_waiting.remove_at(0)
	var path: String = FOLDER + part + ".ogg"
	if part == "" or not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path) as AudioStream
	var player: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	if player.is_inside_tree():
		player.play()
	_busy = maxf(stream.get_length() - ECHO, 0.1) + (BREATH if now.parts.is_empty() else 0.0)
