class_name Snapshot
extends RefCounted
## Everything about one tick of the match that the friend's game needs.

const SKATER_TIMERS: Array[StringName] = [
	&"windup", &"pickup_wait", &"pass_charge", &"saucer_charge", &"early_shot", &"early_pass", &"deke_left", &"deke_wait",
	&"check_left", &"check_wait", &"check_hold", &"poke_left", &"poke_wait", &"lift_wait", &"lifted_left", &"stun_left",
	&"steady_left", &"stamina", &"fumble_left", &"gather_left", &"away_left", &"fired_left", &"flew",
	&"turn_speed", &"body_spin", &"push", &"swing", &"power_left"]
const FIGHT_TIMES: Array[StringName] = [&"health", &"breath", &"clock", &"length", &"power", &"held_left", &"hurt_left"]
const SKATER_FLAGS: Array[StringName] = [
	&"winded", &"sprinting", &"stopping", &"shoot_was_down", &"pass_was_down", &"defending", &"backskating",
	&"saucer_was_down", &"deke_was_down", &"protecting", &"one_timer_ready", &"poke_used", &"down",
	&"toe_was_down", &"spin_was_down", &"flying", &"hurt", &"left", &"stickless", &"one_hand_was_down", &"pull_was_down",
	&"power_was_down"]

const MOST_CALLS: int = 12
const MOST_SEATS: int = 8
## Where the number of the newest input stands in the message. It is all that differs
## from one friend to the next, so the rest is only written once.
const USED_AT: int = 4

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
## Which skater each person is playing, the host first. -1 for somebody who left.
var seats: Array[int] = []
var puck := PuckState.new()
var skaters: Array[SkaterState] = []
var goalies: Array[GoalieState] = []
var penalties: Array[Penalty] = []
var delayed: Array[Penalty] = []
var shot_for: int = -1
var solo: Solo
var shootout: Shootout
var fight: Fight
var star: int = -1
var celly: int = 0
var together: int = 0
var celly_clock: float = 0.0
## Null without powerups.
var powers: Powers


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
	p.put_u8(seat_ids.size())
	for id: int in seat_ids:
		p.put_i8(id)
	for axis: int in 3:
		p.put_pos(sim.puck.pos[axis])
	for axis: int in 3:
		p.put_vel(sim.puck.vel[axis])
	for id: int in [sim.puck.carrier, sim.puck.last_touch, sim.puck.pass_from, sim.puck.pass_target]:
		p.put_i8(id)
	p.put_i8(sim.puck.pass_team)
	p.put_u8(int(sim.puck.lobbed))
	for s: SkaterState in sim.skaters:
		_write_skater(p, s)
	for g: GoalieState in sim.goalies:
		p.put_flat(g.pos)
		p.put_vel(g.vel.x)
		p.put_vel(g.vel.y)
		p.put_angle(g.facing)
		p.put_half(g.drop)
		p.put_half(g.cover_clock)
		p.put_half(g.knocked_left)
		p.put_half(g.tiny_left)
		p.put_half(g.hold_clock)
		p.put_half(g.pass_charge)
		p.put_flat(g.hands[0])
		p.put_flat(g.hands[1])
		p.put_u8(int(g.out) | int(g.by_hand) << 2)
	_write_calls(p, sim)


## Who is in the box, what is about to be called, and a penalty shot or shootout.
static func _write_calls(p: Packet, sim: MatchSim) -> void:
	for list: Array[Penalty] in [sim.ref.penalties, sim.ref.delayed]:
		var count: int = mini(list.size(), MOST_CALLS)
		p.put_u8(count)
		for i: int in count:
			p.put_i8(list[i].skater)
			p.put_u8(maxi(Penalty.KINDS.find(list[i].kind), 0) | int(list[i].major) << 7)
			p.put_half(list[i].length)
			p.put_half(list[i].left)
	p.put_i8(sim.ref.shot_for)
	p.put_i8(sim.star)
	p.put_u8(sim.celly | sim.together << 4)
	p.put_half(sim.celly_clock)
	p.put_u8(int(sim.powers != null))
	if sim.powers != null:
		for team: int in 2:
			p.put_u8(roundi(sim.powers.meter[team] * 255.0))
			p.put_u8(sim.powers.ready[team])
	p.put_u8(int(sim.solo != null) | int(sim.shootout != null) << 1 | int(sim.fight != null) << 2)
	if sim.solo != null:
		p.put_i8(sim.solo.shooter)
		p.put_u8(int(sim.solo.shootout))
		for time: float in [sim.solo.wait, sim.solo.clock, sim.solo.loose]:
			p.put_half(time)
	if sim.shootout != null:
		p.put_u8(sim.shootout.rounds)
		p.put_u8(sim.shootout.first)
		for team: int in 2:
			var tries: PackedInt32Array = sim.shootout.tries[team]
			var bits: int = 0
			for i: int in mini(tries.size(), 31):
				bits |= tries[i] << i
			p.put_u8(mini(tries.size(), 31))
			p.put_u32(bits)
			var men: PackedInt32Array = sim.shootout.men[team]
			p.put_u8(mini(men.size(), 31))
			for i: int in mini(men.size(), 31):
				p.put_u8(men[i])
		p.put_half(sim.shootout.wait)
	if sim.fight != null:
		_write_fight(p, sim.fight)


