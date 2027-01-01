class_name Contact
extends RefCounted
## Everything one player does to another: body checks, poke checks, stick lifts.


## Runs the timers and starts whatever the buttons ask for.
static func start_moves(sim: MatchSim, s: SkaterState, input: SkaterInput) -> void:
	var t: SimTuning = sim.tuning
	var dt: float = MatchSim.DT
	s.check_left = maxf(s.check_left - dt, 0.0)
	s.check_wait = maxf(s.check_wait - dt, 0.0)
	s.check_hold = maxf(s.check_hold - dt, 0.0)
	if not input.shoot or s.stun_left > 0.0 or sim.phase != MatchSim.Phase.PLAY or sim.team_in_control() == s.team:
		s.check_hold = 0.0
	s.poke_left = maxf(s.poke_left - dt, 0.0)
	s.poke_wait = maxf(s.poke_wait - dt, 0.0)
	s.lift_wait = maxf(s.lift_wait - dt, 0.0)
	s.lifted_left = maxf(s.lifted_left - dt, 0.0)
	s.steady_left = maxf(s.steady_left - dt, 0.0)
	s.fired_left = maxf(s.fired_left - dt, 0.0)
	if s.stun_left > 0.0:
		if s.hurt:
			return
		s.stun_left = maxf(s.stun_left - dt, 0.0)
		if s.stun_left == 0.0:
			s.down = false
			s.steady_left = t.steady_time
		return
	if sim.late_left > 0.0 and not s.stickless and sim.active.has(s) and input.shoot and not s.shoot_was_down and s.check_wait == 0.0:
		_lunge(sim, s, input)
		return
	if sim.puck.carrier == s.id or sim.phase != MatchSim.Phase.PLAY:
		return
	if s.stickless:
		s.poke_left = 0.0
	if s.poke_left > 0.0 and not s.poke_used:
		_try_poke(sim, s)
	# While your own team has the puck, the shoot button means one-timer.
	if input.shoot and not s.shoot_was_down and s.check_wait == 0.0 and sim.team_in_control() != s.team:
		_lunge(sim, s, input)
		s.check_hold = t.check_hold_time
	elif s.check_hold > 0.0 and s.check_left == 0.0 and _can_reach_one(sim, s):
		# Held since before the other man got here. It works once.
		_lunge(sim, s, input)
		s.check_hold = 0.0
	if s.stickless:
		return
	if input.deke and not s.deke_was_down and s.poke_wait == 0.0:
		s.poke_left = t.poke_time
		s.poke_wait = t.poke_time + t.poke_cooldown
		s.poke_used = false
	if input.saucer and not s.saucer_was_down and s.lift_wait == 0.0:
		_lift(sim, s)


## Somebody it is fair to hit is in front of him, near enough for a lunge to get there.
static func _can_reach_one(sim: MatchSim, s: SkaterState) -> bool:
	var t: SimTuning = sim.tuning
	var going: Vector2 = s.vel if s.vel.length() > 1.0 else s.facing_dir()
	for foe: SkaterState in sim.active:
		if foe.team == s.team or foe.down or foe.stun_left > 0.0 or foe.steady_left > 0.0 or not Referee.is_fair_game(sim, foe):
			continue
		var to_foe: Vector2 = foe.pos - s.pos
		var closing: float = (s.vel - foe.vel).dot(to_foe.normalized()) + t.check_burst
		if to_foe.dot(going) > 0.0 and closing > t.check_min_speed and to_foe.length() - t.skater_radius * 2.0 < minf(closing * t.check_time, t.check_assist_range):
			return true
	return false


static func _lunge(sim: MatchSim, s: SkaterState, input: SkaterInput) -> void:
	var t: SimTuning = sim.tuning
	var way: Vector2 = s.vel.normalized() if s.vel.length() > 1.0 else s.facing_dir()
	var best: float = t.check_assist_range
	for foe: SkaterState in sim.active:
		if foe.team == s.team or foe.down:
			continue
		# Lead him a little, and only home in on someone you are roughly aiming at.
		var to_foe: Vector2 = foe.pos + (foe.vel - s.vel) * t.check_time * 0.4 - s.pos
		var aimed: bool = to_foe.dot(Vector2(input.aim.x, input.aim.z) - s.pos) > 0.0 or to_foe.dot(way) > 0.0
		if aimed and foe.pos.distance_to(s.pos) < best:
			best = foe.pos.distance_to(s.pos)
			way = to_foe.normalized()
	s.vel = (s.vel + way * t.check_burst).limit_length(t.sprint_speed + t.check_burst * 0.5)
	s.check_left = t.check_time
	s.check_wait = t.check_time + t.check_cooldown


