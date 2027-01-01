class_name Referee
extends RefCounted
## Decides what is a foul, who sits for it and how many are allowed on the ice.
## Fouls come out of normal plays that were mistimed. Nobody has a foul button.

const NOBODY: int = -1

## In the order they were given. Only the first few of each team are running.
var penalties: Array[Penalty] = []
## Seen, but play goes on until the guilty team touches the puck.
var delayed: Array[Penalty] = []
## Who takes a penalty shot at the next stop.
var shot_for: int = NOBODY
## Attackers were over the blue line before the puck. They have to come out
## before their team touches it, or it is offside.
var offside: Array[bool] = [false, false]
## Whose long clear from his own half is still on its way, or -1.
var icing: int = NOBODY
## Who sent the puck out of his own zone, and nothing has touched it since, or -1.
var cleared_by: int = NOBODY
## Who dumped it in from the other side of the middle, or -1. Down there it looks like icing.
var _dumped: int = NOBODY
var _was_in: Array[bool] = [false, false]
## Play just started. A puck that is already in the zone was not brought in.
var _fresh: bool = true


## Someone did something he should not. It hurts either way, but the ref has to
## see it. had_puck is whether the victim was carrying.
func foul(sim: MatchSim, kind: String, by: SkaterState, on: SkaterState, had_puck: bool, major: bool = false) -> void:
	if sim.solo != null or sim.phase != MatchSim.Phase.PLAY:
		return
	if sim.whistle != null:
		sim.whistle.saw_foul(sim, kind, by, on, major, had_puck and _was_clear(sim, by, on))
		return
	if sim.rng.randf() > sim.config.ref_strictness:
		return
	for p: Penalty in delayed:
		if p.skater == by.id:
			return
	var given := Penalty.new(by.id, by.team, kind, length_of(sim, major), major)
	if had_puck and shot_for == NOBODY and _was_clear(sim, by, on):
		shot_for = on.id
		given.free_shot = true
	delayed.append(given)
	sim.emit(SimEvent.ARM_UP, sim.on_ice(by.pos), by.id, 0.0, kind, by.team, on.id)


static func length_of(sim: MatchSim, major: bool) -> float:
	var t: SimTuning = sim.tuning
	var minor: float = sim.config.penalty_seconds if sim.config.penalty_seconds > 0.0 else clampf(sim.config.period_seconds * t.minor_share, t.minor_min, t.minor_max)
	return minor * t.major_factor if major else minor


## Past the middle with only the goalie to beat, and caught from behind.
static func _was_clear(sim: MatchSim, by: SkaterState, on: SkaterState) -> bool:
	var dir: float = MatchSim.attack_dir(on.team)
	if on.pos.y * dir < 0.0 or by.pos.y * dir > on.pos.y * dir:
		return false
	for s: SkaterState in sim.active:
		if s.team != on.team and s.pos.y * dir > on.pos.y * dir:
			return false
	return true


static func is_from_behind(sim: MatchSim, hitter: SkaterState, victim: SkaterState) -> bool:
	return (victim.pos - hitter.pos).normalized().dot(victim.facing_dir()) > cos(deg_to_rad(sim.tuning.behind_angle))


## A hit is clean on the man with the puck, or who just had it, from the front
## or side, without a long run at him.
## He has the puck, just had it, or is fighting for it.
static func is_fair_game(sim: MatchSim, s: SkaterState) -> bool:
	return sim.puck.carrier == s.id or s.since_puck < sim.tuning.finish_check_time or s.pos.distance_to(sim.puck.flat_pos()) < sim.tuning.battle_distance


