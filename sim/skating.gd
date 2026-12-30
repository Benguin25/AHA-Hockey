class_name Skating
extends RefCounted
## Skater movement: momentum, turning, stopping, sprint, stamina and collisions
## with the boards and nets.

const STANDING_SPEED: float = 1.0


static func step(s: SkaterState, input: SkaterInput, puck: PuckState, t: SimTuning, dt: float) -> void:
	if s.stun_left > 0.0:
		s.vel = s.vel.move_toward(Vector2.ZERO, t.stun_friction * dt)
		s.stopping = false
		s.sprinting = false
		_let_go(s)
		s.pos += s.vel * dt
		return
	var has_puck: bool = puck.carrier == s.id
	var wish: Vector2 = input.move.limit_length(1.0)
	_update_stamina(s, input.sprint and not input.backward and wish.length() > 0.1, t, dt)

	var top: float = (t.sprint_speed if s.sprinting else t.cruise_speed) * quickness(s, t)
	if s.energy < 1.0:
		top *= 1.0 - t.tired_slow * (1.0 - s.energy)
	if has_puck:
		top *= t.carry_speed_factor
	if s.windup > t.slap_hold_time:
		top *= t.windup_speed_factor
	if s.protecting:
		top *= t.protect_speed_factor
	_update_backskating(s, input, puck, t)
	if s.backskating:
		top *= t.backskate_speed_factor

	s.stopping = false
	var speed: float = s.vel.length()
	if wish.length() < 0.1:
		s.vel = s.vel.move_toward(Vector2.ZERO, t.glide_friction * dt)
		_let_go(s)
	elif speed > STANDING_SPEED and absf(s.vel.angle_to(wish)) > deg_to_rad(t.hard_stop_angle):
		s.stopping = true
		s.turn_speed = 0.0
		# The edges bite harder and harder as he leans into it.
		_dig_in(s, t, dt)
		s.vel = s.vel.move_toward(Vector2.ZERO, t.stop_deceleration * lerpf(t.stop_bite, 1.0, s.push) * dt)
	else:
		_push(s, wish, top, t, dt)

	_turn_body(s, wish, input, puck, t, dt)
	_swing_stick(s, input, puck, t, dt)
	s.pos += s.vel * dt


## How fast he is next to an average skater, who is 1.
static func quickness(s: SkaterState, t: SimTuning) -> float:
	return (1.0 + Skills.edge(s.skills, Skills.Skater.SPEED, t) * t.skill_speed) * (t.power_speed if Powers.has(s, Powers.Kind.SPEED) else 1.0)


static func _update_stamina(s: SkaterState, wants_sprint: bool, t: SimTuning, dt: float) -> void:
	s.sprinting = wants_sprint and not s.winded and s.stamina > 0.0
	if s.sprinting and s.power != Powers.Kind.NONE:
		# He never tires with a powerup.
		pass
	elif s.sprinting:
		s.stamina = maxf(s.stamina - dt / t.stamina_seconds * (t.fight_boost if s.fired_left > 0.0 else 1.0), 0.0)
		if s.stamina == 0.0:
			s.winded = true
	else:
		s.stamina = minf(s.stamina + dt / t.stamina_refill_seconds, 1.0)
		if s.stamina >= t.stamina_recover_level:
			s.winded = false
	if s.energy < 1.0:
		s.stamina = minf(s.stamina, lerpf(t.tired_stamina, 1.0, s.energy))


## His legs take a moment to get going, whether he pushes off or digs in.
static func _dig_in(s: SkaterState, t: SimTuning, dt: float) -> void:
	s.push = lerpf(s.push, 1.0, 1.0 - exp(-t.push_build * dt))


static func _let_go(s: SkaterState) -> void:
	s.push = 0.0
	s.turn_speed = 0.0


static func _push(s: SkaterState, wish: Vector2, top: float, t: SimTuning, dt: float) -> void:
	var accel: float = t.acceleration * (t.sprint_accel_factor if s.sprinting else 1.0) * quickness(s, t)
	_dig_in(s, t, dt)
	accel *= s.push
	var speed: float = s.vel.length()
	if speed <= STANDING_SPEED:
		s.vel += wish * accel * dt
		s.turn_speed = 0.0
		return
	# Swing the travel direction round. The faster you go, the wider the arc. He
	# rolls onto his edges and off them again, so a turn starts and ends softly.
	var pace: float = clampf(speed / t.sprint_speed, 0.0, 1.0)
	var max_turn: float = deg_to_rad(lerpf(t.turn_rate_slow, t.turn_rate_fast, pace)) * (t.backskate_turn_factor if s.backskating else 1.0)
	var wanted: float = clampf(s.vel.angle_to(wish) * t.turn_settle, -max_turn, max_turn)
	s.turn_speed = lerpf(s.turn_speed, wanted, 1.0 - exp(-t.turn_build * dt))
	var turn: float = s.turn_speed * dt
	speed *= maxf(1.0 - t.turn_speed_loss * absf(turn) / (PI * 0.5), 0.0)
	var target: float = top * wish.length()
	if speed < target:
		var push: float = accel * lerpf(1.0, t.top_end_accel, clampf(speed / top, 0.0, 1.0))
		speed = minf(speed + push * dt, target)
	else:
		speed = maxf(speed - (t.glide_friction + accel * t.top_end_accel) * dt, target)
	s.vel = s.vel.normalized().rotated(turn) * speed


