class_name LostStick
extends RefCounted
## A big hit knocks the stick out of his hands. It lies where it landed until he skates
## over it, or he gets another one at his bench. Without it he can only skate and hit.


## Away from him, further after a harder hit, and always somewhere he can get to it.
static func lose(sim: MatchSim, s: SkaterState, way: Vector2, huge: bool) -> void:
	var t: SimTuning = sim.tuning
	if s.stickless or sim.config.periods == 0 or sim.solo != null or sim.rng.randf() >= (t.stick_lose_smash if huge else t.stick_lose_down):
		return
	var spread: float = deg_to_rad(t.stick_fly_spread)
	var at: Vector2 = s.pos + way.rotated(sim.rng.randf_range(-spread, spread)) * sim.rng.randf_range(t.stick_fly_least, t.stick_fly_most)
	var over: float = sim.rink.boards_distance(at) + t.stick_boards_room
	if over > 0.0:
		at -= sim.rink.boards_normal(at) * over
	if sim.rink.net_between(s.pos, at):
		at = s.pos
	s.stickless = true
	s.stick_at = at
	s.stick_turn = sim.rng.randf_range(-PI, PI)
	s.windup = 0.0
	s.pass_charge = 0.0
	s.saucer_charge = 0.0
	sim.emit(SimEvent.STICK_LOST, sim.on_ice(at), s.id, 0.0, "", s.team)


## After everybody has moved: is he over it, or at his bench?
static func step(sim: MatchSim) -> void:
	for s: SkaterState in sim.active:
		if not s.stickless or s.stun_left > 0.0:
			continue
		var there: bool = s.pos.distance_to(s.stick_at) < sim.tuning.stick_grab_reach
		if there or s.pos.distance_to(sim.bench_spot(s)) < sim.tuning.stick_bench_reach:
			s.stickless = false
			sim.emit(SimEvent.STICK_FOUND, sim.on_ice(s.pos), s.id, 0.0, "" if there else "bench", s.team)


## The nearer of the two.
static func nearest(sim: MatchSim, s: SkaterState) -> Vector2:
	var bench: Vector2 = sim.bench_spot(s)
	return s.stick_at if s.pos.distance_to(s.stick_at) <= s.pos.distance_to(bench) else bench