static func check_hit(sim: MatchSim, hitter: SkaterState, victim: SkaterState, force: float, had_puck: bool, cross: bool = false) -> void:
	var t: SimTuning = sim.tuning
	var from_behind: bool = is_from_behind(sim, hitter, victim)
	var by_the_boards: bool = sim.rink.boards_distance(victim.pos) > -t.boarding_distance
	var fair: bool = had_puck or is_fair_game(sim, victim)
	if from_behind and by_the_boards:
		sim.ref.foul(sim, "boarding", hitter, victim, had_puck, force > t.major_force)
	elif cross:
		sim.ref.foul(sim, "cross_checking", hitter, victim, had_puck)
	elif not fair:
		sim.ref.foul(sim, "interference", hitter, victim, had_puck)
	elif from_behind or hitter.run_up > t.charge_time:
		sim.ref.foul(sim, "charging", hitter, victim, had_puck)
	else:
		if sim.whistle != null:
			sim.whistle.saw_clean(sim, hitter, victim)
		return
	# Whether the referee saw it or not, the other man did.
	Fight.anger(sim, hitter, victim)


## After the whistle nobody waits for the next one: he gets it there and then.
func late_hit(sim: MatchSim, by: SkaterState, on: SkaterState, huge: bool) -> void:
	var rule: MatchConfig.LateHits = sim.config.late_hits
	if rule == MatchConfig.LateHits.FREE or rule == MatchConfig.LateHits.HUGE and not huge or _owes(by.id):
		return
	var given := Penalty.new(by.id, by.team, "roughing", length_of(sim, false), false)
	GoaliePull.hand_over(sim, given)
	penalties.append(given)
	sim.dead_timer = maxf(sim.dead_timer, sim.tuning.penalty_pause)
	sim.emit(SimEvent.PENALTY, sim.on_ice(by.pos), by.id, given.length, given.kind, by.team, on.id)


## True when the puck is over the line this team attacks.
static func puck_is_in(sim: MatchSim, team: int) -> bool:
	return sim.puck.pos.z * MatchSim.attack_dir(team) > sim.rink.blue_line_z()


static func is_over_line(sim: MatchSim, s: SkaterState) -> bool:
	return s.pos.y * MatchSim.attack_dir(s.team) > sim.rink.blue_line_z() + sim.tuning.offside_slack


## A teammate is over the line this team attacks. The man with the puck never counts.
static func someone_ahead(sim: MatchSim, team: int) -> bool:
	for s: SkaterState in sim.active:
		if s.team == team and s.id != sim.puck.carrier and is_over_line(sim, s):
			return true
	return false


func _watch_lines(sim: MatchSim) -> void:
	for team: int in 2:
		var inside: bool = puck_is_in(sim, team)
		var ahead: bool = someone_ahead(sim, team)
		var brought: bool = sim.puck.last_touch >= 0 and sim.skaters[sim.puck.last_touch].team == team
		if inside and not _was_in[team] and not _fresh and brought and ahead:
			offside[team] = true
		elif inside and not _was_in[team] and not _fresh and brought and sim.whistle != null and sim.whistle.lines and _is_close(sim, team):
			sim.whistle.saw_line(sim, "offside", team, _line_spot(sim, team), false)
		elif not inside or not ahead:
			offside[team] = false
		_was_in[team] = inside
		if offside[team] and sim.puck.carrier >= 0 and sim.skaters[sim.puck.carrier].team == team:
			if sim.whistle != null and sim.whistle.lines:
				# It is up to him. If he says nothing, they play on.
				offside[team] = false
				sim.whistle.saw_line(sim, "offside", team, _line_spot(sim, team))
				continue
			sim.blow(sim.tuning.freeze_pause, _line_spot(sim, team), "offside")
			return
	_fresh = false


static func _line_spot(sim: MatchSim, team: int) -> Vector2:
	var side: float = 1.0 if sim.puck.pos.x >= 0.0 else -1.0
	return sim.rink.nearest_dot(Vector2(side * sim.rink.dot_from_centre, (sim.rink.blue_line_z() - 1.0) * MatchSim.attack_dir(team)))


