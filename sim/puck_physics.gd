class_name PuckPhysics
extends RefCounted
## Moves the puck along its whole path each tick in steps smaller than the puck
## itself, so a fast shot can never skip through a post, net or board.

const STEPS_PER_RADIUS: float = 2.0
## Below this, a bounce off the ice just settles.
const SETTLE_SPEED: float = 0.6
## Positions are stored in 32 bits, so "on the ice" needs a little slack.
const ICE_SLACK: float = 0.0001
## Safety margin when deciding what is too far away to touch.
const SLACK: float = 0.5

var hits: Array[SimEvent] = []
## Set when the puck fully crosses a goal line: -1 or +1 for which end.
var goal_end: int = 0
## The puck went over the glass, or over the boards into a bench.
var went_out: bool = false

var _rink: RinkSpec
var _t: SimTuning


func _init(rink: RinkSpec, tuning: SimTuning) -> void:
	_rink = rink
	_t = tuning


func move(p: PuckState, dt: float, tick: int, blockers: Array[SkaterState] = [],
		goalies: Array[GoalieState] = []) -> void:
	hits.clear()
	goal_end = 0
	went_out = false
	var distance: float = p.vel.length() * dt
	var steps: int = maxi(1, ceili(distance * STEPS_PER_RADIUS / _t.puck_radius))
	var h: float = dt / float(steps)
	var in_net: bool = _inside_net(p.pos) != 0
	# Only test what the puck could possibly touch this tick.
	var reach: float = distance + _t.puck_radius
	var near_boards: bool = _rink.boards_distance(p.flat_pos()) + reach > -SLACK
	var near_net: bool = absf(p.pos.z) + reach > _rink.goal_line_z() - SLACK
	var bodies: Array[SkaterState] = []
	for s: SkaterState in blockers:
		if s.pos.distance_to(p.flat_pos()) < reach + _t.skater_radius * Powers.size_of(s, _t) + SLACK:
			bodies.append(s)
	var close_goalies: Array[GoalieState] = []
	for g: GoalieState in goalies:
		if g.in_net() and g.pos.distance_squared_to(p.flat_pos()) < pow(reach + sqrt(GoalieState.MAX_SPAN) + SLACK, 2.0):
			close_goalies.append(g)
	for i: int in steps:
		var before: Vector3 = p.pos
		_fly(p, h)
		if not bodies.is_empty():
			_hit_bodies(p, bodies, tick)
		for g: GoalieState in close_goalies:
			_hit_goalie(p, g, tick)
		if near_net:
			_hit_nets(p, before, tick)
			_stop_squeeze(p, before)
		if near_boards:
			_hit_boards(p, tick)
			if went_out:
				return
		if not near_net:
			continue
		var end: int = _inside_net(p.pos)
		if end != 0 and not in_net and goal_end == 0:
			goal_end = end
		in_net = end != 0


## How far a puck slides along the ice in a time, with nothing in its way.
static func slide_distance(speed: float, time: float, t: SimTuning) -> float:
	if t.ice_drag < 0.001:
		var going: float = minf(time, speed / maxf(t.ice_friction, 0.001))
		return speed * going - 0.5 * t.ice_friction * going * going
	var pull: float = t.ice_friction / t.ice_drag
	if pull > 0.0:
		time = minf(time, log(1.0 + speed / pull) / t.ice_drag)
	return (speed + pull) * (1.0 - exp(-t.ice_drag * time)) / t.ice_drag - pull * time


## -1 or +1 when the whole puck is over that goal line and in the net, else 0.
func _inside_net(pos: Vector3) -> int:
	var past: float = absf(pos.z) - _rink.goal_line_z()
	if past < _t.puck_radius or past > _rink.net_depth:
		return 0
	if absf(pos.x) > _rink.net_width * 0.5 or pos.y > _rink.net_height:
		return 0
	return -1 if pos.z < 0.0 else 1


