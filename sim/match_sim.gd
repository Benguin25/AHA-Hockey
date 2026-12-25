class_name MatchSim
extends RefCounted
## The whole game state and the rules that move it forward one tick at a time.
## No nodes, cameras, sound or devices in here. Same seed + same inputs = same game.

const TICKS_PER_SECOND: int = 60
const DT: float = 1.0 / TICKS_PER_SECOND

var rink: RinkSpec
var tuning: SimTuning
var ai: AiTuning
## One difficulty per team.
var levels: Array[AiLevel] = []
var tick_count: int = 0
var skaters: Array[SkaterState] = []
var goalies: Array[GoalieState] = []
## One per team: who does what.
var plans: Array[TeamPlan] = []
var puck := PuckState.new()
## Goals for team 0 and team 1.
var score: Array[int] = [0, 0]
## Seconds until play restarts after a goal or a frozen puck. 0 during play.
var dead_timer: float = 0.0
## Team whose goalie is holding the puck, or -1.
var held_by: int = -1
## Everything that happened during the last tick.
var events: Array[SimEvent] = []

var _rng := RandomNumberGenerator.new()
var _physics: PuckPhysics
var _brains: Array[SkaterBrain] = []
## A shot is on its way and has not been counted as a save yet.
var _shot_live: bool = false


func _init(p_rink: RinkSpec, p_tuning: SimTuning, config: MatchConfig, seed_value: int,
		p_levels: Array[AiLevel] = [], p_ai: AiTuning = null) -> void:
	rink = p_rink
	tuning = p_tuning
	levels = p_levels
	ai = p_ai
	_rng.seed = seed_value
	_physics = PuckPhysics.new(rink, tuning)
	_add_team(0, config.skaters_team_0, config)
	_add_team(1, config.skaters_team_1, config)
	for team: int in 2:
		plans.append(TeamPlan.new(team))
	if config.goalies:
		for team: int in 2:
			var g := GoalieState.new()
			g.team = team
			g.end = -attack_dir(team)
			goalies.append(g)
	_reset_puck()
	for g: GoalieState in goalies:
		GoalieBrain.reset(g, self)


## Which way a team shoots: -1 is up the screen.
static func attack_dir(team: int) -> float:
	return -1.0 if team == 0 else 1.0


## One input per skater. An empty slot is played by the AI.
func tick(given: Array[SkaterInput]) -> void:
	assert(given.size() == skaters.size())
	events.clear()
	tick_count += 1
	var inputs: Array[SkaterInput] = _fill_inputs(given)

	for g: GoalieState in goalies:
		GoalieBrain.step(g, self, levels[g.team], _rng)
	for s: SkaterState in skaters:
		_move_skater(s, inputs[s.id])
	_separate_skaters()

	if dead_timer > 0.0:
		_wait_for_restart()
	else:
		_play(inputs)

	for s: SkaterState in skaters:
		s.shoot_was_down = inputs[s.id].shoot
		s.pass_was_down = inputs[s.id].pass_puck
		s.saucer_was_down = inputs[s.id].saucer
		s.deke_was_down = inputs[s.id].deke


func _fill_inputs(given: Array[SkaterInput]) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = given.duplicate()
	if null not in given:
		return inputs
	for plan: TeamPlan in plans:
		plan.update(self)
	for i: int in inputs.size():
		if inputs[i] == null:
			inputs[i] = _brains[i].think(self, skaters[i])
	return inputs


func _move_skater(s: SkaterState, input: SkaterInput) -> void:
	var has_puck: bool = puck.carrier == s.id
	s.pickup_wait = maxf(s.pickup_wait - DT, 0.0)
	s.deke_wait = maxf(s.deke_wait - DT, 0.0)
	s.deke_left = maxf(s.deke_left - DT, 0.0) if has_puck else 0.0
	s.one_timer_ready = input.shoot and _pass_coming_to(s)
	s.protecting = has_puck and input.protect and s.windup == 0.0
	if s.protecting:
		var threat: SkaterState = IceSense.nearest_opponent(self, s.pos, s.team)
		s.threat_angle = (threat.pos - s.pos).angle() if threat != null else s.facing
	if has_puck and input.deke and not s.deke_was_down and s.deke_wait == 0.0 and s.windup == 0.0:
		_start_deke(s, input)

	var was_stopping: bool = s.stopping
	Skating.step(s, input, puck, tuning, DT)
	if s.stopping and not was_stopping:
		_emit(SimEvent.HARD_STOP, _on_ice(s.pos), s.id, s.vel.length())
	var impact: float = Skating.collide(s, rink, tuning)
	for g: GoalieState in goalies:
		impact = maxf(impact, Skating.collide_goalie(s, g, tuning))
	if impact > tuning.bump_lose_speed:
		_emit(SimEvent.BUMP, _on_ice(s.pos), s.id, impact)
		if has_puck and puck.carrier == s.id:
			_lose_puck(s)


