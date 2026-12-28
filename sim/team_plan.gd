class_name TeamPlan
extends RefCounted
## Hands out one job per skater so a team does not all chase the puck. Works for
## any team size, and counts humans like everyone else.

enum Job { NONE, CARRY, RECEIVE, CHASE, SUPPORT, SAFETY, PRESSURE, MARK, GUARD }

const ACROSS: Array[float] = [-9.0, -5.5, -2.0, 2.0, 5.5, 9.0]
const GRID_HALF_WIDTH: float = 12.955
const AHEAD: Array[float] = [-6.0, -1.0, 4.0, 9.0, 14.0]

var team: int
var jobs: Dictionary[int, Job] = {}
var spots: Dictionary[int, Vector2] = {}
## Who each marker is covering.
var marks: Dictionary[int, int] = {}

var _wait: float = 0.0
var _attacking: bool = true
## Seconds until a change of possession sinks in.
var _notice: float = 0.0


func _init(p_team: int) -> void:
	team = p_team


func update(sim: MatchSim) -> void:
	_wait -= MatchSim.DT
	var mine: Array[SkaterState] = []
	for s: SkaterState in sim.active:
		if s.team == team and not s.stickless and (sim.shifts == null or not sim.shifts.is_leaving(s.id)) and not GoaliePull.is_leaving(sim, s.id):
			mine.append(s)
	if mine.is_empty():
		return
	var lead: SkaterState = _lead(sim, mine)
	var attacking: bool = _should_attack(sim, lead)
	if attacking != _attacking:
		_notice += MatchSim.DT
		if _notice > sim.levels[team].read_time:
			_attacking = attacking
			_notice = 0.0
			_wait = 0.0
	else:
		_notice = 0.0
	var foe_has_it: bool = sim.team_in_control() == 1 - team
	# The one on the puck reacts at once. The rest re-think now and then.
	if _wait <= 0.0 or (sim.held_by != team and not is_on_puck(lead.id)):
		_wait = sim.ai.spot_interval
		mine.erase(lead)
		if _attacking or not _has_opponents(sim):
			_attack(sim, mine)
		else:
			_defend(sim, mine)
	if sim.held_by == team:
		# Our goalie has it, so everybody gets open.
		if _wait == sim.ai.spot_interval:
			mine.append(lead)
			_attack(sim, mine)
	elif sim.puck.carrier == lead.id:
		jobs[lead.id] = Job.CARRY
	elif sim.puck.pass_target == lead.id:
		jobs[lead.id] = Job.RECEIVE
	else:
		jobs[lead.id] = Job.PRESSURE if foe_has_it else Job.CHASE


## Someone came on or went off.
func rethink() -> void:
	_wait = 0.0


func is_on_puck(id: int) -> bool:
	return jobs.get(id, Job.NONE) in [Job.CARRY, Job.RECEIVE, Job.CHASE, Job.PRESSURE]


func _has_opponents(sim: MatchSim) -> bool:
	return sim.centre_of(1 - team) != null


## Attack when we have it, or will clearly win the race to a loose puck.
func _should_attack(sim: MatchSim, lead: SkaterState) -> bool:
	var control: int = sim.team_in_control()
	if control >= 0:
		return control == team
	var theirs: float = INF
	for s: SkaterState in sim.active:
		if s.team != team:
			theirs = minf(theirs, IceSense.meet_puck(sim, s).y)
	return IceSense.meet_puck(sim, lead).y + sim.ai.race_margin < theirs


