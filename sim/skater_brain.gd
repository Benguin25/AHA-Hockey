class_name SkaterBrain
extends RefCounted
## Plays one skater: turns the job from the TeamPlan into a SkaterInput, the
## same struct a human fills in, with the same buttons.

enum Act { SKATE, SHOOT, PASS }

const HEADINGS: int = 12
## Corners and sides of the net he picks from: share of half width, share of height.
const TARGETS: Array[Vector2] = [
	Vector2(-0.8, 0.8), Vector2(0.8, 0.8), Vector2(-0.82, 0.1), Vector2(0.82, 0.1),
	Vector2(-0.8, 0.45), Vector2(0.8, 0.45)]

var _act: Act = Act.SKATE
## Seconds until the next decision, and left holding the current button.
var _think_wait: float = 0.0
var _hold: float = 0.0
var _aim := Vector3.ZERO
var _heading := Vector2.ZERO
var _had_puck: bool = false
var _carry_time: float = 0.0
var _pass_seen: int = PuckState.NOBODY
var _will_one_time: bool = false
var _draw_at: float = 0.0
## Whose puck he is watching, for how long, and how long he has been going at him.
var _watching: int = PuckState.NOBODY
var _watched: float = 0.0
var _draw_ready: bool = false
## Whose shot he made up his mind about, and what he decided.
var _facing_shot: int = PuckState.NOBODY
var _will_block: bool = false


func think(sim: MatchSim, s: SkaterState) -> SkaterInput:
	var input := SkaterInput.new()
	var plan: TeamPlan = sim.plans[s.team]
	var net: Vector2 = _their_net(sim, s)
	input.aim = Vector3(net.x, 0.0, net.y)
	if sim.phase == MatchSim.Phase.FACEOFF:
		_take_faceoff(input, sim, s)
		return input
	_draw_ready = false
	if sim.fight != null and sim.phase != MatchSim.Phase.PLAY and sim.fight.side_of(s.id) >= 0:
		_had_puck = false
		return sim.fight.think(sim, s)
	if sim.phase != MatchSim.Phase.PLAY:
		_had_puck = false
		if sim.phase == MatchSim.Phase.DEAD and sim.glass_out:
			# Off to the bench, so they can put the glass in.
			_go(input, sim, s, sim.bench_spot(s))
		return input
	if sim.puck.carrier == s.id:
		_carry(input, sim, s)
		return input
	_had_puck = false
	if sim.shifts != null and (s.wants_off or sim.shifts.is_leaving(s.id)):
		var gate: Vector2 = sim.bench_spot(s)
		_go(input, sim, s, gate)
		input.sprint = s.pos.distance_to(gate) > sim.ai.sprint_distance * 0.5
		return input
	if s.stickless:
		_go(input, sim, s, LostStick.nearest(sim, s))
		input.sprint = s.stamina > sim.ai.sprint_stamina
		return input
	if _block_shot(input, sim, s, plan):
		return input
	match plan.jobs.get(s.id, TeamPlan.Job.NONE):
		TeamPlan.Job.CHASE:
			_go_to_puck(input, sim, s)
		TeamPlan.Job.RECEIVE:
			_go_to_puck(input, sim, s)
			_maybe_one_time(input, sim, s)
		TeamPlan.Job.SUPPORT, TeamPlan.Job.SAFETY:
			_go(input, sim, s, plan.spots.get(s.id, s.pos))
		TeamPlan.Job.PRESSURE:
			_pressure(input, sim, s)
		TeamPlan.Job.MARK:
			_mark(input, sim, s, sim.skaters[plan.marks.get(s.id, 0)])
		TeamPlan.Job.GUARD:
			_guard(input, sim, s)
	if sim.puck.pass_from == PuckState.NOBODY:
		_pass_seen = PuckState.NOBODY
		_will_one_time = false
	return input


static func _their_net(sim: MatchSim, s: SkaterState) -> Vector2:
	return Vector2(0.0, sim.rink.goal_line_z() * MatchSim.attack_dir(s.team))


static func _own_net(sim: MatchSim, s: SkaterState) -> Vector2:
	return -_their_net(sim, s)


# --- Faceoffs -------------------------------------------------------------

