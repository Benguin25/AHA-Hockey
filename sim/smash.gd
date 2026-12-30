class_name Smash
extends RefCounted
## What happens after the biggest hits: men flying into the glass, over the
## boards or out of the game, and shots that take the goalie into his net.


## He stands this far behind the boards to climb them, and that takes this share
## of the time he needs to get back.
const CLIMB_REACH: float = 0.45
const CLIMB_FROM: float = 0.68


## Once a tick, after everyone has moved.
static func step(sim: MatchSim) -> void:
	for s: SkaterState in sim.skaters:
		if s.flying:
			s.flew += s.vel.length() * MatchSim.DT
		if s.wall_speed > 0.0:
			_into_boards(sim, s, s.wall_speed)
			s.wall_speed = 0.0
		if s.stun_left == 0.0:
			s.flying = false
		if s.place == SkaterState.Place.OVER:
			_climb_back(sim, s)
	if sim.phase != MatchSim.Phase.PLAY:
		return
	if sim.hurt_team >= 0:
		# Play goes on until his own team has the puck.
		sim.hurt_wait -= MatchSim.DT
		if sim.hurt_wait <= 0.0 and sim.team_with_puck() == sim.hurt_team:
			sim.blow(sim.tuning.trouble_pause, sim.rink.nearest_dot(sim.puck.flat_pos()), "injury")
			return
	if sim.trouble_left > 0.0:
		sim.trouble_left -= MatchSim.DT
		if sim.trouble_left <= 0.0:
			sim.blow(sim.tuning.trouble_pause, sim.rink.nearest_dot(sim.puck.flat_pos()), "glass")


## The referee stops play in a moment, not at once, so everyone sees what happened.
static func _stop_soon(sim: MatchSim) -> void:
	if sim.phase != MatchSim.Phase.PLAY or sim.config.periods == 0 or sim.solo != null or sim.config.mode != MatchConfig.Mode.GAME:
		return
	if sim.trouble_left <= 0.0:
		sim.trouble_left = sim.tuning.trouble_wait


## A man who was knocked down slid into the boards at this speed.
static func _into_boards(sim: MatchSim, s: SkaterState, speed: float) -> void:
	var t: SimTuning = sim.tuning
	if not s.flying or s.place != SkaterState.Place.ICE or sim.solo != null:
		return
	s.flying = false
	# Only a hit right at the boards sends him over, and one from far out breaks nothing.
	if s.flew > t.glass_slide:
		return
	var bench: bool = sim.rink.at_bench(s.pos)
	var over: bool = speed > t.over_speed and s.flew <= t.over_slide and sim.rng.randf() < (t.over_chance if bench else t.over_glass_chance)
	# Over the boards there means through the glass, so that breaks with him.
	if not bench and sim.rink.glass_height > 0.0 and (over or speed >= t.glass_break_speed and sim.rng.randf() < t.glass_break_chance):
		_break_glass(sim, s.pos, speed, s.id)
	if over:
		_send_over(sim, s, speed)


static func _break_glass(sim: MatchSim, at: Vector2, speed: float, id: int) -> void:
	var wall: Vector2 = at - sim.rink.boards_normal(at) * sim.rink.boards_distance(at)
	sim.emit(SimEvent.GLASS_BREAK, Vector3(wall.x, sim.rink.board_height + sim.rink.glass_height * 0.4, wall.y), id, speed)
	sim.glass_out = sim.config.periods > 0
	_stop_soon(sim)


## His team plays on without him until he has climbed back.
static func _send_over(sim: MatchSim, s: SkaterState, speed: float) -> void:
	s.place = SkaterState.Place.OVER
	s.stun_left = maxf(s.stun_left, sim.tuning.down_time)
	s.away_left = s.stun_left + sim.tuning.climb_time
	var out: Vector2 = sim.rink.boards_normal(s.pos)
	# He keeps some of what he had along the boards.
	s.facing = (-out).angle()
	s.vel = out * sim.tuning.over_flight + (s.vel - out * s.vel.dot(out)) * 0.5
	if sim.puck.carrier == s.id:
		sim.lose_puck(s)
	sim.count_players()
	sim.emit(SimEvent.OVER_BOARDS, sim.on_ice(s.pos), s.id, speed, "bench" if sim.rink.at_bench(s.pos) else "glass", s.team)


