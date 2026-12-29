class_name Fight
extends RefCounted
## Two men drop the gloves. It is offered right after something dirty or huge,
## while play goes on, and only happens if both want it before the time is up. A punch beats a grab, a grab beats a
## block, a block beats a punch.

enum Stage { OFFER, MEET, FIGHT }
enum Act { NONE, PUNCH, BLOCK, GRAB }


class Man:
	extends RefCounted
	var id: int
	var yes: bool = false
	## His F key was up at some point since the offer, so holding it from before does not count.
	var fresh: bool = false
	var health: float = 1.0
	var breath: float = 1.0
	var act: Act = Act.NONE
	## Seconds into the punch or grab, how long it takes this time, and whether it has landed.
	var clock: float = 0.0
	var length: float = 0.0
	var landed: bool = false
	## A punch thrown with no breath left does little.
	var power: float = 1.0
	## His sweater is over his head, or he was just hit.
	var held_left: float = 0.0
	var hurt_left: float = 0.0
	## The AI: does he want this one, when he says so, and when he decides next.
	var will: bool = false
	var wait: float = 0.0
	var plan: Act = Act.NONE

	func _init(p_id: int) -> void:
		id = p_id

	func copy() -> Man:
		var c := Man.new(id)
		for name: StringName in [&"yes", &"fresh", &"health", &"breath", &"act", &"clock", &"length", &"landed", &"power", &"held_left", &"hurt_left"]:
			c.set(name, get(name))
		return c


## Somebody sitting out his five minutes while another man has his spot.
class Sitting:
	extends RefCounted
	var skater: int
	var man: int
	var left: float
	## False for a man who was only filling in himself. He goes back to the bench.
	var regular: bool

	func _init(p_skater: int, p_man: int, p_left: float, p_regular: bool) -> void:
		skater = p_skater
		man = p_man
		left = p_left
		regular = p_regular


var stage: Stage = Stage.OFFER
var men: Array[Man] = []
## Seconds left of the offer, or gone since they started towards each other.
var clock: float = 0.0
var spot := Vector2.ZERO
## Which way the second man stands from the first.
var angle: float = 0.0


func _init(a: int, b: int) -> void:
	men = [Man.new(a), Man.new(b)]


## 0 or 1, or -1 for somebody who is not in it.
func side_of(id: int) -> int:
	return 0 if men[0].id == id else 1 if men[1].id == id else -1


## Somebody did something the other man will not forget for a while.
static func anger(sim: MatchSim, by: SkaterState, on: SkaterState) -> void:
	if sim.config.periods > 0 and sim.config.fights and sim.solo == null and by.id not in sim.extras and on.id not in sim.extras:
		sim.grudge = [by.id, on.id]
		sim.grudge_tick = sim.tick_count


## Once a tick during play: a moment after the hit they are asked, and nobody stops for it.
static func in_play(sim: MatchSim, inputs: Array[SkaterInput]) -> void:
	if sim.fight != null:
		sim.fight.wait_for_answers(sim, inputs)
	elif not sim.grudge.is_empty() and (sim.tick_count - sim.grudge_tick) * MatchSim.DT > sim.tuning.fight_ask_delay:
		maybe_offer(sim)


## Do they want to settle it?
static func maybe_offer(sim: MatchSim) -> void:
	if sim.grudge.is_empty() or sim.fight != null:
		return
	var pair: Array[int] = sim.grudge
	sim.grudge = []
	var t: SimTuning = sim.tuning
	if (sim.tick_count - sim.grudge_tick) * MatchSim.DT > t.fight_memory or sim.ref.shot_for >= 0:
		return
	if sim.offer_tick >= 0 and (sim.tick_count - sim.offer_tick) * MatchSim.DT < t.fight_between:
		return
	for id: int in pair:
		if sim.skaters[id].place != SkaterState.Place.ICE or sim.skaters[id].hurt:
			return
	if sim.rng.randf() > t.fight_offer_chance:
		return
	var fight := Fight.new(pair[0], pair[1])
	fight.clock = t.fight_offer_time
	for m: Man in fight.men:
		m.will = sim.ai != null and sim.rng.randf() < sim.ai.fight_will
		m.wait = sim.rng.randf_range(0.4, 1.2)
	sim.fight = fight
	sim.offer_tick = sim.tick_count
	sim.emit(SimEvent.FIGHT_OFFER, sim.on_ice(sim.skaters[pair[0]].pos), pair[0], t.fight_offer_time, "", sim.skaters[pair[0]].team, pair[1])


