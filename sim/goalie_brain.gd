class_name GoalieBrain
extends RefCounted
## Goalies are always AI. He sees the puck a moment late, stays on the line from
## the puck to the middle of the net, and reaches for where a shot will pass him.
## Nothing here rolls dice for "save or goal": the puck has to get past him.

const SCREEN_WIDTH: float = 0.45
## How firmly he steers to his spot.
const STEER: float = 9.0
## He judges the puck's direction over this many ticks.
const READ_TICKS: int = 4


static func step(g: GoalieState, sim: MatchSim, level: AiLevel, rng: RandomNumberGenerator) -> void:
	var t: SimTuning = sim.tuning
	var dt: float = MatchSim.DT
	g.watch(sim.tick_count, sim.puck)
	if g.knocked_left > 0.0:
		Smash.slide_goalie(sim, g)
		return
	if sim.held_by == g.team and sim.phase != MatchSim.Phase.FACEOFF:
		_hold_it(g, t, dt, sim.phase != MatchSim.Phase.PLAY)
		return
	if g.out != GoalieState.Out.IN:
		_skate(g, sim, dt)
		return
	var late: float = level.goalie_reaction + (level.goalie_screen_delay if g.screened else 0.0)
	var delay: int = roundi(late / dt)
	var seen: Vector3 = g.seen_pos(sim.tick_count, delay)
	var seen_vel: Vector3 = g.seen_vel(sim.tick_count, delay)

	var shot: bool = _is_shot(g, seen, seen_vel, sim)
	if shot and not g.reading:
		g.read_error = Vector2(rng.randfn(0.0, level.goalie_read_error), rng.randfn(0.0, level.goalie_read_error))
	g.reading = shot
	_check_screen(g, sim)

	var flat := Vector2(seen.x, seen.z)
	var close: bool = flat.distance_to(g.pos) < t.goalie_block_distance and flat.y * g.end < sim.rink.goal_line_z() and sim.team_in_control() != g.team
	g.drift_wait -= dt
	if g.drift_wait <= 0.0:
		g.drift_wait = t.goalie_settle_time
		g.drift = rng.randfn(0.0, level.goalie_position_error)
	# Play where the puck is going, not where he last saw it.
	var before: Vector3 = g.seen_pos(sim.tick_count, delay + READ_TICKS)
	var drift: Vector2 = (flat - Vector2(before.x, before.z)) / (READ_TICKS * dt)
	var guess: Vector2 = flat + drift.limit_length(t.pass_speed_max) * late * level.goalie_anticipation
	var want: Vector2 = _spot(g, guess, sim.rink, t) + g.right() * g.drift
	var hand_goal: Array[Vector2] = _rest_hands(g, t)
	var go_down: bool = close
	if shot:
		var at: Vector2 = _pass_point(g, seen, seen_vel, t) + g.read_error
		want = g.pos + g.right() * at.x
		go_down = close or at.y < t.goalie_hand_height
		var hand: int = 0 if at.x < 0.0 else 1
		hand_goal[hand] = Vector2(clampf(at.x, -t.goalie_reach, t.goalie_reach),
			clampf(at.y, t.goalie_pad_radius, t.goalie_body_height))

	elif _can_fetch(g, sim, flat):
		want = flat
	var top: float = level.goalie_speed * lerpf(1.0, t.goalie_down_speed_factor, g.drop)
	g.vel = g.vel.move_toward(((want - g.pos) * STEER).limit_length(top), t.goalie_acceleration * dt)
	g.pos += g.vel * dt
	_turn(g, guess, t, dt)
	g.drop = move_toward(g.drop, 1.0 if go_down else 0.0,
		dt / (t.goalie_drop_time if go_down else t.goalie_recover_time))
	for i: int in 2:
		g.hands[i] = g.hands[i].move_toward(hand_goal[i], level.goalie_hand_speed * dt)
	place_parts(g, t)


