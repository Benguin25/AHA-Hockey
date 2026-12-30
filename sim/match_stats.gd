class_name MatchStats
extends RefCounted
## Counts what happened in a match by listening to its events.

## A goal this soon after a save or post is a rebound.
const REBOUND_TIME: float = 2.5
const GOALIE: int = -1
const MOMENTS: Array[StringName] = [SimEvent.GLASS_BREAK, SimEvent.OVER_BOARDS, SimEvent.GOALIE_DOWN, SimEvent.INJURY, SimEvent.FIGHT_OFFER, SimEvent.FIGHT_OVER, SimEvent.GOALIE_OUT]

var shots: Array[int] = [0, 0]
## Shots that were saved or went in.
var on_goal: Array[int] = [0, 0]
var saves: Array[int] = [0, 0]
var passes: Array[int] = [0, 0]
var passes_done: Array[int] = [0, 0]
var hits: Array[int] = [0, 0]
var knock_downs: Array[int] = [0, 0]
var faceoffs: Array[int] = [0, 0]
var steals: Array[int] = [0, 0]
var freezes: int = 0
## Times a goalie caught or picked one up, and times he passed it on.
var holds: int = 0
var goalie_passes: int = 0
var one_timers: int = 0
## Pucks that jumped off a stick: fumbled passes, and other people's passes tipped.
var bobbles: int = 0
var deflections: int = 0
var body_hits: int = 0
## Shots that hit somebody on the other team, by the team that blocked.
var blocks: Array[int] = [0, 0]
## The big moments: "smash", "glass_break", "over_boards", "goalie_down", "injury" and so on.
var moments: Dictionary[String, int] = {}
## Times in the box, times a man up and goals scored that way.
var penalties: Array[int] = [0, 0]
var power_plays: Array[int] = [0, 0]
var power_play_goals: Array[int] = [0, 0]
var short_goals: Array[int] = [0, 0]
var penalty_kinds: Dictionary[String, int] = {}
var offsides: int = 0
var icings: int = 0
var solo_tries: Array[int] = [0, 0]
var solo_goals: Array[int] = [0, 0]
## One entry per goal: how it was scored.
var goals: Array[Dictionary] = []
## Longest time in seconds the puck did not move during play.
var longest_still: float = 0.0
var bad_numbers: int = 0
## Seconds of play with the puck on a stick, and loose, and how often it was taken.
var carried_time: float = 0.0
var loose_time: float = 0.0
var possessions: int = 0
var shot_distances: Array[float] = []
var _owner_team: int = -1
## Seconds the puck was in the other team's zone.
var zone_time: Array[float] = [0.0, 0.0]
## Goals and penalties in order, for the period end: what, team, man, period, clock and which penalty.
var sheet: Array[Dictionary] = []
## What every man did, by (team, man). A goalie is GOALIE. For the three stars.
var men: Dictionary[Vector2i, Dictionary] = {}
## The men with an assist on the last goal, the nearest to it first.
var helpers: Array[int] = []
## Who of the team with the puck had it last, by man.
var _had_it: Array[int] = []
var _had_it_team: int = -1

var _still: float = 0.0
var _shot: Dictionary = {}
var _last_stop_tick: int = -100000


func update(sim: MatchSim) -> void:
	for e: SimEvent in sim.events:
		_count(e, sim)
	if sim.phase == MatchSim.Phase.PLAY and sim.solo == null and absf(sim.puck.pos.z) > sim.rink.blue_line_z():
		zone_time[0 if sim.puck.pos.z * MatchSim.attack_dir(0) > 0.0 else 1] += MatchSim.DT
	if sim.phase == MatchSim.Phase.PLAY:
		if sim.puck.carrier != PuckState.NOBODY:
			carried_time += MatchSim.DT
			var team: int = sim.skaters[sim.puck.carrier].team
			possessions += int(team != _owner_team)
			_owner_team = team
		elif sim.puck.pass_team < 0 and sim.held_by < 0:
			loose_time += MatchSim.DT
	if sim.phase == MatchSim.Phase.PLAY and sim.held_by < 0 and sim.puck.vel.length() < 0.05:
		_still += MatchSim.DT
		longest_still = maxf(longest_still, _still)
		if _still > 2.5 and _still - MatchSim.DT <= 2.5:
			printerr("still 2.5 s: tick %d puck %s carrier %d solo %s fight %s, %s" % [sim.tick_count, sim.puck.pos, sim.puck.carrier, sim.solo != null, sim.fight != null,
				sim.active.map(func(s: SkaterState) -> String: return "%d %s v%.1f stun %.1f" % [s.id, s.pos, s.vel.length(), s.stun_left])])
	else:
		_still = 0.0
	if not sim.puck.pos.is_finite() or not sim.puck.vel.is_finite():
		bad_numbers += 1
	for s: SkaterState in sim.skaters:
		if not s.pos.is_finite() or not s.vel.is_finite():
			bad_numbers += 1


