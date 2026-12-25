class_name MatchSim
extends RefCounted
## The whole game state and the rules that move it forward one tick at a time.
## No nodes, cameras, sound or devices in here. Same seed + same inputs = same game.

const TICKS_PER_SECOND: int = 60
const DT: float = 1.0 / TICKS_PER_SECOND

var rink: RinkSpec
var tuning: SimTuning
var tick_count: int = 0
var skaters: Array[SkaterState] = []
var puck := PuckState.new()
## Goals for team 0 and team 1.
var score: Array[int] = [0, 0]
## Seconds until play restarts after a goal. 0 during play.
var goal_timer: float = 0.0
## Everything that happened during the last tick.
var events: Array[SimEvent] = []

var _rng := RandomNumberGenerator.new()
var _physics: PuckPhysics


func _init(p_rink: RinkSpec, p_tuning: SimTuning, config: MatchConfig, seed_value: int) -> void:
	rink = p_rink
	tuning = p_tuning
	_rng.seed = seed_value
	_physics = PuckPhysics.new(rink, tuning)
	_add_team(0, config.skaters_team_0, config)
	_add_team(1, config.skaters_team_1, config)
	_reset_puck()


## Which way a team shoots: -1 is up the screen.
static func attack_dir(team: int) -> float:
	return -1.0 if team == 0 else 1.0


func tick(inputs: Array[SkaterInput]) -> void:
	assert(inputs.size() == skaters.size())
	events.clear()
	tick_count += 1

	for s: SkaterState in skaters:
		var input: SkaterInput = inputs[s.id]
		var has_puck: bool = puck.carrier == s.id
		s.pickup_wait = maxf(s.pickup_wait - DT, 0.0)
		var was_stopping: bool = s.stopping
		Skating.step(s, input, puck, tuning, DT)
		if s.stopping and not was_stopping:
			_emit(SimEvent.HARD_STOP, _on_ice(s.pos), s.id, s.vel.length())
		var impact: float = Skating.collide(s, rink, tuning)
		if impact > tuning.bump_lose_speed:
			_emit(SimEvent.BUMP, _on_ice(s.pos), s.id, impact)
			if has_puck:
				_lose_puck(s)

	if goal_timer > 0.0:
		_move_loose_puck()
		for s: SkaterState in skaters:
			s.windup = 0.0
		goal_timer -= DT
		if goal_timer <= 0.0:
			goal_timer = 0.0
			_reset_puck()
	else:
		_play(inputs)

	for s: SkaterState in skaters:
		s.shoot_was_down = inputs[s.id].shoot


func _play(inputs: Array[SkaterInput]) -> void:
	for s: SkaterState in skaters:
		if inputs[s.id].call_puck:
			_give_puck(s)
		_update_shot(s, inputs[s.id])
	if puck.carrier == PuckState.NOBODY:
		_move_loose_puck()
		if _physics.goal_end == 0:
			_try_pickup()
	else:
		_move_carried_puck()
	if _physics.goal_end != 0:
		_score_goal(_physics.goal_end)


func _update_shot(s: SkaterState, input: SkaterInput) -> void:
	if puck.carrier != s.id:
		s.windup = 0.0
		return
	if input.shoot:
		# A press has to start with the puck, or already be winding up.
		if s.windup > 0.0 or not s.shoot_was_down:
			s.windup += DT
	elif s.windup > 0.0:
		var kind: String = "slap" if Shooting.is_slap(s, tuning) else "wrist"
		_release_puck(s)
		puck.vel = Shooting.release(s, puck.pos, input.aim, tuning, _rng)
		s.windup = 0.0
		_emit(SimEvent.SHOT, puck.pos, s.id, puck.vel.length(), kind)


func _move_loose_puck() -> void:
	var blockers: Array[SkaterState] = []
	for s: SkaterState in skaters:
		if s.pickup_wait <= 0.0:
			blockers.append(s)
	_physics.move(puck, DT, tick_count, blockers)
	events.append_array(_physics.hits)


## The carried puck chases the blade instead of being glued to it, and still
## collides with everything, so it can be knocked or dragged off the stick.
func _move_carried_puck() -> void:
	var s: SkaterState = skaters[puck.carrier]
	var chase: Vector2 = s.vel + (Skating.blade(s, tuning) - puck.flat_pos()) * tuning.carry_tightness
	puck.vel = Vector3(chase.x, puck.vel.y, chase.y)
	_physics.move(puck, DT, tick_count)
	if puck.flat_pos().distance_to(Skating.blade(s, tuning)) > tuning.lose_distance:
		_lose_puck(s)


func _try_pickup() -> void:
	var best: SkaterState = null
	var best_gap: float = tuning.pickup_radius
	for s: SkaterState in skaters:
		if s.pickup_wait > 0.0 or puck.pos.y > tuning.pickup_height:
			continue
		if (Vector2(puck.vel.x, puck.vel.z) - s.vel).length() > tuning.pickup_max_speed:
			continue
		var gap: float = puck.flat_pos().distance_to(Skating.blade(s, tuning))
		if gap < best_gap and not _net_between(puck.flat_pos(), s.pos):
			best_gap = gap
			best = s
	if best == null:
		return
	puck.carrier = best.id
	puck.last_touch = best.id
	_emit(SimEvent.PICKUP, puck.pos, best.id)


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


func _lose_puck(s: SkaterState) -> void:
	_release_puck(s)
	s.windup = 0.0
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
	_emit(SimEvent.PUCK_RESET, puck.pos, s.id)


func _score_goal(end: int) -> void:
	var team: int = 0 if attack_dir(0) == float(end) else 1
	score[team] += 1
	if puck.carrier != PuckState.NOBODY:
		_release_puck(skaters[puck.carrier])
	goal_timer = tuning.goal_pause
	_emit(SimEvent.GOAL, puck.pos, puck.last_touch, puck.vel.length(), str(team))


func _reset_puck() -> void:
	puck.pos = _on_ice(Vector2.ZERO)
	puck.vel = Vector3.ZERO
	puck.carrier = PuckState.NOBODY
	puck.last_touch = PuckState.NOBODY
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


func _on_ice(p: Vector2) -> Vector3:
	return Vector3(p.x, tuning.puck_half_height, p.y)


func _emit(type: StringName, pos: Vector3, skater: int = -1, power: float = 0.0, detail: String = "") -> void:
	events.append(SimEvent.new(type, tick_count, pos, skater, power, detail))
