class_name Goofy
extends RefCounted
## The goofy things that happen between whistles. The sim picks one with its own dice, waits
## for it and says so. What it looks like is up to whoever draws it. Nothing here touches the
## puck, the score or who plays. Only there when chaos is more than nothing.

const AMBULANCE: String = "ambulance"
## The ambulance, but it drives over him first.
const RUN_OVER: String = "run_over"
const FIRE_TRUCK: String = "fire_truck"
const HATS: String = "hats"
const HOT_DOGS: String = "hot_dogs"
const TRASH: String = "trash"
const BEATING: String = "ref_beating"
const ZAMBONI: String = "zamboni"
const FAN: String = "fan"
const FAN_DOWN: String = "fan_down"
const CANNON: String = "shirt_cannon"
const MASCOTS: String = "mascots"
const STANDS: String = "stands"
## These need no reason.
const ANY: Array[String] = [HOT_DOGS, ZAMBONI, FAN, CANNON, MASCOTS, STANDS]
const HAT_TRICK: int = 3
## Seeds for a fan's way round the ice.
const WAYS: int = 1000

## What goes on in this stop, or empty.
var act: String = ""
## Which way the fan runs, seconds he has been out there, and if somebody got him.
var way: int = 0
var clock: float = 0.0
var caught: bool = false
## Nothing has been picked for this stop yet.
var _open: bool = false
var _last: String = ""
## Stops since the last one.
var _rest: int = 0
## Goals of everybody in this game, by team and place on the roster.
var _goals: Dictionary[int, int] = {}
var _scorer: int = -1
var _guilty: int = -1


## Play stopped. What was going on before is over.
func at_stop() -> void:
	act = ""
	_open = true
	_rest += 1


## The next faceoff.
func finish() -> void:
	act = ""
	_open = false
	_scorer = -1
	_guilty = -1


## An ambulance for the man who is hurt, and not two men with a stretcher.
func takes_hurt(sim: MatchSim, s: SkaterState) -> bool:
	if not _may(sim) or sim.rng.randf() >= sim.config.chaos * sim.tuning.goofy_ambulance:
		return false
	_begin(sim, RUN_OVER if sim.rng.randf() < sim.tuning.goofy_run_over else AMBULANCE, s)
	return true


## Seconds of the stop that belong to it.
func time(t: SimTuning) -> float:
	return time_of(act, t)


static func time_of(what: String, t: SimTuning) -> float:
	match what:
		"":
			return 0.0
		AMBULANCE, RUN_OVER:
			return t.goofy_ambulance_time
		HATS:
			return t.goofy_hats_time
		FAN:
			return t.goofy_fan_time
	return t.goofy_time


## Everything about the stop is known now: who scored, and who sits.
func choose(sim: MatchSim) -> void:
	if not _open:
		return
	_open = false
	if act != "" or not _may(sim) or sim.is_decided() or sim._period_over:
		return
	var t: SimTuning = sim.tuning
	var chaos: float = sim.config.chaos
	if _scorer >= 0:
		var s: SkaterState = sim.skaters[_scorer]
		var many: int = _goals.get(_key(s), 0)
		if many >= HAT_TRICK and many % HAT_TRICK == 0:
			_begin(sim, HATS, s)
		elif many >= t.goofy_hot_goals and sim.rng.randf() < chaos * t.goofy_fire_truck:
			_begin(sim, FIRE_TRUCK, s)
	elif _guilty >= 0:
		var s: SkaterState = sim.skaters[_guilty]
		if sim.rng.randf() < chaos * t.goofy_beating:
			_begin(sim, BEATING, s)
		elif s.team == 0 and sim.rng.randf() < chaos * t.goofy_trash:
			_begin(sim, TRASH, s)
	elif _rest > t.goofy_rest and sim.rng.randf() < chaos * t.goofy_chance:
		var left: Array[String] = ANY.duplicate()
		left.erase(_last)
		_begin(sim, left[sim.rng.randi_range(0, left.size() - 1)], null)
		_last = act
		_rest = 0
	if act != "":
		sim.dead_timer += time(t)


## After everything else in a tick.
func step(sim: MatchSim) -> void:
	for e: SimEvent in sim.events:
		if e.type == SimEvent.GOAL and e.detail != "shootout":
			_scorer = Celly.scorer_of(sim, e.skater, e.team, e.pos)
			if _scorer >= 0:
				var key: int = _key(sim.skaters[_scorer])
				_goals[key] = _goals.get(key, 0) + 1
		elif e.type == SimEvent.PENALTY and e.skater >= 0:
			_guilty = e.skater
	if act == FAN and not caught and sim.phase == MatchSim.Phase.DEAD:
		_run(sim)


## Where a fan with this way in mind is after so many seconds. He comes over the boards and
## then runs in loops, clear of both nets.
static func fan_at(rink: RinkSpec, p_way: int, seconds: float) -> Vector2:
	var side: float = 1.0 if p_way % 2 == 0 else -1.0
	var other: float = 1.0 if p_way % 4 < 2 else -1.0
	var share: float = float(p_way) / WAYS
	var wide: float = rink.half_width() - 2.0
	var long: float = rink.goal_line_z() * 0.62
	var over: float = lerpf(rink.half_width() / wide, 1.0, smoothstep(0.0, 0.7, seconds))
	return Vector2(cos(seconds * lerpf(0.50, 0.72, share)) * side * wide * over,
		sin(seconds * lerpf(0.30, 0.42, share) * other + (share - 0.5) * 1.6) * long)


## He runs until somebody skates into him.
func _run(sim: MatchSim) -> void:
	var since: float = _fan_starts(sim)
	if since < 0.0:
		return
	clock = since
	if since < sim.tuning.goofy_fan_grace:
		return
	var at: Vector2 = fan_at(sim.rink, way, clock)
	for s: SkaterState in sim.active:
		if not s.down and s.pos.distance_to(at) < sim.tuning.goofy_fan_reach and s.vel.length() > sim.tuning.goofy_fan_speed:
			caught = true
			sim.emit(SimEvent.GOOFY, sim.on_ice(at), s.id, s.vel.length(), FAN_DOWN, s.team)
			return


## Seconds since he came on, or less than nothing.
func _fan_starts(sim: MatchSim) -> float:
	var glass: float = sim.tuning.glass_fix_time if sim.glass_out else 0.0
	return sim.tuning.goofy_fan_time - (sim.dead_timer - glass)


func _begin(sim: MatchSim, what: String, s: SkaterState) -> void:
	act = what
	way = sim.rng.randi_range(0, WAYS - 1)
	clock = 0.0
	caught = false
	sim.emit(SimEvent.GOOFY, sim.on_ice(s.pos) if s != null else Vector3.ZERO, s.id if s != null else -1, float(way), what, s.team if s != null else -1)


static func _may(sim: MatchSim) -> bool:
	return sim.config.periods > 0 and sim.config.mode == MatchConfig.Mode.GAME and sim.whistle == null and sim.solo == null and sim.fight == null


static func _key(s: SkaterState) -> int:
	return s.team * 100 + s.man