## Waits for both to say yes. At a whistle play cannot restart while this is open.
func wait_for_answers(sim: MatchSim, inputs: Array[SkaterInput]) -> void:
	clock -= MatchSim.DT
	var ready: bool = true
	for i: int in 2:
		var m: Man = men[i]
		var s: SkaterState = sim.skaters[m.id]
		var pressed: bool = _says_yes(sim, m, inputs)
		m.fresh = m.fresh or not pressed
		m.yes = m.yes or (pressed and m.fresh)
		if not m.yes and men[1 - i].yes and _is_no(sim, m):
			sim.fight = null
			sim.emit(SimEvent.FIGHT_OFFER, sim.on_ice(s.pos), m.id, 0.0, "no", s.team, men[1 - i].id)
			return
		# He has to be on his feet first.
		ready = ready and m.yes and s.stun_left == 0.0 and s.place == SkaterState.Place.ICE
	var agreed: bool = men[0].yes and men[1].yes
	if agreed and sim.phase == MatchSim.Phase.PLAY:
		sim.blow(sim.tuning.fight_hold, sim.rink.nearest_dot(sim.puck.flat_pos()), "fight")
	elif ready:
		_square_off(sim)
	elif clock <= 0.0 and not (agreed and clock > -sim.tuning.smash_time):
		sim.fight = null


## Somebody playing for his team answers for him, whoever they are skating as.
## Without anybody he makes up his own mind.
func _says_yes(sim: MatchSim, m: Man, inputs: Array[SkaterInput]) -> bool:
	if not _has_boss(sim, m):
		return m.will and clock < sim.tuning.fight_offer_time - m.wait
	for s: SkaterState in sim.skaters:
		if s.team == sim.skaters[m.id].team and sim.played[s.id] and inputs[s.id].protect:
			return true
	return false


func _is_no(sim: MatchSim, m: Man) -> bool:
	return not _has_boss(sim, m) and not m.will and clock < sim.tuning.fight_offer_time - m.wait


static func _has_boss(sim: MatchSim, m: Man) -> bool:
	for s: SkaterState in sim.skaters:
		if s.team == sim.skaters[m.id].team and sim.played[s.id]:
			return true
	return false


func _square_off(sim: MatchSim) -> void:
	stage = Stage.MEET
	clock = 0.0
	sim.phase = MatchSim.Phase.FIGHT
	var a: Vector2 = sim.skaters[men[0].id].pos
	var b: Vector2 = sim.skaters[men[1].id].pos
	angle = (b - a).angle()
	# On open ice, away from the boards and the nets.
	spot = (a + b) * 0.5
	var room: float = sim.tuning.fight_room
	spot.y = clampf(spot.y, -sim.rink.goal_line_z() + room, sim.rink.goal_line_z() - room)
	var over: float = sim.rink.boards_distance(spot) + room
	if over > 0.0:
		spot -= sim.rink.boards_normal(spot) * over
	sim.emit(SimEvent.FIGHT_OFFER, sim.on_ice(spot), men[0].id, 0.0, "on", sim.skaters[men[0].id].team, men[1].id)


func place_of(i: int, t: SimTuning) -> Vector2:
	return spot + Vector2.from_angle(angle) * t.fight_gap * 0.5 * (-1.0 if i == 0 else 1.0)


## One tick of the two of them. The others stand and watch.
func step(sim: MatchSim, inputs: Array[SkaterInput]) -> void:
	var t: SimTuning = sim.tuning
	clock += MatchSim.DT
	if stage == Stage.MEET:
		_meet(sim)
		return
	angle += t.fight_turn * MatchSim.DT
	for i: int in 2:
		var s: SkaterState = sim.skaters[men[i].id]
		var to: Vector2 = s.pos.move_toward(place_of(i, t), t.fight_speed * 0.5 * MatchSim.DT)
		s.vel = (to - s.pos) / MatchSim.DT
		s.pos = to
		s.facing = angle + (0.0 if i == 0 else PI)
	for i: int in 2:
		_work(sim, men[i], sim.skaters[men[i].id], inputs[men[i].id])
	for i: int in 2:
		_land(sim, men[i], men[1 - i])
	var tired: bool = clock > t.fight_longest
	if men[0].health <= 0.0 or men[1].health <= 0.0 or tired:
		_finish(sim)