## Two opponents ran into each other at this closing speed.
static func collide(sim: MatchSim, a: SkaterState, b: SkaterState, closing: float) -> void:
	var t: SimTuning = sim.tuning
	var a_checks: bool = (a.check_left > 0.0 or a.check_hold > 0.0 and Referee.is_fair_game(sim, b) or Powers.is_unstoppable(a)) and a.stun_left == 0.0
	var b_checks: bool = (b.check_left > 0.0 or b.check_hold > 0.0 and Referee.is_fair_game(sim, a) or Powers.is_unstoppable(b)) and b.stun_left == 0.0
	if Powers.is_unstoppable(a) != Powers.is_unstoppable(b):
		# Whoever ran into whom.
		a_checks = Powers.is_unstoppable(a)
		b_checks = not a_checks
	if closing > t.check_min_speed and (a_checks or b_checks):
		# If both are checking, the one bringing more speed wins.
		var towards_b: float = a.vel.dot(b.pos - a.pos) + b.vel.dot(b.pos - a.pos)
		if a_checks and (not b_checks or towards_b >= 0.0):
			_hit(sim, a, b, closing)
		else:
			_hit(sim, b, a, closing)
	elif closing > t.contact_lose_speed:
		for s: SkaterState in [a, b]:
			if sim.puck.carrier == s.id and not Powers.is_unstoppable(s):
				sim.lose_puck(s)


static func _hit(sim: MatchSim, hitter: SkaterState, victim: SkaterState, closing: float) -> void:
	var t: SimTuning = sim.tuning
	hitter.check_left = 0.0
	hitter.check_hold = 0.0
	var mighty: bool = Powers.is_unstoppable(hitter)
	if victim.steady_left > 0.0 or victim.stun_left > 0.0:
		return
	var way: Vector2 = (victim.pos - hitter.pos).normalized()
	var force: float = closing * (1.0 + (Skills.edge(hitter.skills, Skills.Skater.CHECKING, t) - Skills.edge(victim.skills, Skills.Skater.CHECKING, t)) * 0.5 * t.skill_hit)
	# He never saw it coming.
	force *= 1.0 + t.blind_side_bonus * clampf(way.dot(victim.facing_dir()), 0.0, 1.0)
	if mighty:
		force *= t.power_hit_force
	if victim.protecting:
		force *= t.protect_hit_factor
	elif Dekes.spinning(victim):
		force *= t.spin_hit_factor
	var had_puck: bool = sim.puck.carrier == victim.id
	# In the back without the speed for a real hit, it is all arms and stick.
	var cross: bool = not mighty and force <= t.knock_down_force and Referee.is_from_behind(sim, hitter, victim)
	var late: bool = sim.phase == MatchSim.Phase.DEAD
	if not late and not mighty:
		sim.ref.check_hit(sim, hitter, victim, force, had_puck, cross)
	if had_puck:
		sim.lose_puck(victim)
		hitter.pickup_wait = t.stripped_wait
	var huge: bool = force > t.smash_force
	victim.down = cross or force > t.knock_down_force
	victim.flying = victim.down
	victim.flew = 0.0
	victim.stun_left = t.smash_time if huge else t.down_time if victim.down else t.stagger_time
	victim.vel += way * force * (t.smash_push if huge else t.hit_push)
	# It costs him something too. He drives through a small man, not through a wall.
	if not mighty:
		hitter.vel -= way * minf(maxf(hitter.vel.dot(way), 0.0), closing) * t.hit_recoil
	victim.check_left = 0.0
	victim.poke_left = 0.0
	sim.emit(SimEvent.HIT, sim.on_ice(victim.pos), hitter.id, force,
		"smash" if huge else "cross" if cross else "down" if victim.down else "stagger", hitter.team, victim.id)
	if late:
		victim.flying = false
		sim.ref.late_hit(sim, hitter, victim, huge)
		if huge or victim.down:
			Fight.anger(sim, hitter, victim)
		return
	if victim.down:
		LostStick.lose(sim, victim, way, huge)
	if huge:
		Fight.anger(sim, hitter, victim)
		Smash.maybe_hurt(sim, victim, force)