## A quick pull of the puck to the other side, with a small jump that way.
## Steering across picks the side. Otherwise it alternates.
func _start_deke(s: SkaterState, input: SkaterInput) -> void:
	var right: Vector2 = Vector2(-s.facing_dir().y, s.facing_dir().x)
	var steer: float = input.move.dot(right)
	s.deke_side = signf(steer) if absf(steer) > 0.3 else -s.deke_side
	s.deke_left = tuning.deke_time
	s.deke_wait = tuning.deke_time + tuning.deke_cooldown
	s.vel += right * s.deke_side * tuning.deke_push
	_emit(SimEvent.DEKE, puck.pos, s.id)


func _separate_skaters() -> void:
	for i: int in skaters.size():
		for j: int in range(i + 1, skaters.size()):
			Skating.collide_pair(skaters[i], skaters[j], tuning)


func _pass_coming_to(s: SkaterState) -> bool:
	return (puck.carrier == PuckState.NOBODY and puck.pass_from != PuckState.NOBODY
		and puck.pass_from != s.id and skaters[puck.pass_from].team == s.team)


func _wait_for_restart() -> void:
	if held_by >= 0:
		var g: GoalieState = goalies[held_by]
		puck.pos = g.to_world(g.hands[0].x, maxf(g.hands[0].y, tuning.puck_half_height))
		puck.vel = Vector3.ZERO
	else:
		_move_loose_puck()
	for s: SkaterState in skaters:
		s.windup = 0.0
		s.pass_charge = 0.0
	dead_timer -= DT
	if dead_timer <= 0.0:
		dead_timer = 0.0
		_reset_puck()


func _play(inputs: Array[SkaterInput]) -> void:
	for s: SkaterState in skaters:
		if inputs[s.id].call_puck:
			_give_puck(s)
		_update_pass(s, inputs[s.id])
		_update_shot(s, inputs[s.id])
	if puck.carrier == PuckState.NOBODY:
		var before: Vector2 = puck.flat_pos()
		_move_loose_puck()
		if _physics.goal_end == 0:
			_try_pickup(before, inputs)
	else:
		_move_carried_puck()
	if _physics.goal_end != 0:
		_score_goal(_physics.goal_end)
	else:
		_goalie_hold()


func _update_shot(s: SkaterState, input: SkaterInput) -> void:
	if puck.carrier != s.id:
		s.windup = 0.0
		return
	if input.shoot:
		# A press has to start with the puck, or already be winding up.
		if s.windup > 0.0 or not s.shoot_was_down:
			s.windup += DT
	elif s.windup > 0.0:
		_shoot(s, input.aim, Shooting.kind_of(s, tuning))


func _shoot(s: SkaterState, aim: Vector3, kind: String) -> void:
	_release_puck(s)
	puck.vel = Shooting.release(s, puck.pos, aim, kind, tuning, _rng)
	s.windup = 0.0
	_shot_live = true
	_emit(SimEvent.SHOT, puck.pos, s.id, puck.vel.length(), kind, s.team)


func _update_pass(s: SkaterState, input: SkaterInput) -> void:
	if puck.carrier != s.id or s.windup > 0.0:
		s.pass_charge = 0.0
		return
	if input.saucer and not s.saucer_was_down:
		_pass(s, input.aim, tuning.saucer_speed, true)
	elif input.pass_puck:
		if s.pass_charge > 0.0 or not s.pass_was_down:
			s.pass_charge += DT
	elif s.pass_charge > 0.0:
		_pass(s, input.aim, Passing.speed_for(s.pass_charge, tuning), false)