func _take_faceoff(input: SkaterInput, sim: MatchSim, s: SkaterState) -> void:
	if sim.centre_of(s.team) != s:
		return
	if not _draw_ready:
		_draw_ready = true
		_draw_at = maxf(sim.levels[s.team].faceoff_reaction + sim.rng.randfn(0.0, 0.05), 0.02)
	input.shoot = -sim.faceoff_timer >= _draw_at


# --- With the puck ----------------------------------------------------------

func _carry(input: SkaterInput, sim: MatchSim, s: SkaterState) -> void:
	var level: AiLevel = sim.levels[s.team]
	if not _had_puck:
		_had_puck = true
		_carry_time = 0.0
		_act = Act.SKATE
		_heading = s.facing_dir()
		_think_wait = level.think_time * 0.5
	_carry_time += MatchSim.DT
	_hold = maxf(_hold - MatchSim.DT, 0.0)
	_think_wait -= MatchSim.DT
	if _act == Act.SKATE and _carry_time > sim.ai.call_answer_time and _answer_call(sim, s):
		_think_wait = level.think_time
	elif _act == Act.SKATE and _think_wait <= 0.0:
		_think_wait = level.think_time
		_decide(sim, s)

	input.move = _heading
	input.aim = _aim
	match _act:
		Act.SHOOT:
			input.shoot = _hold > 0.0
			_act = Act.SKATE if _hold == 0.0 and s.windup == 0.0 else Act.SHOOT
		Act.PASS:
			input.pass_puck = _hold > 0.0
			_act = Act.SKATE if _hold == 0.0 and s.pass_charge == 0.0 else Act.PASS
		Act.SKATE:
			var foe: SkaterState = IceSense.nearest_opponent(sim, s.pos, s.team)
			var ahead: Vector2 = s.pos + _heading * 3.0
			input.aim = Vector3(ahead.x, 0.0, ahead.y)
			var gap: float = foe.pos.distance_to(s.pos) if foe != null else INF
			input.sprint = s.stamina > sim.ai.sprint_stamina and gap > 1.5
			if gap < sim.ai.protect_distance:
				var in_front: bool = (foe.pos - s.pos).dot(s.facing_dir()) > 0.0
				if in_front and sim.rng.randf() < level.deke_rate * MatchSim.DT:
					# Up close he spins off him or drags it in. With room he just dekes.
					var pick: float = sim.rng.randf()
					input.spin = gap < sim.ai.protect_distance * 0.6 and pick < 0.3
					input.toe_drag = not input.spin and pick > 0.75
					input.one_hand = not input.spin and pick > 0.55 and not input.toe_drag
					input.deke = not input.spin and not input.toe_drag and not input.one_hand
				input.protect = not in_front


## Compares shooting, each pass and carrying on, and picks the best.
func _decide(sim: MatchSim, s: SkaterState) -> void:
	var level: AiLevel = sim.levels[s.team]
	var ai: AiTuning = sim.ai
	var carry: float = _best_heading(sim, s)
	var shot: float = IceSense.chance(sim, s.pos, s.team)
	var best: float = carry + sim.rng.randfn(0.0, level.judgement_error)
	var choice: Act = Act.SKATE
	var receiver: SkaterState = null
	if _carry_time > ai.settle_time:
		for mate: SkaterState in sim.active:
			if mate.team != s.team or mate.id == s.id or mate.stun_left > 0.0:
				continue
			if sim.config.offside and Referee.is_over_line(sim, mate) and not Referee.puck_is_in(sim, s.team):
				continue
			var value: float = _pass_value(sim, s, mate) + sim.rng.randfn(0.0, level.judgement_error)
			if mate.wants_puck > 0.0:
				value += ai.call_worth * (sim.shifts.trusted.get(Vector2i(mate.team, mate.man), 1.0) if sim.shifts != null else 1.0)
			if value > best:
				best = value
				choice = Act.PASS
				receiver = mate
	var shot_value: float = shot * ai.shot_eagerness + _place_value(sim, s.pos, s.team) * ai.shot_keeps
	if shot > ai.shot_threshold and shot_value + sim.rng.randfn(0.0, level.judgement_error) > best:
		choice = Act.SHOOT
	_act = choice
	if choice == Act.SHOOT:
		_aim = _pick_target(sim, s)
		var far: bool = s.pos.distance_to(_their_net(sim, s)) > ai.slap_distance
		var free: bool = IceSense.opponent_gap(sim, s.pos, s.team) > ai.slap_room
		_hold = ai.slap_hold if far and free else 0.06
	elif choice == Act.PASS:
		_aim = Vector3(receiver.pos.x, 0.0, receiver.pos.y)
		_hold = clampf(receiver.pos.distance_to(s.pos) / ai.longest_pass, 0.05, 1.0) * sim.tuning.pass_full_time