static func _write_fight(p: Packet, f: Fight) -> void:
	p.put_u8(f.stage)
	p.put_half(f.clock)
	p.put_flat(f.spot)
	p.put_angle(f.angle)
	for m: Fight.Man in f.men:
		p.put_i8(m.id)
		p.put_u8(int(m.yes) | int(m.fresh) << 1 | int(m.landed) << 2 | int(m.act) << 3)
		for name: StringName in FIGHT_TIMES:
			p.put_half(m.get(name))


## Null if it is broken.
static func _read_fight(p: Packet, side: Side) -> Fight:
	var f := Fight.new(0, 0)
	var stage: int = p.get_u8()
	f.clock = p.get_half()
	f.spot = side.flat(p.get_flat())
	f.angle = side.angle(p.get_angle())
	for m: Fight.Man in f.men:
		var id: int = p.get_i8()
		var flags: int = p.get_u8()
		for name: StringName in FIGHT_TIMES:
			m.set(name, p.get_half())
		if id < 0 or id >= side.count() or flags >> 3 >= Fight.Act.size() or stage >= Fight.Stage.size():
			p.bad = true
			return null
		m.id = side.skater(id)
		m.yes = flags & 1 != 0
		m.fresh = flags & 2 != 0
		m.landed = flags & 4 != 0
		m.act = (flags >> 3) as Fight.Act
	f.stage = stage as Fight.Stage
	return f


static func _read_calls(p: Packet, side: Side, n: Snapshot) -> void:
	for list: Array[Penalty] in [n.penalties, n.delayed]:
		var count: int = p.get_u8()
		if count > MOST_CALLS:
			p.bad = true
			return
		for i: int in count:
			var id: int = p.get_i8()
			var kind: int = p.get_u8()
			var length: float = p.get_half()
			var left: float = p.get_half()
			if id < 0 or id >= side.count() or kind & 127 >= Penalty.KINDS.size():
				p.bad = true
				return
			var made := Penalty.new(side.skater(id), n.skaters[side.skater(id)].team, Penalty.KINDS[kind & 127], length, kind > 127)
			made.left = left
			list.append(made)
	n.shot_for = p.get_i8()
	n.star = p.get_i8()
	var danced: int = p.get_u8()
	n.celly = mini(danced & 15, Celly.COUNT)
	n.together = mini(danced >> 4, Celly.Together.BENCH)
	n.celly_clock = p.get_half()
	if p.get_u8() == 1:
		n.powers = Powers.new()
		for team: int in 2:
			n.powers.meter[side.team(team)] = p.get_u8() / 255.0
			n.powers.ready[side.team(team)] = mini(p.get_u8(), Powers.Kind.TINY)
	var what: int = p.get_u8()
	if n.shot_for < -1 or n.shot_for >= side.count() or n.star < -1 or n.star >= side.count():
		p.bad = true
		return
	n.shot_for = side.skater(n.shot_for)
	n.star = side.skater(n.star)
	if what & 1:
		var shooter: int = p.get_i8()
		n.solo = Solo.new(side.skater(shooter), p.get_u8() == 1, p.get_half())
		n.solo.clock = p.get_half()
		n.solo.loose = p.get_half()
		if shooter < 0 or shooter >= side.count():
			p.bad = true
	if what & 2:
		var rounds: int = p.get_u8()
		var first: int = p.get_u8()
		if first > 1:
			p.bad = true
			return
		n.shootout = Shootout.new(rounds, side.team(first))
		for team: int in 2:
			var count: int = p.get_u8()
			var bits: int = p.get_u32()
			for i: int in mini(count, 31):
				n.shootout.tries[side.team(team)].append(bits >> i & 1)
			count = p.get_u8()
			for i: int in mini(count, 31):
				n.shootout.men[side.team(team)].append(p.get_u8())
		n.shootout.wait = p.get_half()
	if what & 4:
		n.fight = _read_fight(p, side)