func _pass(s: SkaterState, aim: Vector3, speed: float, saucer: bool) -> void:
	var mate: SkaterState = Passing.pick_receiver(self, s, aim)
	var target := Vector2(aim.x, aim.z)
	if mate != null:
		target = Passing.lead(puck.flat_pos(), mate, speed, self)
	_release_puck(s)
	s.pass_charge = 0.0
	puck.vel = Passing.release(puck.pos, target, speed, saucer, tuning, _rng)
	puck.pass_from = s.id
	puck.pass_target = mate.id if mate != null else PuckState.NOBODY
	_emit(SimEvent.PASS, puck.pos, s.id, speed, "saucer" if saucer else "pass", s.team, puck.pass_target)


func _move_loose_puck() -> void:
	var blockers: Array[SkaterState] = []
	for s: SkaterState in skaters:
		if s.pickup_wait <= 0.0:
			blockers.append(s)
	_physics.move(puck, DT, tick_count, blockers, goalies)
	_report_hits()


func _report_hits() -> void:
	for hit: SimEvent in _physics.hits:
		if hit.type == SimEvent.SAVE:
			# One shot is at most one save, however often it bounces off him.
			if not _shot_live:
				hit.type = SimEvent.GOALIE_TOUCH
			_shot_live = false
		events.append(hit)


## The carried puck chases the blade instead of being glued to it, and still
## collides with everything, so it can be knocked or dragged off the stick.
func _move_carried_puck() -> void:
	var s: SkaterState = skaters[puck.carrier]
	var chase: Vector2 = s.vel + (Skating.blade(s, tuning) - puck.flat_pos()) * tuning.carry_tightness
	puck.vel = Vector3(chase.x, puck.vel.y, chase.y)
	_physics.move(puck, DT, tick_count, [], goalies)
	if puck.flat_pos().distance_to(Skating.blade(s, tuning)) > tuning.lose_distance:
		_lose_puck(s)


func _try_pickup(before: Vector2, inputs: Array[SkaterInput]) -> void:
	if puck.pos.y > tuning.pickup_height:
		return
	var best: SkaterState = null
	var best_gap: float = INF
	var best_spot := Vector2.ZERO
	var speed := Vector2(puck.vel.x, puck.vel.z)
	for s: SkaterState in skaters:
		if s.pickup_wait > 0.0:
			continue
		var meant: bool = puck.pass_target == s.id
		var closing: float = (speed - s.vel).length()
		if closing > (tuning.receive_max_speed if meant else tuning.pickup_max_speed):
			continue
		var reach: float = tuning.pickup_radius
		if not meant and closing > tuning.intercept_speed:
			reach = tuning.intercept_radius
		var blade: Vector2 = Skating.blade(s, tuning)
		# The whole path this tick counts, so a crisp pass never skips a stick.
		var spot: Vector2 = Geometry2D.get_closest_point_to_segment(blade, before, puck.flat_pos())
		var gap: float = spot.distance_to(blade)
		if gap < minf(best_gap, reach) and not _net_between(spot, s.pos):
			best_gap = gap
			best = s
			best_spot = spot
	if best == null:
		return
	puck.pos.x = best_spot.x
	puck.pos.z = best_spot.y
	_take_puck(best, inputs[best.id])


func _take_puck(s: SkaterState, input: SkaterInput) -> void:
	var from: int = puck.pass_from
	var completed: bool = from != PuckState.NOBODY and from != s.id and skaters[from].team == s.team
	var one_timer: bool = completed and input.shoot and s.shoot_was_down
	puck.carrier = s.id
	puck.last_touch = s.id
	puck.clear_pass()
	_shot_live = false
	_emit(SimEvent.PICKUP, puck.pos, s.id, 0.0, "", s.team)
	if completed:
		_emit(SimEvent.PASS_DONE, puck.pos, from, 0.0, "", s.team, s.id)
	if one_timer:
		_shoot(s, input.aim, "one_timer")