## A teammate without the puck is nearly over the line, but not quite.
static func _is_close(sim: MatchSim, team: int) -> bool:
	for s: SkaterState in sim.active:
		if s.team == team and s.id != sim.puck.carrier and absf(s.pos.y * MatchSim.attack_dir(team) - sim.rink.blue_line_z()) < sim.whistle.tuning.close_line:
			return true
	return false


## Sent from his own half, untouched over the far goal line, with one of theirs
## closest to it. A team that is short may do it.
func _watch_icing(sim: MatchSim) -> void:
	for e: SimEvent in sim.events:
		if e.type in [SimEvent.SHOT, SimEvent.PASS]:
			var own_half: bool = e.pos.z * MatchSim.attack_dir(e.team) < 0.0
			icing = e.team if own_half and sim.count_of(e.team) >= sim.count_of(1 - e.team) else NOBODY
			_dumped = e.team if icing == NOBODY and not puck_is_in(sim, e.team) else NOBODY
		elif e.type in [SimEvent.PICKUP, SimEvent.TOUCH, SimEvent.BODY, SimEvent.SAVE, SimEvent.GOALIE_TOUCH, SimEvent.POST, SimEvent.NET]:
			icing = NOBODY
			_dumped = NOBODY
	if sim.whistle != null and _dumped != NOBODY and sim.puck.pos.z * MatchSim.attack_dir(_dumped) > sim.rink.goal_line_z() + sim.tuning.puck_radius:
		if sim.whistle.lines:
			sim.whistle.saw_line(sim, "icing", _dumped, _icing_spot(sim, _dumped), false)
		_dumped = NOBODY
	if icing == NOBODY or sim.puck.pos.z * MatchSim.attack_dir(icing) < sim.rink.goal_line_z() + sim.tuning.puck_radius:
		return
	var team: int = icing
	icing = NOBODY
	var closest: SkaterState = null
	for s: SkaterState in sim.active:
		if closest == null or s.pos.distance_to(sim.puck.flat_pos()) < closest.pos.distance_to(sim.puck.flat_pos()):
			closest = s
	if closest.team != team:
		var spot: Vector2 = _icing_spot(sim, team)
		if sim.whistle != null and sim.whistle.lines:
			sim.whistle.saw_line(sim, "icing", team, spot)
			return
		sim.blow(sim.tuning.freeze_pause, spot, "icing")


static func _icing_spot(sim: MatchSim, team: int) -> Vector2:
	var side: float = 1.0 if sim.puck.pos.x >= 0.0 else -1.0
	return sim.rink.nearest_dot(Vector2(side * 0.1, -MatchSim.attack_dir(team) * sim.rink.goal_line_z()))


func _watch_clears(sim: MatchSim) -> void:
	for e: SimEvent in sim.events:
		if e.type in [SimEvent.SHOT, SimEvent.PASS]:
			cleared_by = e.skater if e.pos.z * MatchSim.attack_dir(e.team) < -sim.rink.blue_line_z() else NOBODY
		elif e.type in [SimEvent.PICKUP, SimEvent.TOUCH, SimEvent.BODY, SimEvent.SAVE, SimEvent.GOALIE_TOUCH, SimEvent.POST, SimEvent.NET,
				SimEvent.BOARDS, SimEvent.GLASS, SimEvent.PUCK_LOST, SimEvent.POKE, SimEvent.STICK_LIFT]:
			cleared_by = NOBODY


## It left the rink. Straight over the glass from his own zone is a penalty if the referee
## is strict, as in Sim. Everything else is only a faceoff.
func puck_out(sim: MatchSim) -> void:
	_watch_clears(sim)
	var spot: Vector2 = sim.puck.flat_pos()
	var bench: bool = sim.rink.at_bench(spot)
	if sim.solo != null:
		sim._end_solo(false)
		return
	if not bench and cleared_by != NOBODY and sim.config.periods > 0 and sim.config.glass_penalty:
		var by: SkaterState = sim.skaters[cleared_by]
		delayed.append(Penalty.new(by.id, by.team, "delay_of_game", length_of(sim, false), false))
		spot = Vector2(signf(spot.x) * 0.1, -MatchSim.attack_dir(by.team) * sim.rink.goal_line_z())
	sim.blow(sim.tuning.out_pause, sim.rink.nearest_dot(spot), "over_bench" if bench else "over_glass")


