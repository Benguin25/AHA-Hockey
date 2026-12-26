class_name Snapshot
extends RefCounted
## Everything about one tick of the match that the friend's game needs.

const SKATER_TIMERS: Array[StringName] = [
	&"windup", &"pickup_wait", &"pass_charge", &"early_shot", &"early_pass", &"deke_left", &"deke_wait",
	&"check_left", &"check_wait", &"poke_left", &"poke_wait", &"lift_wait", &"lifted_left", &"stun_left",
	&"steady_left", &"stamina", &"fumble_left"]
const SKATER_FLAGS: Array[StringName] = [
	&"winded", &"sprinting", &"stopping", &"shoot_was_down", &"pass_was_down", &"defending", &"backskating",
	&"saucer_was_down", &"deke_was_down", &"protecting", &"one_timer_ready", &"poke_used", &"down",
	&"toe_was_down", &"spin_was_down"]

var tick: int = 0
## Number of the friend's newest input that this already includes.
var used_input: int = 0
## Last tick on which players or puck were placed somewhere instead of moving.
var placed_tick: int = 0
var phase: MatchSim.Phase = MatchSim.Phase.FACEOFF
var period: int = 1
var held_by: int = -1
var score: Array[int] = [0, 0]
var clock: float = 0.0
var dead_timer: float = 0.0
var faceoff_timer: float = 0.0
var faceoff_spot := Vector2.ZERO
## Which skater the host and the friend are playing.
var seats: Array[int] = [0, 0]
var puck := PuckState.new()
var skaters: Array[SkaterState] = []
var goalies: Array[GoalieState] = []


static func write(p: Packet, sim: MatchSim, seat_ids: Array[int], used: int, placed: int) -> void:
	p.put_u32(sim.tick_count)
	p.put_u32(used)
	p.put_u32(placed)
	p.put_u8(sim.phase)
	p.put_u8(sim.period)
	p.put_i8(sim.held_by)
	p.put_u8(sim.score[0])
	p.put_u8(sim.score[1])
	p.put_float(sim.clock)
	p.put_half(sim.dead_timer)
	p.put_half(sim.faceoff_timer)
	p.put_flat(sim.faceoff_spot)
	p.put_i8(seat_ids[0])
	p.put_i8(seat_ids[1])
	for axis: int in 3:
		p.put_pos(sim.puck.pos[axis])
	for axis: int in 3:
		p.put_vel(sim.puck.vel[axis])
	for id: int in [sim.puck.carrier, sim.puck.last_touch, sim.puck.pass_from, sim.puck.pass_target]:
		p.put_i8(id)
	for s: SkaterState in sim.skaters:
		_write_skater(p, s)
	for g: GoalieState in sim.goalies:
		p.put_flat(g.pos)
		p.put_vel(g.vel.x)
		p.put_vel(g.vel.y)
		p.put_angle(g.facing)
		p.put_half(g.drop)
		p.put_half(g.cover_clock)
		p.put_flat(g.hands[0])
		p.put_flat(g.hands[1])


static func _write_skater(p: Packet, s: SkaterState) -> void:
	p.put_flat(s.pos)
	p.put_vel(s.vel.x)
	p.put_vel(s.vel.y)
	p.put_angle(s.facing)
	p.put_angle(s.stick_angle)
	p.put_angle(s.threat_angle)
	var flags: int = int(s.deke_side > 0.0) << SKATER_FLAGS.size()
	for i: int in SKATER_FLAGS.size():
		flags |= int(bool(s.get(SKATER_FLAGS[i]))) << i
	flags |= s.deke_kind << (SKATER_FLAGS.size() + 1)
	p.put_u32(flags)
	# Most timers are at zero, so only the running ones are sent.
	var running: int = 0
	for i: int in SKATER_TIMERS.size():
		running |= int(float(s.get(SKATER_TIMERS[i])) != 0.0) << i
	p.put_u32(running)
	for i: int in SKATER_TIMERS.size():
		if running >> i & 1:
			p.put_half(s.get(SKATER_TIMERS[i]))