func _fly(p: PuckState, h: float) -> void:
	var rest: float = _t.puck_half_height
	if p.pos.y <= rest + ICE_SLACK and p.vel.y <= 0.0:
		p.pos.y = rest
		p.vel.y = 0.0
		var flat := Vector2(p.vel.x, p.vel.z)
		flat = flat.move_toward(Vector2.ZERO, (_t.ice_friction + _t.ice_drag * flat.length()) * h)
		p.vel.x = flat.x
		p.vel.z = flat.y
		p.pos += p.vel * h
		return
	p.pos += p.vel * h
	p.pos.y -= 0.5 * _t.gravity * h * h
	p.vel.y -= _t.gravity * h
	if p.pos.y < rest:
		p.pos.y = rest
		p.vel.y = -p.vel.y * _t.ice_bounce
		if p.vel.y < SETTLE_SPEED:
			p.vel.y = 0.0


func _hit_boards(p: PuckState, tick: int) -> void:
	var flat: Vector2 = p.flat_pos()
	var gap: float = _rink.boards_distance(flat) + _t.puck_radius
	if gap <= 0.0:
		return
	var out: Vector2 = _rink.boards_normal(flat)
	if p.carrier == PuckState.NOBODY and p.pos.y > _rink.top_at(flat):
		went_out = true
		p.pos += Vector3(out.x, 0.0, out.y) * _t.puck_radius * 2.0
		return
	p.pos.x -= out.x * gap
	p.pos.z -= out.y * gap
	var type: StringName = SimEvent.BOARDS if p.pos.y < _rink.board_height else SimEvent.GLASS
	var slide: float = _t.board_slide
	if p.carrier == PuckState.NOBODY:
		# The harder it hits, the more the boards grab it. One that only brushes
		# them keeps going, so it can still be sent round the corner.
		var flat_vel := Vector2(p.vel.x, p.vel.z)
		var into: float = maxf(flat_vel.dot(out), 0.0)
		var along: float = (flat_vel - out * into).length()
		slide = maxf(1.0 - _t.board_grip * into / along, 0.0) if along > 0.001 else 0.0
	_bounce(p, Vector3(-out.x, 0.0, -out.y), _t.board_bounce, slide, type, tick)


func _hit_bodies(p: PuckState, blockers: Array[SkaterState], tick: int) -> void:
	if p.pos.y > (_t.saucer_clear if p.lobbed else _t.skater_height):
		return
	for s: SkaterState in blockers:
		var away: Vector2 = p.flat_pos() - s.pos
		var reach: float = _t.skater_radius * Powers.size_of(s, _t) + _t.puck_radius
		var gap: float = away.length()
		if gap >= reach or gap < 0.0001:
			continue
		var n: Vector2 = away / gap
		p.pos.x = s.pos.x + n.x * reach
		p.pos.z = s.pos.y + n.y * reach
		var relative: Vector2 = Vector2(p.vel.x, p.vel.z) - s.vel
		var into: float = relative.dot(n)
		if into < 0.0:
			# Pads and skates soak it up, so it drops near him instead of skidding on.
			relative = (relative - n * into) * _t.body_slide - n * into * _t.body_bounce
			p.vel.x = relative.x + s.vel.x
			p.vel.z = relative.y + s.vel.y
			if -into > _t.body_drop_speed:
				p.vel.y = minf(p.vel.y, 0.0)
				hits.append(SimEvent.new(SimEvent.BODY, tick, p.pos, s.id, -into, "", s.team))


## The goalie is a handful of capsules: body, pads and two arms.
func _hit_goalie(p: PuckState, g: GoalieState, tick: int) -> void:
	if p.flat_pos().distance_squared_to(g.pos) > GoalieState.MAX_SPAN:
		return
	for part: GoalieState.Part in g.parts:
		var axis: Vector3 = Geometry3D.get_closest_point_to_segment(p.pos, part.a, part.b)
		var away: Vector3 = p.pos - axis
		var reach: float = part.radius + _t.puck_radius
		if away.length_squared() >= reach * reach or away.length_squared() < 0.000001:
			continue
		var n: Vector3 = away.normalized()
		var going_in: bool = _rink.in_net_mouth(_rink.crossing(p.pos, p.vel, g.end, _t.gravity))
		p.pos = axis + n * reach
		p.pos.y = maxf(p.pos.y, _t.puck_half_height)
		var into: float = p.vel.dot(n)
		if into >= 0.0:
			continue
		p.vel = (p.vel - n * into) * _t.goalie_slide - n * into * _t.goalie_bounce
		p.vel.y = minf(p.vel.y, _t.rebound_rise)
		hits.append(SimEvent.new(SimEvent.SAVE if going_in else SimEvent.GOALIE_TOUCH,
			tick, p.pos, p.carrier, -into, part.name, g.team))