## To the bench or back, as fast as the pads let him.
static func _skate(g: GoalieState, sim: MatchSim, dt: float) -> void:
	var t: SimTuning = sim.tuning
	if g.out == GoalieState.Out.OUT:
		return
	var home := Vector2(0.0, (sim.rink.goal_line_z() - t.goalie_out_near) * g.end)
	var to: Vector2 = home if g.out == GoalieState.Out.COMING else GoaliePull.gate(sim, g.team)
	g.vel = g.vel.move_toward(((to - g.pos) * STEER).limit_length(t.pull_speed), t.goalie_acceleration * dt)
	g.pos += g.vel * dt
	g.reading = false
	g.drop = move_toward(g.drop, 0.0, dt / t.goalie_recover_time)
	if g.vel.length() > 0.5:
		g.facing = rotate_toward(g.facing, g.vel.angle(), deg_to_rad(t.goalie_turn_rate) * dt)
	var rest: Array[Vector2] = _rest_hands(g, t)
	for i: int in 2:
		g.hands[i] = g.hands[i].move_toward(rest[i], t.goalie_reach * dt / t.goalie_recover_time)
	place_parts(g, t)
	if g.out == GoalieState.Out.COMING and g.pos.distance_to(home) < t.pull_reach:
		g.out = GoalieState.Out.IN


## Up on his feet with the puck in his glove, looking for somebody. Down on top
## of it once he has covered it.
static func _hold_it(g: GoalieState, t: SimTuning, dt: float, covered: bool) -> void:
	g.vel = g.vel.move_toward(Vector2.ZERO, t.goalie_acceleration * dt)
	g.pos += g.vel * dt
	g.reading = false
	g.drop = move_toward(g.drop, 1.0 if covered else 0.0, dt / (t.goalie_drop_time if covered else t.goalie_recover_time))
	_turn(g, g.pass_aim if g.pass_charge > 0.0 else Vector2.ZERO, t, dt)
	var rest: Array[Vector2] = _rest_hands(g, t)
	for i: int in 2:
		g.hands[i] = g.hands[i].move_toward(rest[i], t.goalie_reach * dt / t.goalie_recover_time)
	place_parts(g, t)


## Puts him in his stance in the middle of the net.
static func reset(g: GoalieState, sim: MatchSim) -> void:
	var t: SimTuning = sim.tuning
	if g.out == GoalieState.Out.OUT:
		GoaliePull.park(sim, g)
		return
	g.out = GoalieState.Out.IN
	g.pos = Vector2(0.0, (sim.rink.goal_line_z() - t.goalie_out_near) * g.end)
	g.vel = Vector2.ZERO
	g.facing = Vector2(0.0, -g.end).angle()
	g.drop = 0.0
	g.knocked_left = 0.0
	g.reading = false
	g.cover_clock = 0.0
	g.hold_clock = 0.0
	g.pass_charge = 0.0
	g.hands = _rest_hands(g, t)
	g.forget(sim.puck)
	place_parts(g, t)


static func place_parts(g: GoalieState, t: SimTuning) -> void:
	var height: float = lerpf(t.goalie_body_height, t.goalie_body_height * 0.85, g.drop)
	var width: float = lerpf(t.goalie_stand_width, t.goalie_drop_width, g.drop)
	var size: float = Powers.goalie_size(g, t)
	_set_part(g.parts[0], g.to_world(0.0, t.goalie_body_radius * size), g.to_world(0.0, (height - t.goalie_body_radius) * size),
		t.goalie_body_radius * size)
	_set_part(g.parts[1], g.to_world(-width * size, t.goalie_pad_radius * size), g.to_world(width * size, t.goalie_pad_radius * size),
		t.goalie_pad_radius * size)
	for i: int in 2:
		var shoulder: float = t.goalie_body_radius * 0.7 * (-1.0 if i == 0 else 1.0)
		_set_part(g.parts[2 + i], g.to_world(shoulder * size, height * 0.75 * size), g.to_world(g.hands[i].x * size, g.hands[i].y * size),
			t.goalie_hand_radius * size)


static func _rest_hands(g: GoalieState, t: SimTuning) -> Array[Vector2]:
	var height: float = lerpf(t.goalie_hand_height, t.goalie_hand_height_down, g.drop)
	return [Vector2(-t.goalie_hand_out, height), Vector2(t.goalie_hand_out, height)]