## Null if the message is broken. Everything comes out turned to our side.
static func read(p: Packet, side: Side, tuning: SimTuning) -> Snapshot:
	var n := Snapshot.new()
	n.tick = p.get_u32()
	n.used_input = p.get_u32()
	n.placed_tick = p.get_u32()
	var raw_phase: int = p.get_u8()
	n.period = p.get_u8()
	n.held_by = side.team(p.get_i8())
	var goals: Array[int] = [p.get_u8(), p.get_u8()]
	n.score = [goals[side.team(0)], goals[side.team(1)]]
	n.clock = p.get_float()
	n.dead_timer = p.get_half()
	n.faceoff_timer = p.get_half()
	n.faceoff_spot = side.flat(p.get_flat())
	var ids: Array[int] = []
	for i: int in 2:
		ids.append(p.get_i8())
	var at := Vector3.ZERO
	for axis: int in 3:
		at[axis] = p.get_pos()
	var speed := Vector3.ZERO
	for axis: int in 3:
		speed[axis] = p.get_vel()
	for i: int in 4:
		ids.append(p.get_i8())
	n.skaters.resize(side.count())
	for i: int in side.count():
		var s: SkaterState = _read_skater(p, side)
		s.id = side.skater(i)
		s.team = side.team(0 if i < side.sizes[0] else 1)
		n.skaters[s.id] = s
	n.goalies.resize(2)
	for i: int in 2:
		var g := GoalieState.new()
		g.team = side.team(i)
		g.end = -MatchSim.attack_dir(g.team)
		g.pos = side.flat(p.get_flat())
		var across: float = p.get_vel()
		g.vel = side.flat(Vector2(across, p.get_vel()))
		g.facing = side.angle(p.get_angle())
		g.drop = clampf(p.get_half(), 0.0, 1.0)
		g.cover_clock = p.get_half()
		g.hands[0] = p.get_flat()
		g.hands[1] = p.get_flat()
		GoalieBrain.place_parts(g, tuning)
		n.goalies[g.team] = g
	for id: int in ids:
		if id < -1 or id >= side.count():
			p.bad = true
	if p.bad or raw_phase >= MatchSim.Phase.size() or n.held_by < -1 or n.held_by > 1 or n.period < 1:
		return null
	n.phase = raw_phase as MatchSim.Phase
	n.seats = [side.skater(ids[0]), side.skater(ids[1])]
	n.puck.pos = side.place(at)
	n.puck.vel = side.place(speed)
	n.puck.carrier = side.skater(ids[2])
	n.puck.last_touch = side.skater(ids[3])
	n.puck.pass_from = side.skater(ids[4])
	n.puck.pass_target = side.skater(ids[5])
	return n


static func _read_skater(p: Packet, side: Side) -> SkaterState:
	var s := SkaterState.new()
	s.pos = side.flat(p.get_flat())
	var across: float = p.get_vel()
	s.vel = side.flat(Vector2(across, p.get_vel()))
	s.facing = side.angle(p.get_angle())
	s.stick_angle = p.get_angle()
	s.threat_angle = side.angle(p.get_angle())
	var flags: int = p.get_u32()
	for i: int in SKATER_FLAGS.size():
		s.set(SKATER_FLAGS[i], flags >> i & 1 != 0)
	s.deke_side = 1.0 if flags >> SKATER_FLAGS.size() & 1 else -1.0
	s.deke_kind = mini(flags >> (SKATER_FLAGS.size() + 1) & 3, Dekes.Kind.size() - 1)
	var running: int = p.get_u32()
	s.stamina = 0.0
	for i: int in SKATER_TIMERS.size():
		if running >> i & 1:
			s.set(SKATER_TIMERS[i], p.get_half())
	return s


## Puts the match exactly as it was at this tick.
func load_into(sim: MatchSim) -> void:
	sim.tick_count = tick
	sim.phase = phase
	sim.period = period
	sim.held_by = held_by
	sim.score = score.duplicate()
	sim.clock = clock
	sim.dead_timer = dead_timer
	sim.faceoff_timer = faceoff_timer
	sim.faceoff_spot = faceoff_spot
	sim.puck.copy_from(puck)
	# Answers it worked out for this tick before may be wrong now.
	sim.meet_tick.fill(-1)
	for i: int in skaters.size():
		sim.skaters[i].copy_from(skaters[i])
	for i: int in goalies.size():
		sim.goalies[i].copy_from(goalies[i])
		sim.goalies[i].cover_clock = goalies[i].cover_clock
		GoalieBrain.place_parts(sim.goalies[i], sim.tuning)


## The same, some way from this tick towards a later one.
func blend_into(sim: MatchSim, next: Snapshot, amount: float) -> void:
	load_into(sim)
	sim.clock = lerpf(clock, next.clock, amount) if period == next.period else clock
	sim.puck.pos = puck.pos.lerp(next.puck.pos, amount)
	sim.puck.vel = puck.vel.lerp(next.puck.vel, amount)
	for i: int in skaters.size():
		var s: SkaterState = sim.skaters[i]
		var to: SkaterState = next.skaters[i]
		s.pos = s.pos.lerp(to.pos, amount)
		s.vel = s.vel.lerp(to.vel, amount)
		s.facing = lerp_angle(s.facing, to.facing, amount)
		s.stick_angle = lerpf(s.stick_angle, to.stick_angle, amount)
	for i: int in goalies.size():
		var g: GoalieState = sim.goalies[i]
		var to: GoalieState = next.goalies[i]
		g.pos = g.pos.lerp(to.pos, amount)
		g.vel = g.vel.lerp(to.vel, amount)
		g.facing = lerp_angle(g.facing, to.facing, amount)
		g.drop = lerpf(g.drop, to.drop, amount)
		for k: int in 2:
			g.hands[k] = g.hands[k].lerp(to.hands[k], amount)
		GoalieBrain.place_parts(g, sim.tuning)