## Defending at normal speed, a skater who retreats turns to face the puck.
## Sprinting always means skating forwards, and holding backwards always means backwards.
static func _update_backskating(s: SkaterState, input: SkaterInput, puck: PuckState, t: SimTuning) -> void:
	if input.backward:
		s.backskating = input.move.length() > 0.1 or s.vel.length() > STANDING_SPEED
		return
	if not s.defending or s.sprinting or s.check_left > 0.0 or s.vel.length() < STANDING_SPEED:
		s.backskating = false
		return
	var away: float = rad_to_deg(absf(s.vel.angle_to(puck.flat_pos() - s.pos)))
	# Two angles, so he does not flip back and forth at the edge.
	s.backskating = away > (t.backskate_angle - 25.0 if s.backskating else t.backskate_angle)


static func _turn_body(s: SkaterState, wish: Vector2, input: SkaterInput, puck: PuckState, t: SimTuning, dt: float) -> void:
	if Dekes.spinning(s):
		s.facing = wrapf(s.facing + s.deke_side * TAU / t.spin_time * dt, -PI, PI)
		s.body_spin = 0.0
		return
	var look: Vector2 = wish
	var quick: float = t.body_spring
	if s.windup > 0.0 or s.one_timer_ready:
		look = Vector2(input.aim.x, input.aim.z) - s.pos
		quick = t.aim_spring
	elif input.backward:
		look = _backwards_look(s, wish, puck)
		quick = t.pivot_spring
	elif s.backskating or (s.defending and wish.length() < 0.1):
		look = puck.flat_pos() - s.pos
		quick = t.pivot_spring
	elif s.vel.length() > STANDING_SPEED and not s.stopping:
		look = s.vel
	elif s.stopping and s.vel.length() > t.stop_square_speed:
		# Sideways to stop, turning the way he wants to go next.
		var side: float = 1.0 if angle_difference(s.facing, wish.angle()) >= 0.0 else -1.0
		look = s.vel.rotated(side * PI * 0.5)
	if look.length() < 0.1:
		s.body_spin = 0.0
		return
	# A spring that never swings past: his body has weight, but it gets there.
	var most: float = deg_to_rad(t.body_turn_rate)
	s.body_spin += (angle_difference(s.facing, look.angle()) * quick * quick - 2.0 * quick * s.body_spin) * dt
	s.body_spin = clampf(s.body_spin, -most, most)
	s.facing = wrapf(s.facing + s.body_spin * dt, -PI, PI)


## Skating backwards on purpose he looks where he came from, or at the puck when
## that is roughly behind him anyway.
static func _backwards_look(s: SkaterState, wish: Vector2, puck: PuckState) -> Vector2:
	var way: Vector2 = s.vel if s.vel.length() > STANDING_SPEED and not s.stopping else wish
	if way.length() < 0.1:
		return s.facing_dir()
	var to_puck: Vector2 = puck.flat_pos() - s.pos
	return to_puck if s.defending and to_puck.dot(way) < 0.0 else -way


## With the puck the stick follows the cursor, or the right stick of a controller. Without it, the stick reaches for
## a loose puck nearby, so where you happen to aim never makes you miss it.
static func _swing_stick(s: SkaterState, input: SkaterInput, puck: PuckState, t: SimTuning, dt: float) -> void:
	var rate: float = deg_to_rad(t.stick_swing_rate) * dt
	if s.deke_left > 0.0:
		Dekes.swing_stick(s, t, dt)
		return
	if s.protecting:
		# Put the body between the puck and the nearest opponent.
		var side: float = -signf(angle_difference(s.facing, s.threat_angle))
		s.stick_angle = move_toward(s.stick_angle, deg_to_rad(t.protect_swing) * side, rate)
		return
	var limit: float = deg_to_rad(t.stick_swing)
	var reach: Vector2 = Vector2(input.aim.x, input.aim.z) - s.pos
	if puck.carrier != s.id:
		limit = deg_to_rad(t.stick_seek_swing)
		reach = puck.flat_pos() - s.pos
		if s.poke_left > 0.0:
			# A poke goes for the puck, whoever has it.
			s.stick_angle = clampf(angle_difference(s.facing, reach.angle()), -limit, limit)
			return
		if puck.carrier != PuckState.NOBODY or reach.length() > t.stick_seek_range:
			reach = Vector2.ZERO
	var target: float = 0.0
	if reach.length() > 0.1:
		target = clampf(angle_difference(s.facing, reach.angle()), -limit, limit)
	if puck.carrier == s.id and input.hands != 0.0:
		target = clampf(input.hands, -1.0, 1.0) * limit
	s.stick_angle = move_toward(s.stick_angle, target, rate)