static func _set_part(part: GoalieState.Part, a: Vector3, b: Vector3, radius: float) -> void:
	part.a = a
	part.b = b
	part.radius = radius


## Where to stand: on the line that splits the net in half as the puck sees it, further
## out the further away the puck is. Hugs the post when it is behind the net.
static func _spot(g: GoalieState, puck: Vector2, rink: RinkSpec, t: SimTuning) -> Vector2:
	var line: float = rink.goal_line_z()
	var half: float = rink.net_width * 0.5
	var inside: float = t.goalie_body_radius + rink.post_radius
	var depth: float = line - puck.y * g.end
	if depth < 0.0:
		return Vector2(signf(puck.x) * minf(absf(puck.x), half - inside * 0.5), (line - inside) * g.end)
	# Where the line halfway between the two posts, seen from the puck, crosses the
	# goal line. The middle of the net from afar, nearer the close post up close.
	var to_left: float = puck.distance_to(Vector2(-half, line * g.end))
	var to_right: float = puck.distance_to(Vector2(half, line * g.end))
	var middle := Vector2(lerpf(-half, half, to_left / (to_left + to_right)), line * g.end)
	var away: Vector2 = puck - middle
	var out: float = lerpf(t.goalie_out_near, t.goalie_out_far, clampf(away.length() / t.goalie_far_distance, 0.0, 1.0))
	var spot: Vector2 = middle + away.normalized() * minf(out, away.length() * t.goalie_out_share)
	spot.x = clampf(spot.x, -half, half)
	spot.y = minf(spot.y * g.end, line - inside) * g.end
	return spot


## A puck lying just out of reach with nobody near it: he comes out and gets it.
static func _can_fetch(g: GoalieState, sim: MatchSim, puck: Vector2) -> bool:
	var t: SimTuning = sim.tuning
	return (sim.puck.carrier == PuckState.NOBODY and sim.phase == MatchSim.Phase.PLAY and sim.solo == null
		and sim.puck.vel.length() < t.cover_max_speed and puck.y * g.end < sim.rink.goal_line_z()
		and puck.distance_to(g.pos) < t.goalie_fetch_reach
		and IceSense.opponent_gap(sim, puck, g.team) > t.goalie_fetch_gap)


static func _is_shot(g: GoalieState, from: Vector3, vel: Vector3, sim: MatchSim) -> bool:
	if vel.length() < sim.tuning.goalie_threat_speed:
		return false
	var at: Vector3 = sim.rink.crossing(from, vel, g.end, sim.tuning.gravity)
	return at.is_finite() and absf(at.x) < sim.rink.net_width and at.y < sim.rink.net_height * 1.5


## Where the shot's path comes closest to him: sideways offset and height.
static func _pass_point(g: GoalieState, from: Vector3, vel: Vector3, t: SimTuning) -> Vector2:
	var flat := Vector2(from.x, from.z)
	var speed := Vector2(vel.x, vel.z)
	var time: float = maxf((g.pos - flat).dot(speed) / speed.length_squared(), 0.0)
	var height: float = maxf(from.y + vel.y * time - 0.5 * t.gravity * time * time, 0.0)
	return Vector2((flat + speed * time - g.pos).dot(g.right()), height)


static func _turn(g: GoalieState, puck: Vector2, t: SimTuning, dt: float) -> void:
	var out: float = Vector2(0.0, -g.end).angle()
	var look: float = clampf(angle_difference(out, (puck - g.pos).angle()), -PI * 0.42, PI * 0.42)
	g.facing = rotate_toward(g.facing, out + look, deg_to_rad(t.goalie_turn_rate) * dt)


static func _check_screen(g: GoalieState, sim: MatchSim) -> void:
	g.screened = false
	var puck: Vector2 = sim.puck.flat_pos()
	for s: SkaterState in sim.active:
		if s.id == sim.puck.carrier or s.id == sim.puck.last_touch:
			continue
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(s.pos, puck, g.pos)
		if near.distance_to(s.pos) < SCREEN_WIDTH:
			g.screened = true
			return
