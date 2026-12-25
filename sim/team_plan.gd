class_name TeamPlan
extends RefCounted
## Hands out one job per skater so a team does not all chase the puck. Works for
## any team size, and counts humans like everyone else.

enum Job { NONE, CARRY, RECEIVE, CHASE, SUPPORT, SAFETY }

const ACROSS: Array[float] = [-9.0, -5.5, -2.0, 2.0, 5.5, 9.0]
const AHEAD: Array[float] = [-6.0, -1.0, 4.0, 9.0, 14.0]

var team: int
var jobs: Dictionary[int, Job] = {}
var spots: Dictionary[int, Vector2] = {}

var _wait: float = 0.0


func _init(p_team: int) -> void:
	team = p_team


func update(sim: MatchSim) -> void:
	_wait -= MatchSim.DT
	var mine: Array[SkaterState] = []
	for s: SkaterState in sim.skaters:
		if s.team == team:
			mine.append(s)
	if mine.is_empty():
		return
	var lead: SkaterState = _lead(sim, mine)
	if _wait > 0.0 and jobs.get(lead.id, Job.NONE) != Job.SUPPORT and jobs.has(lead.id):
		return
	_wait = sim.ai.spot_interval
	mine.erase(lead)
	jobs[lead.id] = Job.CHASE
	if sim.puck.carrier == lead.id:
		jobs[lead.id] = Job.CARRY
	elif sim.puck.pass_target == lead.id:
		jobs[lead.id] = Job.RECEIVE
	_attack(sim, mine)


## Whoever has the puck, is about to, or is closest to it.
func _lead(sim: MatchSim, mine: Array[SkaterState]) -> SkaterState:
	for id: int in [sim.puck.carrier, sim.puck.pass_target]:
		if id >= 0 and sim.skaters[id].team == team:
			return sim.skaters[id]
	var best: SkaterState = mine[0]
	var best_time: float = INF
	for s: SkaterState in mine:
		var time: float = IceSense.meet_puck(sim, s).y
		if s.id == sim.puck.last_touch and s.pickup_wait > 0.0:
			time += s.pickup_wait
		if time < best_time:
			best_time = time
			best = s
	return best


## Everyone without the puck finds space. With enough skaters, the deepest one
## stays behind the play.
func _attack(sim: MatchSim, others: Array[SkaterState]) -> void:
	var dir: float = MatchSim.attack_dir(team)
	others.sort_custom(func(a: SkaterState, b: SkaterState) -> bool: return a.pos.y * dir < b.pos.y * dir)
	var taken: Array[Vector2] = []
	for i: int in others.size():
		var s: SkaterState = others[i]
		var safety: bool = i == 0 and others.size() > 1
		jobs[s.id] = Job.SAFETY if safety else Job.SUPPORT
		spots[s.id] = _best_spot(sim, s, safety, taken)
		taken.append(spots[s.id])


func _best_spot(sim: MatchSim, s: SkaterState, safety: bool, taken: Array[Vector2]) -> Vector2:
	var t: AiTuning = sim.ai
	var dir: float = MatchSim.attack_dir(team)
	var puck: Vector2 = sim.puck.flat_pos()
	var deepest: float = sim.rink.goal_line_z() - 2.0
	var best := s.pos
	var best_score: float = -INF
	for ahead: float in AHEAD:
		var up_ice: float = puck.y * dir + ahead
		if safety:
			# Never past the top of the circles, so somebody is always back.
			up_ice = minf(puck.y * dir - t.safety_gap - ahead * 0.25, sim.rink.blue_line_z() + 4.0)
		up_ice = clampf(up_ice, -deepest, deepest)
		for x: float in ACROSS:
			var spot := Vector2(x, up_ice * dir)
			var pass_length: float = spot.distance_to(puck)
			var score: float = t.weight_open * minf(IceSense.opponent_gap(sim, spot, team) / t.open_distance, 1.0)
			score += t.weight_lane * clampf(
				IceSense.lane_room(sim, puck, spot, sim.tuning.pass_speed_max, team) * 0.5, -1.0, 1.0)
			score -= maxf(pass_length / t.longest_pass - 1.0, 0.0) * 3.0
			score -= t.weight_travel * spot.distance_to(s.pos) / t.longest_pass
			if not safety:
				score += t.weight_threat * IceSense.shot_view(sim, spot, team) * 2.0
				score += t.weight_ahead * clampf(ahead / 14.0, -1.0, 1.0)
			score -= t.weight_spread * maxf(1.0 - pass_length / t.spread_distance, 0.0)
			for other: Vector2 in taken:
				score -= t.weight_spread * maxf(1.0 - spot.distance_to(other) / t.spread_distance, 0.0)
			if score > best_score:
				best_score = score
				best = spot
	return best