func _meet(sim: MatchSim) -> void:
	var t: SimTuning = sim.tuning
	var there: bool = true
	for i: int in 2:
		var s: SkaterState = sim.skaters[men[i].id]
		var to: Vector2 = place_of(i, t)
		var way: Vector2 = to - s.pos
		if sim.rink.net_between(s.pos, to):
			way = sim.rink.net_corner(s.pos, to, t.skater_radius * 1.5) - s.pos
		s.vel = way.limit_length(1.0) * t.fight_speed
		var next: Vector2 = s.pos + s.vel * MatchSim.DT
		s.pos = to if s.pos.distance_to(to) < t.fight_speed * MatchSim.DT else next
		Skating.collide(s, sim.rink, t)
		var look: float = (sim.skaters[men[1 - i].id].pos - s.pos).angle()
		s.facing = rotate_toward(s.facing, look, 7.0 * MatchSim.DT)
		s.stick_angle = 0.0
		there = there and s.pos.distance_to(to) < 0.1
	if there or clock > t.fight_meet_time:
		stage = Stage.FIGHT
		clock = 0.0
		sim.emit(SimEvent.FIGHT_START, sim.on_ice(spot), men[0].id, 0.0, "", sim.skaters[men[0].id].team, men[1].id)


## Buttons into punches, blocks and grabs.
func _work(sim: MatchSim, m: Man, s: SkaterState, input: SkaterInput) -> void:
	var t: SimTuning = sim.tuning
	m.held_left = maxf(m.held_left - MatchSim.DT, 0.0)
	m.hurt_left = maxf(m.hurt_left - MatchSim.DT, 0.0)
	if m.act == Act.PUNCH or m.act == Act.GRAB:
		m.clock += MatchSim.DT
		if m.clock >= m.length:
			m.act = Act.NONE
		return
	m.act = Act.NONE
	m.breath = minf(m.breath + t.fight_refill * MatchSim.DT * (0.5 if input.pass_puck else 1.0), 1.0)
	var punch: bool = input.shoot and not s.shoot_was_down
	var grab: bool = input.deke and not s.deke_was_down
	if punch or grab:
		m.act = Act.PUNCH if punch else Act.GRAB
		m.clock = 0.0
		m.length = t.punch_time if punch else t.grab_time
		m.landed = false
		m.power = clampf(m.breath / 0.3, t.fight_tired, 1.0) * (t.fight_tired if m.held_left > 0.0 else 1.0)
		m.breath = maxf(m.breath - (t.punch_breath if punch else t.grab_breath), 0.0)
	elif input.pass_puck and m.held_left == 0.0:
		m.act = Act.BLOCK


func _land(sim: MatchSim, m: Man, foe: Man) -> void:
	var t: SimTuning = sim.tuning
	if m.landed or m.act not in [Act.PUNCH, Act.GRAB] or m.clock < (t.punch_land if m.act == Act.PUNCH else t.grab_land):
		return
	m.landed = true
	var how: String = "landed"
	var harm: float = t.punch_damage * m.power
	if m.act == Act.GRAB:
		if foe.act == Act.PUNCH:
			how = "missed"
		else:
			how = "grab"
			foe.held_left = t.grab_hold
			foe.act = Act.NONE
		harm = 0.0
	elif foe.act == Act.BLOCK:
		how = "blocked"
		harm *= t.block_keep
		m.length += t.blocked_wait
	else:
		if foe.act == Act.GRAB:
			# Reached for him with his chin open.
			foe.act = Act.NONE
			harm *= t.open_factor
		elif foe.held_left > 0.0:
			harm *= t.open_factor
		foe.hurt_left = 0.22
	foe.health = maxf(foe.health - harm, 0.0)
	var at: Vector2 = sim.skaters[foe.id].pos
	sim.emit(SimEvent.PUNCH, Vector3(at.x, 1.6, at.y), m.id, harm, how, sim.skaters[m.id].team, foe.id)