static func _climb_back(sim: MatchSim, s: SkaterState) -> void:
	var t: SimTuning = sim.tuning
	var out: Vector2 = sim.rink.boards_normal(s.pos)
	var depth: float = sim.rink.boards_distance(s.pos)
	if s.stun_left > 0.0:
		if not s.hurt:
			s.stun_left = maxf(s.stun_left - MatchSim.DT, 0.0)
			s.away_left -= MatchSim.DT
		s.pos += s.vel * MatchSim.DT
		s.vel *= exp(-t.over_drag * MatchSim.DT)
		if sim.rink.boards_distance(s.pos) >= t.over_depth:
			s.pos -= out * (sim.rink.boards_distance(s.pos) - t.over_depth)
			s.vel = Vector2.ZERO
		if s.stun_left == 0.0:
			s.down = false
		return
	s.away_left -= MatchSim.DT
	# Up to the boards first, and then over them.
	var walking: float = s.away_left - t.climb_time * CLIMB_FROM
	var goal: float = CLIMB_REACH if walking > 0.0 else -t.skater_radius
	var way: float = (depth - goal) / maxf(walking if walking > 0.0 else s.away_left, MatchSim.DT)
	s.pos -= out * way * MatchSim.DT
	if s.away_left > 0.0:
		return
	s.away_left = 0.0
	s.place = SkaterState.Place.ICE
	s.pos -= out * maxf(sim.rink.boards_distance(s.pos) + t.skater_radius, 0.0)
	s.vel = Vector2.ZERO
	s.steady_left = t.steady_time
	sim.count_players()
	sim.emit(SimEvent.BACK_ON, sim.on_ice(s.pos), s.id, 0.0, "", s.team)


## The puck went into the glass this hard.
static func shot_at_glass(sim: MatchSim, at: Vector3, speed: float, sure: bool = false) -> void:
	var spot := Vector2(at.x, at.z)
	if speed > sim.tuning.glass_shot_speed and not sim.rink.at_bench(spot) and sim.solo == null and sim.rink.glass_height > 0.0 \
			and (sure or sim.rng.randf() < sim.tuning.glass_shot_chance):
		_break_glass(sim, spot, speed, PuckState.NOBODY)


## A hit that ends his night. Somebody has to be left on the bench to take his spot.
static func maybe_hurt(sim: MatchSim, victim: SkaterState, force: float) -> void:
	var t: SimTuning = sim.tuning
	if sim.config.periods == 0 or force < t.injury_force or sim.rng.randf() > t.injury_chance or next_man(sim, victim.team) < 0:
		return
	victim.hurt = true
	sim.emit(SimEvent.INJURY, sim.on_ice(victim.pos), victim.id, force, "", victim.team)
	sim.hurt_team = victim.team
	sim.hurt_wait = t.trouble_wait


## The first name on the roster who is free to play, or -1.
static func next_man(sim: MatchSim, team: int, but: int = -1) -> int:
	var taken: Array[int] = [but]
	for s: SkaterState in sim.skaters:
		if s.team == team and not (s.id in sim.extras and s.place == SkaterState.Place.BENCH):
			taken.append(s.man)
	for sit: Fight.Sitting in sim.sitting:
		if sim.skaters[sit.skater].team == team:
			taken.append(sit.man)
	for man: int in sim.config.dressed:
		if man not in taken and Vector2i(team, man) not in sim.unfit:
			return man
	return -1


## At a stop, whoever is hurt goes off and somebody from the bench takes his spot.
static func send_in(sim: MatchSim) -> void:
	for s: SkaterState in sim.skaters:
		if not s.hurt:
			continue
		s.hurt = false
		s.stun_left = 0.0
		s.down = false
		if sim.shifts != null and s.id not in sim.extras:
			# The next whistle change finds somebody for his spot.
			sim.unfit.append(Vector2i(s.team, s.man))
			continue
		var fresh: int = next_man(sim, s.team)
		if fresh >= 0:
			sim.unfit.append(Vector2i(s.team, s.man))
			sim.put_man(s, fresh)
			s.stamina = 1.0
			sim.emit(SimEvent.SUBSTITUTE, sim.on_ice(s.pos), s.id, 0.0, "", s.team)
	Fight.change_men(sim)


## A shot this hard can put him on his back in the net. The puck drops dead in front.
static func shot_at_goalie(sim: MatchSim, g: GoalieState, speed: float, sure: bool = false) -> bool:
	var t: SimTuning = sim.tuning
	if g.knocked_left > 0.0 or not sure and (speed < t.goalie_knock_speed or sim.rng.randf() > t.goalie_knock_chance):
		return false
	g.knocked_left = t.goalie_knock_time
	g.vel = Vector2(0.0, g.end * t.goalie_knock_push)
	g.reading = false
	g.cover_clock = 0.0
	sim.puck.vel *= t.goalie_knock_rebound
	sim.emit(SimEvent.GOALIE_DOWN, g.to_world(0.0, 0.8), -1, speed, "", g.team)
	return true


## He slides back over his line and lies there until his head clears.
static func slide_goalie(sim: MatchSim, g: GoalieState) -> void:
	var t: SimTuning = sim.tuning
	g.knocked_left = maxf(g.knocked_left - MatchSim.DT, 0.0)
	var deepest: float = sim.rink.goal_line_z() + sim.rink.net_depth * 0.5
	g.pos.y += g.vel.y * MatchSim.DT
	g.pos.x = move_toward(g.pos.x, 0.0, MatchSim.DT)
	if g.pos.y * g.end > deepest:
		g.pos.y = deepest * g.end
		g.vel = Vector2.ZERO
	g.vel = g.vel.move_toward(Vector2.ZERO, t.stun_friction * MatchSim.DT)
	g.drop = move_toward(g.drop, 1.0, MatchSim.DT / t.goalie_drop_time)
	GoalieBrain.place_parts(g, t)