static func _try_poke(sim: MatchSim, s: SkaterState) -> void:
	var t: SimTuning = sim.tuning
	if sim.puck.carrier == PuckState.NOBODY:
		return
	var foe: SkaterState = sim.skaters[sim.puck.carrier]
	var puck: Vector2 = sim.puck.flat_pos()
	# Anywhere along the stick counts, not just the tip.
	var touch: Vector2 = Geometry2D.get_closest_point_to_segment(puck, s.pos, Skating.blade(s, t))
	if foe.team == s.team or touch.distance_to(puck) > t.poke_radius:
		return
	s.poke_used = true
	var through_him: bool = _body_in_the_way(s.pos, puck, foe, t)
	if through_him and not Powers.is_unstoppable(foe) and sim.config.ref_strictness > 0.0 and sim.rng.randf() < t.trip_chance:
		_trip(sim, s, foe)
		return
	if Powers.is_unstoppable(foe) or through_him or sim.rng.randf() > t.poke_chance * _steal_factor(s, foe, t):
		if sim.config.ref_strictness > 0.0 and sim.rng.randf() < t.slash_chance:
			_slash(sim, s, foe)
			return
		sim.emit(SimEvent.POKE, sim.puck.pos, s.id, 0.0, "missed", s.team, foe.id)
		return
	sim.lose_puck(foe)
	# Loose, not stolen: the two of them have to race for it.
	foe.pickup_wait = t.stripped_wait
	s.pickup_wait = t.stripped_wait
	var spread: float = deg_to_rad(t.poke_spread)
	var way: Vector2 = (puck - s.pos).normalized().rotated(sim.rng.randf_range(-spread, spread))
	var speed: Vector2 = foe.vel * 0.3 + way * t.poke_speed
	sim.puck.vel = Vector3(speed.x, 0.0, speed.y)
	sim.emit(SimEvent.POKE, sim.puck.pos, s.id, t.poke_speed, "won", s.team, foe.id)


## The stick caught his legs instead of the puck.
static func _trip(sim: MatchSim, s: SkaterState, foe: SkaterState) -> void:
	sim.ref.foul(sim, "tripping", s, foe, true)
	sim.lose_puck(foe)
	foe.down = true
	foe.stun_left = sim.tuning.down_time
	sim.emit(SimEvent.POKE, sim.on_ice(foe.pos), s.id, 0.0, "trip", s.team, foe.id)


## The stick came down on his hands. The puck is loose and he cannot use his
## stick for a moment.
static func _slash(sim: MatchSim, s: SkaterState, foe: SkaterState) -> void:
	sim.ref.foul(sim, "slashing", s, foe, true)
	sim.lose_puck(foe)
	foe.lifted_left = sim.tuning.slash_time
	sim.emit(SimEvent.POKE, sim.on_ice(foe.pos), s.id, 0.0, "slash", s.team, foe.id)


## Lifts the stick of the nearest opponent in reach. The carrier loses the puck,
## anyone else just cannot play it for a moment.
static func _lift(sim: MatchSim, s: SkaterState) -> void:
	var t: SimTuning = sim.tuning
	var foe: SkaterState = IceSense.nearest_opponent(sim, s.pos, s.team)
	s.lift_wait = t.lift_cooldown
	if foe == null or foe.pos.distance_to(s.pos) > t.lift_range:
		return
	if Powers.is_unstoppable(foe):
		return
	if sim.rng.randf() > t.lift_chance * _steal_factor(s, foe, t):
		sim.emit(SimEvent.STICK_LIFT, sim.on_ice(foe.pos), s.id, 0.0, "missed", s.team, foe.id)
		if sim.config.ref_strictness > 0.0 and sim.rng.randf() < t.hook_chance:
			var behind: bool = (foe.pos - s.pos).dot(foe.facing_dir()) > 0.0
			sim.ref.foul(sim, "hooking" if behind else "high_stick", s, foe, sim.puck.carrier == foe.id)
			foe.stun_left = maxf(foe.stun_left, t.stagger_time)
		return
	foe.lifted_left = t.lift_time
	if sim.puck.carrier == foe.id:
		sim.lose_puck(foe)
		foe.pickup_wait = t.stripped_wait
		s.pickup_wait = t.stripped_wait
	sim.emit(SimEvent.STICK_LIFT, sim.on_ice(foe.pos), s.id, 0.0, "won", s.team, foe.id)


## The thief's stick against the other man's hands, and what the other man is doing.
static func _steal_factor(s: SkaterState, foe: SkaterState, t: SimTuning) -> float:
	var skill: float = (1.0 + Skills.edge(s.skills, Skills.Skater.STEALING, t) * t.skill_steal) * (1.0 - Skills.edge(foe.skills, Skills.Skater.HANDS, t) * t.skill_hands)
	if foe.deke_left > 0.0:
		return t.deke_steal_factor * skill
	return (t.protect_steal_factor if foe.protecting else 1.0) * skill


static func _body_in_the_way(from: Vector2, puck: Vector2, foe: SkaterState, t: SimTuning) -> bool:
	return Geometry2D.get_closest_point_to_segment(foe.pos, from, puck).distance_to(foe.pos) < t.skater_radius * 0.8