## Whoever has the puck, is about to, or is closest to it.
func _lead(sim: MatchSim, mine: Array[SkaterState]) -> SkaterState:
	for id: int in [sim.puck.carrier, sim.puck.pass_target]:
		if id >= 0 and sim.skaters[id].team == team:
			return sim.skaters[id]
	var best: SkaterState = mine[0]
	var best_time: float = INF
	for s: SkaterState in mine:
		var time: float = IceSense.meet_puck(sim, s).y
		time = maxf(time, maxf(s.pickup_wait, s.fumble_left))
		if s.stun_left > 0.0:
			time += s.stun_left
		if sim.team_in_control() == 1 - team:
			# Chasing from behind is slower than meeting him from the net side.
			var net := Vector2(0.0, -sim.rink.goal_line_z() * MatchSim.attack_dir(team))
			var puck: Vector2 = sim.puck.flat_pos()
			if s.pos.distance_to(net) > puck.distance_to(net):
				time += sim.ai.beaten_cost
		# Do not keep swapping between two who are equally close, unless he is stuck.
		if jobs.get(s.id, Job.NONE) in [Job.CHASE, Job.PRESSURE] and s.vel.length() > sim.ai.stuck_speed:
			time -= 0.25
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
		# One stays back, or two when there are five.
		var safety: bool = i < others.size() / 2 and i < 2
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
	# The grid is for the normal rink. A wider one spreads them out more.
	var wide: float = sim.rink.half_width() / GRID_HALF_WIDTH
	var deep: bool = puck.y * dir > sim.rink.blue_line_z()
	var trouble: bool = (sim.puck.carrier != PuckState.NOBODY and sim.skaters[sim.puck.carrier].team == team
		and IceSense.opponent_gap(sim, puck, team) < t.trouble_distance)
	for ahead: float in AHEAD:
		var up_ice: float = puck.y * dir + ahead
		if safety:
			# Never past the top of the circles, so somebody is always back. In their
			# zone he comes up level, so there is a pass that is not backwards.
			up_ice = minf(puck.y * dir - (t.safety_gap_deep if deep else t.safety_gap) - ahead * 0.25, sim.rink.blue_line_z() + t.safety_deepest)
		up_ice = clampf(up_ice, -deepest, deepest)
		for x: float in ACROSS:
			var spot := Vector2(x * wide, up_ice * dir)
			var pass_length: float = spot.distance_to(puck)
			var score: float = t.weight_open * minf(IceSense.opponent_gap(sim, spot, team) / t.open_distance, 1.0)
			score += t.weight_lane * clampf(
				IceSense.lane_room(sim, puck, spot, sim.tuning.pass_speed_max, team) * 0.5, -1.0, 1.0)
			score -= maxf(pass_length / t.longest_pass - 1.0, 0.0) * 3.0
			if trouble:
				score += t.weight_outlet * clampf(2.0 - pass_length / t.short_pass, 0.0, 1.0)
			score -= t.weight_travel * spot.distance_to(s.pos) / t.longest_pass
			if not safety:
				score += t.weight_threat * minf(IceSense.shot_view(sim, spot, team) / t.enough_net, 1.0)
				score += t.weight_ahead * clampf(ahead / 14.0, -1.0, 1.0)
			score -= t.weight_spread * maxf(1.0 - pass_length / t.spread_distance, 0.0)
			for other: Vector2 in taken:
				score -= t.weight_spread * maxf(1.0 - spot.distance_to(other) / t.spread_distance, 0.0)
			if score > best_score:
				best_score = score
				best = spot
	return best


## One guards the way to the net until play is deep. Everyone else takes a man,
## the most dangerous one first.
func _defend(sim: MatchSim, others: Array[SkaterState]) -> void:
	marks.clear()
	var net := Vector2(0.0, -sim.rink.goal_line_z() * MatchSim.attack_dir(team))
	var by_net := func(a: SkaterState, b: SkaterState) -> bool:
		return a.pos.distance_to(net) < b.pos.distance_to(net)
	if sim.puck.flat_pos().distance_to(net) > sim.ai.guard_zone and not others.is_empty():
		others.sort_custom(by_net)
		jobs[others.pop_front().id] = Job.GUARD
	var foes: Array[SkaterState] = []
	for s: SkaterState in sim.active:
		if s.team != team and s.id != sim.puck.carrier and s.id != sim.puck.pass_target:
			foes.append(s)
	foes.sort_custom(by_net)
	for foe: SkaterState in foes:
		if others.is_empty():
			return
		var best: SkaterState = others[0]
		for s: SkaterState in others:
			if s.pos.distance_to(foe.pos) < best.pos.distance_to(foe.pos):
				best = s
		others.erase(best)
		jobs[best.id] = Job.MARK
		marks[best.id] = foe.id
	for s: SkaterState in others:
		jobs[s.id] = Job.GUARD