## Somebody shouts for it: he gets it at once if the way is clear, and otherwise as soon as
## it is, for as long as the shout is remembered. True if it is going.
func _answer_call(sim: MatchSim, s: SkaterState) -> bool:
	for mate: SkaterState in sim.active:
		if mate.team != s.team or mate.id == s.id or mate.wants_puck <= 0.0 or mate.stun_left > 0.0 or mate.stickless:
			continue
		if sim.config.offside and Referee.is_over_line(sim, mate) and not Referee.puck_is_in(sim, s.team):
			continue
		var from: Vector2 = sim.puck.flat_pos()
		var speed: float = sim.tuning.pass_speed_max
		var to: Vector2 = Passing.lead(from, mate, speed, sim)
		var clear: bool = IceSense.lane_room(sim, from, to, speed, s.team) > sim.ai.call_lane_room
		if not clear or sim.rink.net_between(from, to) or from.distance_to(to) > sim.ai.longest_pass * 1.4:
			continue
		_act = Act.PASS
		_aim = Vector3(mate.pos.x, 0.0, mate.pos.y)
		_hold = clampf(mate.pos.distance_to(s.pos) / sim.ai.longest_pass, 0.05, 1.0) * sim.tuning.pass_full_time
		mate.wants_puck = 0.0
		return true
	return false


func _pass_value(sim: MatchSim, s: SkaterState, mate: SkaterState) -> float:
	var ai: AiTuning = sim.ai
	var from: Vector2 = sim.puck.flat_pos()
	var speed: float = sim.tuning.pass_speed_max
	var to: Vector2 = Passing.lead(from, mate, speed, sim)
	var length: float = from.distance_to(to)
	if length < 3.0 or length > ai.longest_pass * 1.4:
		return -INF
	# An opponent nearer to the cursor line than the target would steal the assist.
	if Passing.pick_receiver(sim, s, Vector3(mate.pos.x, 0.0, mate.pos.y)) != mate:
		return -INF
	var arrives: float = clampf(0.55 + IceSense.lane_room(sim, from, to, speed, s.team) * 0.3, 0.05, 0.95)
	arrives *= clampf(IceSense.opponent_gap(sim, to, s.team) / 1.5, 0.3, 1.0)
	var net: Vector2 = _their_net(sim, s)
	var across: float = absf((from - net).angle_to(to - net))
	var worth: float = IceSense.chance(sim, to, s.team) + _place_value(sim, to, s.team)
	if IceSense.shot_view(sim, to, s.team) > 0.12:
		worth += ai.one_timer_value * clampf(across, 0.0, 1.0) * minf(IceSense.shot_view(sim, to, s.team) * 4.0, 1.0)
	return arrives * worth - (1.0 - arrives) * ai.turnover_cost


## How good it is just to have the puck somewhere: the slot is best.
static func _place_value(sim: MatchSim, at: Vector2, team: int) -> float:
	var slot := Vector2(0.0, (sim.rink.goal_line_z() - sim.ai.slot_distance) * MatchSim.attack_dir(team))
	return sim.ai.slot_pull * (1.0 - at.distance_to(slot) / sim.rink.length)