static func reach_of(s: SkaterState, t: SimTuning) -> float:
	return (t.stick_reach * Dekes.reach(s, t) + (t.poke_reach if s.poke_left > 0.0 else 0.0)) * Powers.size_of(s, t)


## Where the blade sits on the ice.
static func blade(s: SkaterState, t: SimTuning) -> Vector2:
	var forward: Vector2 = Vector2.from_angle(s.facing + s.stick_angle)
	return s.pos + forward * reach_of(s, t) + forward.orthogonal() * (t.stick_side if s.left else -t.stick_side) * Powers.size_of(s, t)


## Keeps the skater inside the boards and out of the nets.
## Returns how hard (m/s) they hit something, or 0.
static func collide(s: SkaterState, rink: RinkSpec, t: SimTuning) -> float:
	var impact: float = 0.0
	for end: float in [-1.0, 1.0]:
		impact = maxf(impact, _collide_net(s, rink, t, end))
	var gap: float = rink.boards_distance(s.pos) + t.skater_radius
	if gap > 0.0:
		var out: Vector2 = rink.boards_normal(s.pos)
		s.pos -= out * gap
		impact = maxf(impact, _stop_into(s, out))
	return impact


static func _collide_net(s: SkaterState, rink: RinkSpec, t: SimTuning, end: float) -> float:
	var front: float = rink.goal_line_z() * end
	var half := Vector2(rink.net_width * 0.5 + rink.post_radius * 2.0, rink.net_depth * 0.5)
	var centre := Vector2(0.0, front + end * half.y)
	var local: Vector2 = s.pos - centre
	var nearest: Vector2 = local.clamp(-half, half)
	var away: Vector2 = local - nearest
	var depth: float = t.skater_radius - away.length()
	if depth <= 0.0:
		return 0.0
	if away.length() < 0.0001:
		# Centre is inside the net: leave by the shortest side.
		var over: Vector2 = half - local.abs()
		if over.x < over.y:
			away = Vector2(-1.0 if local.x < 0.0 else 1.0, 0.0)
			depth = over.x + t.skater_radius
		else:
			away = Vector2(0.0, -1.0 if local.y < 0.0 else 1.0)
			depth = over.y + t.skater_radius
	var push: Vector2 = away.normalized()
	s.pos += push * depth
	return _stop_into(s, -push)


static func collide_goalie(s: SkaterState, g: GoalieState, t: SimTuning) -> float:
	if not g.in_net():
		return 0.0
	var away: Vector2 = s.pos - g.pos
	var overlap: float = t.skater_radius + t.goalie_body_radius - away.length()
	if overlap <= 0.0 or away.length() < 0.0001:
		return 0.0
	s.pos += away.normalized() * overlap
	return _stop_into(s, -away.normalized())


## What he takes up besides the circle he stands in: he leans forward, and lying down he is long.
static func _room(s: SkaterState, way: Vector2, t: SimTuning) -> float:
	return t.down_room if s.down else t.lean_room * maxf(s.facing_dir().dot(way), 0.0)


## Two skaters cannot share a spot. They share the speed between them instead.
## Close is for two men in a fight, who stand as near as they like.
## Returns how fast they came together.
static func collide_pair(a: SkaterState, b: SkaterState, t: SimTuning, close: bool = false) -> float:
	var away: Vector2 = b.pos - a.pos
	var n: Vector2 = away.normalized() if away.length() > 0.0001 else Vector2.RIGHT
	var room: float = 0.0 if close else _room(a, n, t) + _room(b, -n, t)
	var overlap: float = t.skater_radius * (Powers.size_of(a, t) + Powers.size_of(b, t)) + room - away.length()
	if overlap <= 0.0:
		return 0.0
	a.pos -= n * overlap * 0.5
	b.pos += n * overlap * 0.5
	var closing: float = (a.vel - b.vel).dot(n)
	if closing <= 0.0:
		return 0.0
	a.vel -= n * closing * 0.5
	b.vel += n * closing * 0.5
	return closing


## Removes speed going into a surface and returns how much there was.
static func _stop_into(s: SkaterState, into: Vector2) -> float:
	var speed: float = s.vel.dot(into)
	if speed <= 0.0:
		return 0.0
	s.vel -= into * speed
	return speed
