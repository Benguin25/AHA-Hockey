class_name IceSense
extends RefCounted
## Questions the AI asks about the ice: how good is this shot, is this lane
## open, who gets to the puck first. Reads the sim and never changes it.


## 0 to about 1: how much net is showing from a spot, ignoring the goalie.
static func shot_view(sim: MatchSim, from: Vector2, team: int) -> float:
	var dir: float = MatchSim.attack_dir(team)
	var line: float = sim.rink.goal_line_z() * dir
	if (line - from.y) * dir < 0.5:
		return 0.0
	var half: float = sim.rink.net_width * 0.5
	var left := Vector2(-half, line) - from
	var right := Vector2(half, line) - from
	return clampf(absf(left.angle_to(right)), 0.0, 1.0)


## How good a chance is from here, 0 to 1: net showing, bodies in the way, and
## how far the goalie is from where he should be.
static func chance(sim: MatchSim, from: Vector2, team: int) -> float:
	var view: float = shot_view(sim, from, team)
	if view <= 0.0:
		return 0.0
	var net := Vector2(0.0, sim.rink.goal_line_z() * MatchSim.attack_dir(team))
	var worth: float = pow(view, 1.5) * 1.6
	if not sim.goalies.is_empty():
		var g: GoalieState = sim.goalies[1 - team]
		var off_line: float = Geometry2D.get_closest_point_to_segment(g.pos, from, net).distance_to(g.pos) if g.in_net() else INF
		worth += sim.ai.open_net_value * clampf(off_line - 0.2, 0.0, 1.0) * minf(view * 4.0, 1.0)
	var room: float = lane_room(sim, from, net, sim.tuning.wrist_speed_max, team)
	if room < sim.tuning.skater_radius:
		worth *= sim.ai.blocked_worth
	return worth


static func nearest_opponent(sim: MatchSim, at: Vector2, team: int) -> SkaterState:
	var best: SkaterState = null
	var best_gap: float = INF
	for s: SkaterState in sim.active:
		if s.team != team and s.pos.distance_squared_to(at) < best_gap:
			best_gap = s.pos.distance_squared_to(at)
			best = s
	return best


static func opponent_gap(sim: MatchSim, at: Vector2, team: int) -> float:
	var s: SkaterState = nearest_opponent(sim, at, team)
	return s.pos.distance_to(at) if s != null else INF


## Metres of room around a pass, counting how far defenders can move while it
## travels. Below 0 it will probably be picked off.
static func lane_room(sim: MatchSim, from: Vector2, to: Vector2, speed: float, team: int) -> float:
	var room: float = INF
	var length: float = maxf(from.distance_to(to), 0.1)
	for s: SkaterState in sim.active:
		if s.team == team:
			continue
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(s.pos, from, to)
		var time: float = near.distance_to(from) / speed
		if near.distance_to(from) < 0.02 * length:
			continue
		room = minf(room, near.distance_to(s.pos + s.vel * time * 0.5) - time * sim.ai.lane_reach)
	return room


## How far the nearest body, of either team, is from the line of a shot.
static func body_room(sim: MatchSim, from: Vector2, to: Vector2, but: int) -> float:
	var room: float = INF
	for s: SkaterState in sim.active:
		if s.id != but:
			room = minf(room, Geometry2D.get_closest_point_to_segment(s.pos, from, to).distance_to(s.pos))
	return room


## Where a skater should head to meet a loose puck, and when he gets there.
## Worked out once per skater per tick, because everyone asks.
static func meet_puck(sim: MatchSim, s: SkaterState) -> Vector3:
	if sim.meet_tick[s.id] != sim.tick_count:
		sim.meet_tick[s.id] = sim.tick_count
		sim.meet_spot[s.id] = _find_meeting(sim, s)
	return sim.meet_spot[s.id]


static func _find_meeting(sim: MatchSim, s: SkaterState) -> Vector3:
	var p: Vector2 = sim.puck.flat_pos()
	var v := Vector2(sim.puck.vel.x, sim.puck.vel.z)
	var speed: float = v.length()
	var way: Vector2 = v.normalized()
	var at: Vector2 = p
	var pace: float = sim.tuning.cruise_speed * Skating.quickness(s, sim.tuning)
	# No point checking times too short for the two to have met.
	var time: float = clampf((s.pos.distance_to(p) - sim.tuning.stick_reach) / (pace * 1.5 + speed), 0.0, 2.4)
	while time < 2.5:
		at = p + way * PuckPhysics.slide_distance(speed, time, sim.tuning)
		var over: float = sim.rink.boards_distance(at) + sim.tuning.puck_radius
		if over > 0.0:
			at -= sim.rink.boards_normal(at) * over
		if (s.pos + s.vel * 0.25).distance_to(at) - sim.tuning.stick_reach <= pace * time:
			break
		time += 0.1
	return Vector3(at.x, time, at.y)


## The next point to skate to on the way to a spot, going round a net if one is
## in the way.
static func route(sim: MatchSim, from: Vector2, to: Vector2) -> Vector2:
	var line: float = sim.rink.goal_line_z()
	if maxf(absf(from.y), absf(to.y)) < line - 1.0:
		return to
	var end: float = signf(to.y) if absf(to.y) > absf(from.y) else signf(from.y)
	var body: float = sim.tuning.skater_radius
	var half: float = sim.rink.net_width * 0.5 + sim.rink.post_radius * 2.0 + body
	var a := Vector2(from.x, from.y * end - line)
	var b := Vector2(to.x, to.y * end - line)
	var depth: float = sim.rink.net_depth
	var blocked: bool = false
	var corners: Array[Vector2] = [Vector2(-half, -body), Vector2(half, -body),
		Vector2(half, depth + body), Vector2(-half, depth + body)]
	for i: int in 4:
		if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[(i + 1) % 4]) != null:
			blocked = true
	if not blocked:
		return to
	# Go round the side that is shorter, by the front or back corner.
	var side: float = 1.0 if a.x + b.x > 0.0 else -1.0
	var wide: float = half + 0.2
	var front := Vector2(wide * side, -body - 0.2)
	var back := Vector2(wide * side, depth + body + 0.2)
	var first: Vector2 = front if a.y < depth * 0.5 else back
	var second: Vector2 = back if a.y < depth * 0.5 else front
	if b.y > depth and absf(b.x) < half:
		# It lies against the back of the net: along behind it, or round the back corner first.
		if a.y > depth:
			return Vector2(to.x, (line + depth + body) * end)
		if absf(a.x) > half - 0.1:
			return Vector2(back.x, (back.y + line) * end)
	# Beside the net already: carry on to the far corner.
	var next: Vector2 = second if absf(a.x) > half - 0.1 and a.x * side > 0.0 else first
	return Vector2(next.x, (next.y + line) * end)