## Tries a ring of directions and keeps the best. Returns how good it is.
func _best_heading(sim: MatchSim, s: SkaterState) -> float:
	var ai: AiTuning = sim.ai
	var best: float = -INF
	var travel: Vector2 = s.vel.normalized() if s.vel.length() > 1.0 else s.facing_dir()
	var line: float = INF
	if sim.config.offside and not Referee.puck_is_in(sim, s.team) and Referee.someone_ahead(sim, s.team):
		line = sim.rink.blue_line_z() - ai.line_gap
	for i: int in HEADINGS:
		var way: Vector2 = Vector2.from_angle(TAU * i / HEADINGS)
		var start: Vector2 = s.pos + s.vel * 0.15
		var at: Vector2 = start + way * ai.look_ahead
		if sim.rink.net_between(s.pos, at):
			# Not through the back of it, however good it is in front.
			continue
		var score: float = _place_value(sim, at, s.team) + IceSense.chance(sim, at, s.team) * 0.6
		if at.y * MatchSim.attack_dir(s.team) > line:
			# Wait for them to come back out.
			score -= ai.offside_cost
		var wall: float = sim.rink.boards_distance(at)
		if wall > -1.5:
			score -= ai.boards_cost * (wall + 1.5)
		# The net itself is in the way.
		if absf(at.x) < 2.0 and absf(at.y) > sim.rink.goal_line_z() - 1.5:
			score -= ai.danger_cost
		for foe: SkaterState in sim.active:
			if foe.team == s.team or foe.stun_left > 0.0:
				continue
			var foe_at: Vector2 = foe.pos + foe.vel * 0.25
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(foe_at, start, at)
			score -= ai.danger_cost * clampf(1.0 - near.distance_to(foe_at) / ai.danger_distance, 0.0, 1.0)
		score -= ai.turn_cost * (1.0 - way.dot(travel)) * 0.5
		if score > best:
			best = score
			_heading = way
	return best


## The part of the net furthest from the goalie, with a human-sized miss.
func _pick_target(sim: MatchSim, s: SkaterState) -> Vector3:
	var net: Vector2 = _their_net(sim, s)
	var from: Vector2 = sim.puck.flat_pos()
	var best := Vector2(0.8, 0.8)
	var best_room: float = -INF
	for spot: Vector2 in TARGETS:
		var room: float = sim.rng.randf_range(0.0, 0.25)
		if not sim.goalies.is_empty() and sim.goalies[1 - s.team].in_net():
			var g: GoalieState = sim.goalies[1 - s.team]
			var target := Vector2(spot.x * sim.rink.net_width * 0.5, net.y)
			room += Geometry2D.get_closest_point_to_segment(g.pos, from, target).distance_to(g.pos)
			# Up high beats a goalie who is down.
			room += 0.3 * g.drop * (spot.y - 0.3)
		if sim.ai.aim_past > 0.0:
			var at := Vector2(spot.x * sim.rink.net_width * 0.5, net.y)
			room -= sim.ai.aim_past * (1.0 - minf(IceSense.body_room(sim, from, at, s.id) / sim.tuning.skater_radius, 1.0))
		if room > best_room:
			best_room = room
			best = spot
	var miss: float = sim.levels[s.team].shot_aim_error * sim.tuning.computer_miss
	return Vector3(best.x * sim.rink.net_width * 0.5 + sim.rng.randfn(0.0, miss),
		maxf(best.y * sim.rink.net_height + sim.rng.randfn(0.0, miss * 0.6), 0.0), net.y)


# --- Without the puck -------------------------------------------------------

## Nobody goes over the blue line before the puck, and if somebody did, they all
## come back out before touching it.
static func _onside(sim: MatchSim, s: SkaterState, at: Vector2) -> Vector2:
	if not sim.config.offside or (Referee.puck_is_in(sim, s.team) and not sim.ref.offside[s.team]):
		return at
	var dir: float = MatchSim.attack_dir(s.team)
	# The faster he is going, the sooner he has to turn off.
	var room: float = sim.ai.line_gap + maxf(s.vel.y * dir, 0.0) * sim.ai.line_brake
	return Vector2(at.x, minf(at.y * dir, sim.rink.blue_line_z() - room) * dir)


func _go_to_puck(input: SkaterInput, sim: MatchSim, s: SkaterState) -> void:
	var meet: Vector3 = IceSense.meet_puck(sim, s)
	var at: Vector2 = _onside(sim, s, Vector2(meet.x, meet.z))
	# Skate through it, not up to it, unless it is close.
	var away: Vector2 = IceSense.route(sim, s.pos, at) - s.pos
	input.move = away.normalized() if away.length() > 0.3 else away
	input.sprint = away.length() > sim.ai.sprint_distance * 0.5 and s.stamina > sim.ai.sprint_stamina