## Once a tick while the puck is in play.
func step(sim: MatchSim) -> void:
	_watch_clears(sim)
	if sim.config.offside:
		_watch_lines(sim)
	if sim.config.icing and sim.phase == MatchSim.Phase.PLAY:
		_watch_icing(sim)
	if sim.phase != MatchSim.Phase.PLAY:
		return
	for team: int in 2:
		var serving: Array[Penalty] = running(sim, team)
		for p: Penalty in serving:
			p.left -= MatchSim.DT
			if p.left <= 0.0:
				penalties.erase(p)
		var boxed: Array[SkaterState] = []
		for s: SkaterState in sim.skaters:
			if s.team == team and s.place == SkaterState.Place.BOX:
				boxed.append(s)
				s.stamina = minf(s.stamina + MatchSim.DT / sim.tuning.stamina_refill_seconds, 1.0)
		var now: Array[Penalty] = running(sim, team)
		if boxed.size() > now.size():
			_let_out(sim, boxed)
		elif serving.size() > 0:
			_trade_places(sim, boxed, now)
	if delayed.is_empty():
		return
	var both: bool = false
	for p: Penalty in delayed:
		both = both or p.team != delayed[0].team
	if both or sim.team_with_puck() == delayed[0].team:
		var side: float = signf(sim.puck.pos.x) if absf(sim.puck.pos.x) > 0.05 else 1.0
		var spot := Vector2(side * 0.1, -MatchSim.attack_dir(delayed[0].team) * sim.rink.goal_line_z())
		sim.blow(sim.tuning.penalty_pause, sim.rink.nearest_dot(spot), "penalty")


## In a pile-up his time is up, but the next man's starts: they trade places, and he is
## not stuck in there until a whistle. Not while the next man has the puck.
func _trade_places(sim: MatchSim, boxed: Array[SkaterState], now: Array[Penalty]) -> void:
	for done: SkaterState in boxed:
		if _owes(done.id):
			continue
		for p: Penalty in now:
			var next: SkaterState = sim.skaters[p.skater]
			if next.place == SkaterState.Place.ICE and sim.puck.carrier != next.id and sim.puck.pass_target != next.id:
				_sit_down(sim, next, boxed.find(done))
				_let_out(sim, [done])
				return


## Whoever has done his time first.
func _let_out(sim: MatchSim, boxed: Array[SkaterState]) -> void:
	var out: SkaterState = boxed[0]
	for s: SkaterState in boxed:
		if not _owes(s.id):
			out = s
	out.place = SkaterState.Place.ICE
	out.stand_ready(PI)
	out.pos = Vector2(sim.rink.box_x(-sim.tuning.skater_radius - 0.3), box_spot(sim, out.team).y)
	sim.count_players()
	sim.emit(SimEvent.PENALTY_OVER, sim.on_ice(out.pos), out.id, 0.0, "", out.team)


func _owes(id: int) -> bool:
	for p: Penalty in penalties:
		if p.skater == id:
			return true
	return false


## Every stop: what was seen is now given.
func on_stop(sim: MatchSim) -> void:
	icing = NOBODY
	_dumped = NOBODY
	cleared_by = NOBODY
	offside = [false, false]
	_fresh = true
	for p: Penalty in delayed:
		GoaliePull.hand_over(sim, p)
		if p.free_shot:
			sim.emit(SimEvent.PENALTY, sim.on_ice(sim.skaters[p.skater].pos), p.skater, 0.0, p.kind, p.team, shot_for)
			continue
		penalties.append(p)
		sim.emit(SimEvent.PENALTY, sim.on_ice(sim.skaters[p.skater].pos), p.skater, p.length, p.kind, p.team)
	delayed.clear()