func add_to(team: int, man: int, what: String) -> void:
	var key := Vector2i(team, man)
	if not men.has(key):
		men[key] = {}
	men[key][what] = int(men[key].get(what, 0)) + 1


## What each man did, for the stars. The last two before the scorer get an assist.
func _count_man(e: SimEvent, sim: MatchSim) -> void:
	if sim.shootout != null and sim.config.mode != MatchConfig.Mode.DUEL:
		return
	var man: int = sim.skaters[e.skater].man if e.skater >= 0 and e.skater < sim.skaters.size() else GOALIE
	match e.type:
		SimEvent.PICKUP, SimEvent.PASS, SimEvent.SHOT:
			if e.team != _had_it_team:
				_had_it.clear()
				_had_it_team = e.team
			if man != GOALIE:
				_had_it.erase(man)
				_had_it.append(man)
		SimEvent.SAVE:
			add_to(e.team, GOALIE, "save")
		SimEvent.HIT:
			add_to(e.team, man, "smash" if e.detail == "smash" else "hit")
		SimEvent.POKE, SimEvent.STICK_LIFT:
			if e.detail == "won":
				add_to(e.team, man, "steal")
		SimEvent.BODY:
			if _had_it_team >= 0 and _had_it_team != e.team and man != GOALIE:
				add_to(e.team, man, "block")
		SimEvent.PENALTY:
			sheet.append({"what": "penalty", "team": e.team, "man": man, "period": sim.period, "clock": sim.clock, "detail": e.detail})
		SimEvent.GOAL:
			var scorer: int = sim.skaters[Celly.scorer_of(sim, e.skater, e.team, e.pos)].man
			add_to(e.team, scorer, "goal")
			add_to(1 - e.team, GOALIE, "against")
			helpers.clear()
			if _had_it_team == e.team:
				_had_it.erase(scorer)
				for helper: int in _had_it.slice(-2):
					add_to(e.team, helper, "assist")
					helpers.push_front(helper)
			sheet.append({"what": "goal", "team": e.team, "man": scorer, "period": sim.period, "clock": sim.clock, "detail": ""})
			_had_it.clear()


## The three who did the most, best first, as (team, man).
func stars(sim: MatchSim, worth: StarTuning) -> Array[Vector2i]:
	var points: Dictionary[Vector2i, float] = {}
	for key: Vector2i in men:
		var sum: float = worth.winner if sim.score[key.x] > sim.score[1 - key.x] else 0.0
		for what: String in men[key]:
			sum += float(worth.get(what)) * int(men[key][what])
		points[key] = sum
	var best: Array[Vector2i] = points.keys()
	# The same points: the one who comes first, so both PCs of an online game agree.
	best.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a < b if is_equal_approx(points[a], points[b]) else points[a] > points[b])
	return best.slice(0, 3)