## Glove saves, smothered shots and covering loose pucks.
func _goalie_hold() -> void:
	for hit: SimEvent in _physics.hits:
		if puck.carrier != PuckState.NOBODY or hit.type != SimEvent.SAVE:
			continue
		var chance: float = 0.0
		if hit.detail == "glove":
			chance = tuning.glove_catch_chance
		elif hit.detail == "body":
			chance = tuning.body_hold_chance
		if _rng.randf() < chance:
			_freeze(goalies[hit.team])
			return
	for g: GoalieState in goalies:
		var reachable: bool = (puck.carrier == PuckState.NOBODY
			and puck.flat_pos().distance_to(g.pos) < tuning.cover_reach
			and puck.pos.y < tuning.pickup_height
			and absf(puck.pos.z) < rink.goal_line_z()
			and puck.vel.length() < tuning.cover_max_speed)
		g.cover_clock = g.cover_clock + DT if reachable else 0.0
		if g.cover_clock > tuning.cover_time:
			_freeze(g)
			return


func _freeze(g: GoalieState) -> void:
	held_by = g.team
	g.cover_clock = 0.0
	puck.clear_pass()
	dead_timer = tuning.freeze_pause
	_emit(SimEvent.FREEZE, puck.pos, -1, 0.0, "", g.team)


## True when a net's side or back wall separates two points on the ice.
func _net_between(a: Vector2, b: Vector2) -> bool:
	var x: float = rink.net_width * 0.5 + rink.post_radius
	for end: float in [-1.0, 1.0]:
		var front: float = rink.goal_line_z() * end
		var back: float = front + rink.net_depth * end
		var corners: Array[Vector2] = [
			Vector2(-x, front), Vector2(-x, back), Vector2(x, back), Vector2(x, front)]
		for i: int in 3:
			if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[i + 1]) != null:
				return true
	return false


func _release_puck(s: SkaterState) -> void:
	puck.carrier = PuckState.NOBODY
	puck.last_touch = s.id
	s.pickup_wait = tuning.pickup_cooldown
	s.deke_left = 0.0
	puck.clear_pass()
	_shot_live = false


func _lose_puck(s: SkaterState) -> void:
	_release_puck(s)
	s.windup = 0.0
	s.pass_charge = 0.0
	_emit(SimEvent.PUCK_LOST, puck.pos, s.id)


func _give_puck(s: SkaterState) -> void:
	var spot: Vector2 = Skating.blade(s, tuning)
	# Keep it on the ice side of the boards and in front of the skater's chest.
	if rink.boards_distance(spot) > -tuning.puck_radius or _net_between(spot, s.pos):
		spot = s.pos
	puck.pos = _on_ice(spot)
	puck.vel = Vector3.ZERO
	puck.carrier = s.id
	puck.last_touch = s.id
	s.pickup_wait = 0.0
	puck.clear_pass()
	_emit(SimEvent.PUCK_RESET, puck.pos, s.id)


func _score_goal(end: int) -> void:
	var team: int = 0 if attack_dir(0) == float(end) else 1
	score[team] += 1
	if puck.carrier != PuckState.NOBODY:
		_release_puck(skaters[puck.carrier])
	puck.clear_pass()
	_shot_live = false
	dead_timer = tuning.goal_pause
	_emit(SimEvent.GOAL, puck.pos, puck.last_touch, puck.vel.length(), "", team)


func _reset_puck() -> void:
	puck.pos = _on_ice(Vector2.ZERO)
	puck.vel = Vector3.ZERO
	puck.carrier = PuckState.NOBODY
	puck.last_touch = PuckState.NOBODY
	puck.clear_pass()
	held_by = -1
	_shot_live = false
	for g: GoalieState in goalies:
		g.forget(puck)
	_emit(SimEvent.PUCK_RESET, puck.pos)


func _add_team(team: int, count: int, config: MatchConfig) -> void:
	for i: int in count:
		var s := SkaterState.new()
		s.id = skaters.size()
		s.team = team
		var across: float = (float(i) - float(count - 1) * 0.5) * config.line_spacing
		s.pos = Vector2(across, -attack_dir(team) * config.start_back)
		s.facing = Vector2(0.0, attack_dir(team)).angle()
		skaters.append(s)
		_brains.append(SkaterBrain.new())


func _on_ice(p: Vector2) -> Vector3:
	return Vector3(p.x, tuning.puck_half_height, p.y)


func _emit(type: StringName, pos: Vector3, skater: int = -1, power: float = 0.0, detail: String = "",
		team: int = -1, other: int = -1) -> void:
	events.append(SimEvent.new(type, tick_count, pos, skater, power, detail, team, other))