## A goal against wipes out a minor that was about to be given, or ends the one
## with the least left if they were short-handed.
func on_goal(sim: MatchSim, team: int) -> void:
	var other: int = 1 - team
	var short: bool = sim.count_of(other) < sim.count_of(team)
	shot_for = NOBODY
	if short:
		var least: Penalty = null
		for p: Penalty in running(sim, other):
			if not p.major and (least == null or p.left < least.left):
				least = p
		if least != null:
			penalties.erase(least)
			return
	for p: Penalty in delayed:
		if p.team == other and not p.major:
			delayed.erase(p)
			return


## The ones whose clocks are going: one per man, and never more than the team
## can be short.
func running(sim: MatchSim, team: int) -> Array[Penalty]:
	var found: Array[Penalty] = []
	var most: int = maxi(sim.roster_of(team) - sim.config.min_skaters, 0)
	var men: Array[int] = []
	for p: Penalty in penalties:
		if p.team == team and p.skater not in men and found.size() < most:
			found.append(p)
			men.append(p.skater)
	return found


## How many each team may have on the ice. When a team would drop below the
## least allowed, the other gets extra men instead.
func manpower(sim: MatchSim) -> Array[int]:
	var men: Array[int] = [0, 0]
	var short: Array[int] = [running(sim, 0).size(), running(sim, 1).size()]
	for team: int in 2:
		var full: int = sim.roster_of(team)
		if sim.is_overtime() and sim.config.overtime_skaters > 0:
			full = mini(full, sim.config.overtime_skaters)
		men[team] = full - short[team]
	var missing: int = maxi(sim.config.min_skaters - mini(men[0], men[1]), 0)
	for team: int in 2:
		men[team] = mini(men[team] + missing, sim.roster_of(team) - short[team])
	return men


## Sends everyone where he belongs for the next faceoff.
func line_up(sim: MatchSim) -> void:
	if sim.config.periods == 0:
		return
	var men: Array[int] = manpower(sim)
	for team: int in 2:
		var boxed: Array[int] = []
		for p: Penalty in running(sim, team):
			boxed.append(p.skater)
		var out: int = 0
		for s: SkaterState in _in_order(sim, team):
			if s.id in boxed:
				_sit_down(sim, s, boxed.find(s.id))
			elif out < men[team]:
				s.place = SkaterState.Place.ICE
				out += 1
			else:
				s.place = SkaterState.Place.BENCH
				s.stand_ready(0.0)
				s.pos = Vector2(sim.rink.bench_x(sim.rink.box_outside), box_spot(sim, team).y)
	sim.count_players()


static func _sit_down(sim: MatchSim, s: SkaterState, seat: int) -> void:
	s.place = SkaterState.Place.BOX
	s.stand_ready(PI)
	s.pos = box_spot(sim, s.team) + Vector2(0.0, 0.9 * seat * -MatchSim.attack_dir(s.team))


## The team's men, the ones who stay on longest first.
static func _in_order(sim: MatchSim, team: int) -> Array[SkaterState]:
	var men: Array[SkaterState] = []
	for s: SkaterState in sim.skaters:
		if s.team == team and s.id not in sim.extras:
			men.append(s)
	if sim.config.short_order.size() != men.size():
		return men
	var sorted: Array[SkaterState] = []
	for spot: int in sim.config.short_order:
		sorted.append(men[spot])
	return sorted


## The seat in the box, across from the team's own bench.
static func box_spot(sim: MatchSim, team: int) -> Vector2:
	return Vector2(sim.rink.box_x(sim.rink.box_outside), -MatchSim.attack_dir(team) * sim.rink.box_from_centre)