func _finish(sim: MatchSim) -> void:
	var t: SimTuning = sim.tuning
	var won: int = 0 if men[0].health > men[1].health else 1
	if men[0].health == men[1].health:
		won = sim.rng.randi_range(0, 1)
	var winner: SkaterState = sim.skaters[men[won].id]
	var loser: SkaterState = sim.skaters[men[1 - won].id]
	var knocked_out: bool = men[1 - won].health <= 0.0
	for s: SkaterState in [winner, loser]:
		s.vel = Vector2.ZERO
	if knocked_out:
		loser.down = true
		# He stays there until they come for him.
		loser.stun_left = t.fight_pause + t.knockout_count + t.carry_time + t.glass_fix_time
		Carry.take(sim, loser, true)
		_hurt(sim, loser, winner)
	for s: SkaterState in sim.skaters:
		if s.team == winner.team:
			s.stamina = 1.0
			s.winded = false
			s.fired_left = t.fight_boost_time
	for m: Man in men:
		if not sim.skaters[m.id].hurt:
			_sit(sim, sim.skaters[m.id])
	sim.fight = null
	sim.phase = MatchSim.Phase.DEAD
	sim.dead_timer = maxf(sim.dead_timer, t.fight_pause + (t.knockout_count if knocked_out else 0.0) + sim.mend_time() + Carry.time(sim))
	sim.emit(SimEvent.FIGHT_OVER, sim.on_ice(spot), winner.id, Referee.length_of(sim, true), "knockout" if knocked_out else "decision", winner.team, loser.id)


## A knockout ends his night, if anybody can get hurt at all and somebody is left to take his spot.
static func _hurt(sim: MatchSim, loser: SkaterState, winner: SkaterState) -> void:
	if sim.tuning.injury_chance <= 0.0 or Smash.next_man(sim, loser.team) < 0:
		return
	loser.hurt = true
	sim.emit(SimEvent.INJURY, sim.on_ice(loser.pos), loser.id, 0.0, "knockout", loser.team, winner.id)


## Five minutes each. It cancels out, so both teams keep all their men.
static func _sit(sim: MatchSim, s: SkaterState) -> void:
	var regular: bool = true
	for other: Sitting in sim.sitting:
		regular = regular and other.skater != s.id
	sim.sitting.append(Sitting.new(s.id, s.man, Referee.length_of(sim, true), regular))


## At a faceoff: whoever is sitting is replaced, and whoever is done comes back.
static func change_men(sim: MatchSim) -> void:
	for sit: Sitting in sim.sitting.duplicate():
		var s: SkaterState = sim.skaters[sit.skater]
		if sit.left <= 0.0:
			sim.sitting.erase(sit)
			if sit.regular and sim.shifts == null:
				sim.put_man(s, sit.man)
				s.stamina = 1.0
		elif s.man == sit.man and sim.shifts == null:
			var fresh: int = Smash.next_man(sim, s.team)
			if fresh >= 0:
				sim.put_man(s, fresh)
				s.stamina = 1.0


## What the AI does in one: the same buttons as anybody.
func think(sim: MatchSim, s: SkaterState) -> SkaterInput:
	var input := SkaterInput.new()
	var i: int = side_of(s.id)
	if i < 0:
		return input
	var m: Man = men[i]
	var foe: Man = men[1 - i]
	if stage == Stage.OFFER:
		input.protect = m.will and clock < sim.tuning.fight_offer_time - m.wait
		return input
	m.wait -= MatchSim.DT
	if stage != Stage.FIGHT:
		return input
	if m.wait <= 0.0:
		m.wait = sim.rng.randf_range(0.5, 1.5) * sim.ai.fight_think
		m.plan = _choose(sim, m, foe, sim.levels[s.team].fight_skill)
		input.shoot = m.plan == Act.PUNCH
		input.deke = m.plan == Act.GRAB
	input.pass_puck = m.plan == Act.BLOCK
	return input


func _choose(sim: MatchSim, m: Man, foe: Man, skill: float) -> Act:
	if sim.rng.randf() < skill:
		if foe.held_left > 0.0 or (foe.act == Act.GRAB and not foe.landed):
			return Act.PUNCH
		if foe.act == Act.BLOCK:
			return Act.GRAB
		if (foe.act == Act.PUNCH and not foe.landed) or m.breath < 0.2:
			return Act.BLOCK
	var roll: float = sim.rng.randf()
	return Act.PUNCH if roll < 0.55 else Act.BLOCK if roll < 0.80 else Act.GRAB
