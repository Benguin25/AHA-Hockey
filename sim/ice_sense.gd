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


static func nearest_opponent(sim: MatchSim, at: Vector2, team: int) -> SkaterState:
	var best: SkaterState = null
	var best_gap: float = INF
	for s: SkaterState in sim.skaters:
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
	for s: SkaterState in sim.skaters:
		if s.team == team:
			continue
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(s.pos, from, to)
		var time: float = near.distance_to(from) / speed
		if near.distance_to(from) < 0.02 * length:
			continue
		room = minf(room, near.distance_to(s.pos + s.vel * time * 0.5) - time * sim.ai.lane_reach)
	return room


## Where a skater should head to meet a loose puck, and when he gets there.
static func meet_puck(sim: MatchSim, s: SkaterState) -> Vector3:
	var p: Vector2 = sim.puck.flat_pos()
	var v := Vector2(sim.puck.vel.x, sim.puck.vel.z)
	var time: float = 0.0
	var at: Vector2 = p
	var pace: float = sim.tuning.cruise_speed
	while time < 2.5:
		at = p + v * time * (1.0 - 0.06 * time)
		var over: float = sim.rink.boards_distance(at) + sim.tuning.puck_radius
		if over > 0.0:
			at -= sim.rink.boards_normal(at) * over
		if (s.pos + s.vel * 0.25).distance_to(at) - sim.tuning.stick_reach <= pace * time:
			break
		time += 0.1
	return Vector3(at.x, time, at.y)