## Decides once per pass whether to hit it first time, and holds the button.
func _maybe_one_time(input: SkaterInput, sim: MatchSim, s: SkaterState) -> void:
	if _pass_seen != sim.puck.pass_from:
		_pass_seen = sim.puck.pass_from
		_will_one_time = (sim.rng.randf() < sim.levels[s.team].one_timer_chance
			and IceSense.chance(sim, s.pos, s.team) > sim.ai.shot_threshold)
		_aim = _pick_target(sim, s)
	input.shoot = _will_one_time
	if _will_one_time:
		input.aim = _aim


## Skates to a spot and eases off on the way in.
func _go(input: SkaterInput, sim: MatchSim, s: SkaterState, where: Vector2) -> void:
	var spot: Vector2 = _onside(sim, s, where)
	var away: Vector2 = IceSense.route(sim, s.pos, spot) - s.pos - s.vel * 0.3
	input.move = (away / sim.ai.arrive_distance).limit_length(1.0)
	input.sprint = away.length() > sim.ai.sprint_distance and s.stamina > sim.ai.sprint_stamina


## Gets between the carrier and the net, then takes the puck or the body.
func _pressure(input: SkaterInput, sim: MatchSim, s: SkaterState) -> void:
	var level: AiLevel = sim.levels[s.team]
	var ai: AiTuning = sim.ai
	var puck: Vector2 = sim.puck.flat_pos()
	if sim.held_by >= 0:
		# Their goalie has it: close enough to bother him, not on top of him.
		_go(input, sim, s, puck.move_toward(Vector2.ZERO, ai.forecheck_gap))
		input.aim = Vector3(puck.x, 0.0, puck.y)
		return
	if sim.puck.carrier == PuckState.NOBODY:
		_go_to_puck(input, sim, s)
		return
	var foe: SkaterState = sim.skaters[sim.puck.carrier]
	var gap: float = foe.pos.distance_to(s.pos)
	var ahead: Vector2 = foe.pos + foe.vel * clampf(gap / sim.tuning.sprint_speed, 0.0, 0.8)
	var net: Vector2 = _own_net(sim, s)
	var goal_side: bool = s.pos.distance_to(net) < foe.pos.distance_to(net)
	var target: Vector2 = ahead
	if _watching != foe.id:
		_watching = foe.id
		_watched = 0.0
	_watched += MatchSim.DT
	if _watched > level.patience + ai.attack_time:
		_watched = 0.0
	# Give him room to look up, then go for it, then back off and start again.
	var waiting: bool = _watched < level.patience and goal_side
	if waiting:
		var close: float = clampf(foe.pos.distance_to(net) / sim.rink.goal_line_z(), 0.0, 1.0)
		target = ahead.move_toward(net, lerpf(ai.contain_near, ai.contain_far, close))
	elif gap > ai.engage_distance or not goal_side:
		target = ahead.move_toward(net, ai.pressure_gap * level.cover_gap)
	input.aim = Vector3(puck.x, 0.0, puck.y)
	input.move = (IceSense.route(sim, s.pos, target) - s.pos).limit_length(1.0)
	input.sprint = gap > (ai.engage_distance + 1.0 if waiting else 2.5) and s.stamina > ai.sprint_stamina
	if foe.steady_left > 0.0 or s.stun_left > 0.0:
		return
	if gap < ai.check_distance and s.check_wait == 0.0 and (foe.pos - s.pos).dot(s.vel - foe.vel) > 0.0:
		# He knows what the referee thinks of a hit in the back.
		var dirty: bool = (foe.pos - s.pos).normalized().dot(foe.facing_dir()) > ai.dirty_hit_angle or s.run_up > sim.tuning.charge_time
		var care: float = ai.dirty_hit_share if dirty and sim.config.ref_strictness > 0.0 and sim.whistle == null else 1.0
		input.shoot = sim.rng.randf() < level.check_rate * care * MatchSim.DT
	if s.pos.distance_to(puck) < sim.tuning.stick_reach + sim.tuning.poke_reach and s.poke_wait == 0.0:
		input.deke = sim.rng.randf() < level.poke_rate * MatchSim.DT
	if gap < sim.tuning.lift_range and s.lift_wait == 0.0:
		input.saucer = sim.rng.randf() < level.lift_rate * MatchSim.DT