func _hit_nets(p: PuckState, before: Vector3, tick: int) -> void:
	var line: float = _rink.goal_line_z()
	var r: float = _t.puck_radius
	if absf(p.pos.z) < line - r * 2.0 - _rink.post_radius:
		return
	var end: float = -1.0 if p.pos.z < 0.0 else 1.0
	var half: float = _rink.net_width * 0.5
	var post_x: float = half + _rink.post_radius
	var bar_y: float = _rink.net_height + _rink.post_radius
	var reach: float = _rink.post_radius + r

	# Posts: upright cylinders at the front corners.
	if p.pos.y < bar_y + _rink.post_radius:
		for side: float in [-1.0, 1.0]:
			var away := Vector2(p.pos.x - post_x * side, p.pos.z - line * end)
			if away.length() < reach and away.length() > 0.0001:
				var n: Vector2 = away.normalized()
				p.pos.x = post_x * side + n.x * reach
				p.pos.z = line * end + n.y * reach
				_bounce(p, Vector3(n.x, 0.0, n.y), _t.post_bounce, 1.0, SimEvent.POST, tick)
	# Crossbar: a cylinder lying across the top.
	if absf(p.pos.x) < post_x:
		var away := Vector2(p.pos.y - bar_y, p.pos.z - line * end)
		if away.length() < reach and away.length() > 0.0001:
			var n: Vector2 = away.normalized()
			p.pos.y = bar_y + n.x * reach
			p.pos.z = line * end + n.y * reach
			_bounce(p, Vector3(0.0, n.x, n.y), _t.post_bounce, 1.0, SimEvent.POST, tick)

	# Netting: thin walls at the sides, back and top. The puck stays on
	# whichever side it came from.
	var depth: float = (p.pos.z - line * end) * end
	var depth_before: float = (before.z - line * end) * end
	var top: float = bar_y
	# The mesh swallows a loose puck. One on a stick is dragged along it.
	var slide: float = _t.net_bounce if p.carrier == PuckState.NOBODY else _t.board_slide
	if depth > 0.0 and depth < _rink.net_depth + r and p.pos.y < top:
		for side: float in [-1.0, 1.0]:
			var wall: float = post_x * side
			if absf(p.pos.x - wall) < r and depth < _rink.net_depth:
				var s: float = -1.0 if before.x < wall else 1.0
				p.pos.x = wall + s * r
				_bounce(p, Vector3(s, 0.0, 0.0), _t.net_bounce, slide, SimEvent.NET, tick)
		if absf(p.pos.x) < post_x and absf(depth - _rink.net_depth) < r:
			var s: float = -1.0 if depth_before < _rink.net_depth else 1.0
			p.pos.z = (line + _rink.net_depth + s * r) * end
			_bounce(p, Vector3(0.0, 0.0, s * end), _t.net_bounce, slide, SimEvent.NET, tick)
	if depth > 0.0 and depth < _rink.net_depth and absf(p.pos.x) < post_x and absf(p.pos.y - top) < r:
		var s: float = -1.0 if before.y < top else 1.0
		p.pos.y = top + s * r
		_bounce(p, Vector3(0.0, s, 0.0), _t.net_bounce, 1.0 - _t.net_bounce, SimEvent.NET, tick)


## Players can shove the puck further than one step. That must never carry it
## through the netting.
func _stop_squeeze(p: PuckState, before: Vector3) -> void:
	if minf(before.y, p.pos.y) > _rink.net_height:
		return
	if _rink.net_between(Vector2(before.x, before.z), p.flat_pos()):
		p.pos = before
		p.vel = Vector3.ZERO


## Reflects the puck off a surface with normal n and records the hit.
func _bounce(p: PuckState, n: Vector3, bounce: float, slide: float, type: StringName, tick: int) -> void:
	var into: float = p.vel.dot(n)
	if into >= 0.0:
		return
	var along: Vector3 = p.vel - n * into
	p.vel = along * slide - n * into * bounce
	p.vel.y = minf(p.vel.y, _t.rebound_rise)
	hits.append(SimEvent.new(type, tick, p.pos, p.carrier, -into))