func _count(e: SimEvent, sim: MatchSim) -> void:
	_count_man(e, sim)
	if e.type in MOMENTS or e.detail in ["smash", "cross", "slash"]:
		var word: String = String(e.type) if e.type in MOMENTS else e.detail
		moments[word] = moments.get(word, 0) + 1
	if e.type == SimEvent.GOAL and not sim.goalies.is_empty() and not sim.goalies[1 - e.team].in_net():
		moments["empty_net"] = moments.get("empty_net", 0) + 1
	match e.type:
		SimEvent.SHOT:
			if sim.shootout != null and sim.config.mode != MatchConfig.Mode.DUEL:
				return
			shots[e.team] += 1
			if e.detail == "one_timer":
				one_timers += 1
			_remember_shot(e, sim)
		SimEvent.SAVE:
			if sim.shootout != null and sim.config.mode != MatchConfig.Mode.DUEL:
				return
			saves[e.team] += 1
			on_goal[1 - e.team] += 1
			_last_stop_tick = e.tick
		SimEvent.GOALIE_TOUCH, SimEvent.POST:
			_last_stop_tick = e.tick
		SimEvent.GOAL:
			if e.detail != "":
				return
			on_goal[e.team] += 1
			_add_goal(e, sim)
			var up: int = sim.count_of(e.team) - sim.count_of(1 - e.team)
			power_play_goals[e.team] += int(up > 0)
			short_goals[e.team] += int(up < 0)
		SimEvent.PENALTY:
			penalties[e.team] += int(e.power > 0.0)
			power_plays[1 - e.team] += int(e.power > 0.0)
			penalty_kinds[e.detail] = penalty_kinds.get(e.detail, 0) + 1
		SimEvent.SOLO_DONE:
			solo_tries[e.team] += 1
			solo_goals[e.team] += int(e.detail == "scored")
		SimEvent.GOALIE_HOLD:
			holds += 1
		SimEvent.PASS:
			goalie_passes += int(e.skater < 0)
			if e.other >= 0:
				passes[e.team] += 1
			_shot = {}
		SimEvent.PASS_DONE:
			passes_done[e.team] += 1
		SimEvent.PICKUP:
			_shot = {}
		SimEvent.HIT:
			hits[e.team] += 1
			if e.flattened():
				knock_downs[e.team] += 1
		SimEvent.POKE, SimEvent.STICK_LIFT:
			if e.detail == "won":
				steals[e.team] += 1
		SimEvent.FACEOFF_WON:
			faceoffs[e.team] += 1
			_last_stop_tick = -100000
		SimEvent.TOUCH:
			bobbles += int(e.detail == "bobble")
			deflections += int(e.detail == "deflect")
		SimEvent.BODY:
			body_hits += 1
			if not _shot.is_empty() and _shot["team"] != e.team and not _shot.get("blocked", false):
				blocks[e.team] += 1
				_shot["blocked"] = true
		SimEvent.WHISTLE:
			offsides += int(e.detail == "offside")
			icings += int(e.detail == "icing")
			if e.detail in ["over_glass", "over_bench"]:
				moments[e.detail] = moments.get(e.detail, 0) + 1
		SimEvent.FREEZE:
			freezes += 1


func _remember_shot(e: SimEvent, sim: MatchSim) -> void:
	var net := Vector2(0.0, sim.rink.goal_line_z() * MatchSim.attack_dir(e.team))
	var from := Vector2(e.pos.x, e.pos.z)
	_shot = {
		"kind": e.detail,
		"team": e.team,
		"distance": from.distance_to(net),
		"angle": rad_to_deg(absf((from - net).angle_to(-net))),
		"rebound": (e.tick - _last_stop_tick) * MatchSim.DT < REBOUND_TIME,
		"off_line": 0.0,
	}
	shot_distances.append(from.distance_to(net))
	if not sim.goalies.is_empty():
		var g: GoalieState = sim.goalies[1 - e.team]
		var path := Vector2(sim.puck.vel.x, sim.puck.vel.z).normalized() * from.distance_to(net)
		_shot["off_line"] = Geometry2D.get_closest_point_to_segment(g.pos, from, from + path).distance_to(g.pos)


func _add_goal(e: SimEvent, sim: MatchSim) -> void:
	var goal: Dictionary = _shot.duplicate()
	if goal.is_empty() or goal["team"] != e.team:
		# Carried in, a pass that went in, or off a defender.
		goal = {"kind": "no_shot", "distance": 0.0, "angle": 0.0, "rebound": false, "off_line": 0.0}
	goal["team"] = e.team
	goal["deflected"] = goal["kind"] != "no_shot" and _last_stop_tick > e.tick - 60 and not goal["rebound"]
	goal["period"] = sim.period
	goal["clock"] = sim.clock
	goals.append(goal)