## Somebody is about to shoot and he is near the line of it: he gets in the way.
## One man at a time, or the goalie would see nothing.
func _block_shot(input: SkaterInput, sim: MatchSim, s: SkaterState, plan: TeamPlan) -> bool:
	var ai: AiTuning = sim.ai
	var job: TeamPlan.Job = plan.jobs.get(s.id, TeamPlan.Job.NONE)
	var shooter: SkaterState = sim.skaters[sim.puck.carrier] if sim.puck.carrier >= 0 else null
	if shooter == null or shooter.team == s.team or (job != TeamPlan.Job.MARK and job != TeamPlan.Job.GUARD):
		_facing_shot = PuckState.NOBODY
		return false
	var net: Vector2 = _own_net(sim, s)
	var puck: Vector2 = sim.puck.flat_pos()
	var near: Vector2 = Geometry2D.get_closest_point_to_segment(s.pos, puck, net)
	if puck.distance_to(net) > ai.block_zone or near.distance_to(s.pos) > ai.block_reach or IceSense.shot_view(sim, puck, 1 - s.team) <= 0.0 or near.distance_to(puck) < 0.5:
		return false
	if _facing_shot != shooter.id:
		_facing_shot = shooter.id
		_will_block = sim.rng.randf() < sim.levels[s.team].block_share
	if not _will_block or not shooter.windup > 0.0:
		return false
	for mate: SkaterState in sim.active:
		if mate.team == s.team and mate.id != s.id and mate.stun_left == 0.0:
			var other: Vector2 = Geometry2D.get_closest_point_to_segment(mate.pos, puck, net)
			if other.distance_to(mate.pos) < near.distance_to(s.pos) and other.distance_to(puck) > 0.5:
				return false
	var spot: Vector2 = puck.move_toward(net, clampf(near.distance_to(puck), ai.block_gap, maxf(puck.distance_to(net) - ai.block_gap, ai.block_gap)))
	input.move = ((spot - s.pos) * 3.0 - s.vel * 0.3).limit_length(1.0)
	input.aim = Vector3(puck.x, 0.0, puck.y)
	return true


## Stays between his man and the net, shaded towards the puck.
func _mark(input: SkaterInput, sim: MatchSim, s: SkaterState, foe: SkaterState) -> void:
	var ai: AiTuning = sim.ai
	var net: Vector2 = _own_net(sim, s)
	var puck: Vector2 = sim.puck.flat_pos()
	var man: Vector2 = foe.pos + foe.vel * 0.3
	var far: float = clampf(man.distance_to(net) / sim.rink.goal_line_z(), 0.0, 1.0)
	var gap: float = lerpf(ai.mark_near, ai.mark_far, far) * sim.levels[s.team].cover_gap
	var spot: Vector2 = man.move_toward(net, gap).move_toward(puck, ai.mark_shade)
	# Never get caught up the ice from the puck.
	var dir: float = MatchSim.attack_dir(s.team)
	spot.y = minf(spot.y * dir, maxf(puck.y * dir - 1.0, -sim.rink.goal_line_z() + 3.0)) * dir
	_go(input, sim, s, spot)
	input.aim = Vector3(puck.x, 0.0, puck.y)
	input.sprint = spot.distance_to(s.pos) > ai.mark_sprint_distance and s.stamina > ai.sprint_stamina
	# Tie up his stick when the pass is on its way to him.
	if sim.puck.pass_target == foe.id and s.lift_wait == 0.0 and foe.pos.distance_to(s.pos) < sim.tuning.lift_range:
		input.saucer = sim.rng.randf() < sim.levels[s.team].lift_rate * 4.0 * MatchSim.DT


## Stays between the puck and the net and gives ground as the rush comes.
func _guard(input: SkaterInput, sim: MatchSim, s: SkaterState) -> void:
	var ai: AiTuning = sim.ai
	var net: Vector2 = _own_net(sim, s)
	var puck: Vector2 = sim.puck.flat_pos() + Vector2(sim.puck.vel.x, sim.puck.vel.z) * 0.3
	var away: float = puck.distance_to(net)
	var spot: Vector2 = puck.move_toward(net, minf(away * ai.guard_share, ai.guard_gap_max))
	_go(input, sim, s, spot)
	input.aim = Vector3(puck.x, 0.0, puck.y)
	input.sprint = spot.distance_to(s.pos) > ai.mark_sprint_distance and s.stamina > ai.sprint_stamina