static func _write_skater(p: Packet, s: SkaterState) -> void:
	p.put_u8(s.man)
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
	flags |= int(s.place) << (SKATER_FLAGS.size() + 3)
	flags |= s.power << (SKATER_FLAGS.size() + 6)
	p.put_u32(flags)
	# Most timers are at zero, so only the running ones are sent.
	var running: int = 0
	for i: int in SKATER_TIMERS.size():
		running |= int(float(s.get(SKATER_TIMERS[i])) != 0.0) << i
	p.put_u32(running)
	for i: int in SKATER_TIMERS.size():
		if running >> i & 1:
			p.put_half(s.get(SKATER_TIMERS[i]))
	if s.stickless:
		p.put_flat(s.stick_at)
		p.put_angle(s.stick_turn)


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
	var people: int = p.get_u8()
	if people > MOST_SEATS:
		return null
	var ids: Array[int] = []
	for i: int in people:
		ids.append(p.get_i8())
	var at := Vector3.ZERO
	for axis: int in 3:
		at[axis] = p.get_pos()
	var speed := Vector3.ZERO
	for axis: int in 3:
		speed[axis] = p.get_vel()
	for i: int in 4:
		ids.append(p.get_i8())
	var passing: int = p.get_i8()
	n.puck.lobbed = p.get_u8() == 1
	n.skaters.resize(side.count())
	for i: int in side.count():
		var s: SkaterState = _read_skater(p, side)
		s.id = side.skater(i)
		s.team = side.team(side.host_team(i))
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
		g.knocked_left = p.get_half()
		g.tiny_left = p.get_half()
		g.hold_clock = p.get_half()
		g.pass_charge = p.get_half()
		g.hands[0] = p.get_flat()
		g.hands[1] = p.get_flat()
		var gone: int = p.get_u8()
		g.out = (gone & 3) as GoalieState.Out
		g.by_hand = gone & 4 != 0
		GoalieBrain.place_parts(g, tuning)
		n.goalies[g.team] = g
	_read_calls(p, side, n)
	for id: int in ids:
		if id < -1 or id >= side.count():
			p.bad = true
	if p.bad or raw_phase >= MatchSim.Phase.size() or n.held_by < -1 or n.held_by > 1 or passing < -1 or passing > 1 or n.period < 1:
		return null
	n.phase = raw_phase as MatchSim.Phase
	if n.phase == MatchSim.Phase.FIGHT and n.fight == null:
		return null
	for i: int in people:
		n.seats.append(side.skater(ids[i]))
	n.puck.pos = side.place(at)
	n.puck.vel = side.place(speed)
	n.puck.carrier = side.skater(ids[people])
	n.puck.last_touch = side.skater(ids[people + 1])
	n.puck.pass_from = side.skater(ids[people + 2])
	n.puck.pass_target = side.skater(ids[people + 3])
	n.puck.pass_team = side.team(passing)
	return n


static func _read_skater(p: Packet, side: Side) -> SkaterState:
	var s := SkaterState.new()
	s.man = p.get_u8()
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
	s.place = mini(flags >> (SKATER_FLAGS.size() + 3) & 7, SkaterState.Place.size() - 1) as SkaterState.Place
	s.power = mini(flags >> (SKATER_FLAGS.size() + 6) & 7, Powers.Kind.GIANT)
	var running: int = p.get_u32()
	s.stamina = 0.0
	for i: int in SKATER_TIMERS.size():
		if running >> i & 1:
			s.set(SKATER_TIMERS[i], p.get_half())
	if s.stickless:
		s.stick_at = side.flat(p.get_flat())
		s.stick_turn = side.angle(p.get_angle())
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
		sim.skaters[i].skills = sim.skills_of(sim.skaters[i].team, sim.skaters[i].man)
	sim.count_players()
	sim.ref.penalties = _copies(penalties)
	sim.ref.delayed = _copies(delayed)
	sim.ref.shot_for = shot_for
	sim.shootout = shootout.copy() if shootout != null else null
	sim.star = star
	sim.celly = celly
	sim.together = together
	sim.celly_clock = celly_clock
	sim.powers = powers.copy() if powers != null else null
	# The host picks what is goofy, and says so.
	sim.goofy = null
	# Only the host's referee stops play for broken glass or an injury.
	sim.trouble_left = 0.0
	sim.hurt_team = -1
	sim.pulls = false
	# A pane it wrongly guessed broken would send everybody to the bench at the next stop.
	sim.glass_out = false
	sim.solo = null
	sim.fight = null
	if fight != null:
		sim.fight = Fight.new(0, 0)
		sim.fight.stage = fight.stage
		sim.fight.clock = fight.clock
		sim.fight.spot = fight.spot
		sim.fight.angle = fight.angle
		sim.fight.men = [fight.men[0].copy(), fight.men[1].copy()]
	if solo != null:
		sim.solo = Solo.new(solo.shooter, solo.shootout, solo.wait)
		sim.solo.clock = solo.clock
		sim.solo.loose = solo.loose
	for i: int in goalies.size():
		sim.goalies[i].copy_from(goalies[i])
		sim.goalies[i].cover_clock = goalies[i].cover_clock
		GoalieBrain.place_parts(sim.goalies[i], sim.tuning)


static func _copies(list: Array[Penalty]) -> Array[Penalty]:
	var made: Array[Penalty] = []
	for p: Penalty in list:
		var copy := Penalty.new(p.skater, p.team, p.kind, p.length, p.major)
		copy.left = p.left
		made.append(copy)
	return made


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
