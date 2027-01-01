class_name MatchSim
extends RefCounted
## The whole game state and the rules that move it forward one tick at a time.
## No nodes, cameras, sound or devices in here. Same seed + same inputs = same game.

## The last seconds of a period are counted out loud.
const COUNTED: float = 10.0
## And from here on the seconds are counted down in big numbers, with ticks.
const COUNTED_LOUD: float = 5.0
const TICKS_PER_SECOND: int = 60
const DT: float = 1.0 / TICKS_PER_SECOND
const SEPARATE_ROUNDS: int = 4

var rink: RinkSpec
var tuning: SimTuning
var ai: AiTuning
## One difficulty per team.
var levels: Array[AiLevel] = []
var tick_count: int = 0
var skaters: Array[SkaterState] = []
## The ones on the ice. The rest sit in the box or on the bench.
var active: Array[SkaterState] = []
var goalies: Array[GoalieState] = []
## The slot of each team's extra man, for when its goalie is off. Empty in practice.
var extras: Array[int] = []
## Off in a friend's copy of the match: only the host's bench decides about goalies.
var pulls: bool = true
## One per team: who does what.
var plans: Array[TeamPlan] = []
var puck := PuckState.new()
## Goals for team 0 and team 1.
var score: Array[int] = [0, 0]
enum Phase { PLAY, DEAD, FACEOFF, OVER, FIGHT }

var config: MatchConfig
var phase: Phase = Phase.PLAY
## Seconds until play restarts after a goal or whistle. 0 during play.
var dead_timer: float = 0.0
## Seconds they can still hit each other after the whistle.
var late_left: float = 0.0
## 1 to config.periods. Overtime is one more than that.
var period: int = 1
## Seconds left in the period.
var clock: float = 0.0
## Where the next faceoff is.
var faceoff_spot := Vector2.ZERO
## Counts down to the drop, then goes negative until someone wins it.
var faceoff_timer: float = 0.0
## Team whose goalie is holding the puck, or -1. During play he can still pass it.
var held_by: int = -1
var ref := Referee.new()
## A person who makes the calls instead. Null nearly always.
var whistle: Whistle = null
## Someone is alone against the goalie. Null the rest of the time.
var solo: Solo = null
var shootout: Shootout = null
## Who is on which line. Null when nobody changes.
var shifts: Shifts = null
## Seconds until the whistle for broken glass, and whether a pane is out.
var trouble_left: float = 0.0
var glass_out: bool = false
## Who is being taken off the ice in this stop, or -1.
var carried: int = -1
## Everybody is off so it can be mended.
var ice_clear: bool = false
## Whose man is lying there hurt, or -1, and seconds everyone gets to see it.
var hurt_team: int = -1
var hurt_wait: float = 0.0
## Two men dropping the gloves, or being asked to. Null the rest of the time.
var fight: Fight = null
## Who did what to whom last, and when. Empty when there is nothing to settle.
var grudge: Array[int] = []
var grudge_tick: int = 0
## When two men were last asked, or -1.
var offer_tick: int = -1
## Which skaters somebody outside gave inputs for this tick. The AI has the rest.
var played: Array[bool] = []
## Off for five minutes after a fight, and out for the game, by team and roster spot.
var sitting: Array[Fight.Sitting] = []
var unfit: Array[Vector2i] = []
var lefties: Array[PackedInt32Array] = []
## Every skater's skills by team and place on the roster. Empty: everybody is average.
var skills: Array[Array] = []
## The level of each goalie, with his own skills worked in.
var _keepers: Array[AiLevel] = []
## Who scored, until the next faceoff, or -1. Then what he does (Celly.Kind), and
## seconds since the goal.
var star: int = -1
var celly: int = 0
## What the whole team does after that: Celly.Together. Chosen as soon as he has picked.
var together: int = 0
var celly_clock: float = 0.0
## Everything that happened during the last tick.
var events: Array[SimEvent] = []

## Remembered answers for IceSense.meet_puck.
var meet_tick: Array[int] = []
var meet_spot: Array[Vector3] = []
var rng := RandomNumberGenerator.new()
var _physics: PuckPhysics
var _brains: Array[SkaterBrain] = []
## A shot is on its way and has not been counted as a save yet.
var _shot_live: bool = false
## It was a mega shot, so it takes the goalie or a pane of glass with it.
var _mega: bool = false
## Null without powerups.
var powers: Powers
## Null without any chaos.
var goofy: Goofy
var _period_over: bool = false
var _stuck_clock: float = 0.0
## A net is between the carried puck and where he wants it.
var _round_corner: bool = false


func _init(p_rink: RinkSpec, p_tuning: SimTuning, p_config: MatchConfig, seed_value: int,
		p_levels: Array[AiLevel] = [], p_ai: AiTuning = null) -> void:
	rink = p_rink
	tuning = p_tuning
	config = p_config
	levels = p_levels
	ai = p_ai
	rng.seed = seed_value
	_physics = PuckPhysics.new(rink, tuning)
	_add_team(0, config.skaters_team_0, config)
	_add_team(1, config.skaters_team_1, config)
	if config.goalies and config.periods > 0:
		for team: int in 2:
			_add_extra(team)
	count_players()
	for team: int in 2:
		plans.append(TeamPlan.new(team))
	if config.goalies:
		for team: int in 2:
			var g := GoalieState.new()
			g.team = team
			g.end = -attack_dir(team)
			goalies.append(g)
	if ai != null and ai.goalie_help > 0.0:
		var nobody: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
		_ready_goalies(nobody)
	_reset_puck()
	for g: GoalieState in goalies:
		GoalieBrain.reset(g, self)
	pulls = config.benches
	if config.powerups:
		powers = Powers.new()
	if config.chaos > 0.0:
		goofy = Goofy.new()
	if config.mode != MatchConfig.Mode.GAME:
		# Everybody skates about for a moment before the first one goes.
		shootout = Shootout.new(config.turns if config.mode == MatchConfig.Mode.DUEL else config.shootout_rounds, rng.randi_range(0, 1))
		clock = config.turn_seconds
		phase = Phase.DEAD
		dead_timer = tuning.solo_pause
		emit(SimEvent.PERIOD_START, puck.pos, -1, float(period))
	elif config.periods > 0:
		clock = config.period_seconds
		emit(SimEvent.PERIOD_START, puck.pos, -1, float(period))
		_set_faceoff(Vector2.ZERO)


func is_overtime() -> bool:
	return config.periods > 0 and period > config.periods


## First on each team takes the faceoffs.
func centre_of(team: int) -> SkaterState:
	for s: SkaterState in active:
		if s.team == team:
			return s
	return null


## Call after anyone's place changes.
func count_players() -> void:
	active.clear()
	for s: SkaterState in skaters:
		if s.place == SkaterState.Place.ICE:
			active.append(s)
	for plan: TeamPlan in plans:
		plan.rethink()


## Skaters a team has out there, and in all. An extra man for the goalie does not count.
func count_of(team: int) -> int:
	var men: int = 0
	for s: SkaterState in active:
		men += int(s.team == team and s.id not in extras)
	return men


## Which man on his team's roster this is.
func roster_spot(id: int) -> int:
	return skaters[id].man


func roster_of(team: int) -> int:
	return config.skaters_team_0 if team == 0 else config.skaters_team_1


## The team with the puck, or with a pass on its way, or -1.
func team_in_control() -> int:
	if puck.carrier != PuckState.NOBODY:
		return skaters[puck.carrier].team
	if phase == Phase.PLAY and held_by >= 0:
		return held_by
	return puck.pass_team


## The team that has the puck on a stick or in a glove, or -1.
func team_with_puck() -> int:
	return skaters[puck.carrier].team if puck.carrier != PuckState.NOBODY else held_by if phase == Phase.PLAY else -1


## Which way a team shoots: -1 is up the screen.
static func attack_dir(team: int) -> float:
	return -1.0 if team == 0 else 1.0


## One input per skater. An empty slot is played by the AI, and so are the extra men if they are left out.
func tick(given: Array[SkaterInput], calls: RefInput = null) -> void:
	if given.size() == skaters.size() - extras.size():
		given = given.duplicate()
		given.resize(skaters.size())
	assert(given.size() == skaters.size())
	events.clear()
	tick_count += 1
	if whistle != null:
		if calls == null:
			calls = RefInput.new()
		if whistle.begin(self, calls):
			return
	played.clear()
	for input: SkaterInput in given:
		played.append(input != null)
	var inputs: Array[SkaterInput] = _fill_inputs(given)
	if solo != null and solo.wait > 0.0:
		inputs[solo.shooter] = SkaterInput.new()
	if Duel.is_waiting(self):
		for i: int in inputs.size():
			inputs[i] = SkaterInput.new()
	if phase == Phase.FIGHT:
		for s: SkaterState in skaters:
			if fight.side_of(s.id) < 0:
				inputs[s.id] = SkaterInput.new()
	GoaliePull.listen(self, inputs)
	GoaliePull.steer(self, inputs)
	if whistle != null:
		whistle.steer(self, inputs)
	var cheering: bool = Celly.is_on(self)
	if cheering:
		Celly.steer(self, inputs)

	for g: GoalieState in goalies:
		GoalieBrain.step(g, self, levels[g.team] if _keepers.is_empty() else _keepers[g.team], rng)
	if phase != Phase.FACEOFF:
		for s: SkaterState in active:
			if phase != Phase.FIGHT or fight.side_of(s.id) < 0:
				_move_skater(s, inputs[s.id])
		if cheering:
			Celly.settle(self)
		_separate_skaters()
		Smash.step(self)
		LostStick.step(self)

	match phase:
		Phase.PLAY:
			_play(inputs)
			if solo != null:
				_run_solo()
			elif config.mode == MatchConfig.Mode.DUEL:
				Duel.step(self)
			elif phase == Phase.PLAY:
				ref.step(self)
				_run_clock()
				if phase == Phase.PLAY and shifts != null:
					shifts.step(self, inputs)
				if phase == Phase.PLAY:
					GoaliePull.step(self)
				if phase == Phase.PLAY:
					Fight.in_play(self, inputs)
		Phase.DEAD:
			_wait_for_restart(inputs)
		Phase.FIGHT:
			_rest_puck()
			fight.step(self, inputs)
		Phase.FACEOFF:
			_hold_faceoff(inputs)
	if whistle != null:
		whistle.step(self, calls)
	if powers != null:
		powers.step(self, inputs)
	if goofy != null:
		goofy.step(self)

	for s: SkaterState in skaters:
		s.shoot_was_down = inputs[s.id].shoot
		s.pass_was_down = inputs[s.id].pass_puck
		s.saucer_was_down = inputs[s.id].saucer
		s.deke_was_down = inputs[s.id].deke
		s.toe_was_down = inputs[s.id].toe_drag
		s.spin_was_down = inputs[s.id].spin
		s.one_hand_was_down = inputs[s.id].one_hand
		s.power_was_down = inputs[s.id].power


## He asked to go off, so he skates to the bench by himself. The button still works: then he stays.
func _go_off(s: SkaterState, his: SkaterInput) -> SkaterInput:
	var input: SkaterInput = _brains[s.id].think(self, s)
	input.change = his.change
	return input


func _fill_inputs(given: Array[SkaterInput]) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = given.duplicate()
	if shifts != null and phase == Phase.PLAY:
		for s: SkaterState in active:
			if s.wants_off and given[s.id] != null:
				inputs[s.id] = _go_off(s, given[s.id])
	if null not in given:
		return inputs
	for plan: TeamPlan in plans:
		plan.update(self)
	for i: int in inputs.size():
		if inputs[i] == null:
			var out_there: bool = skaters[i].place == SkaterState.Place.ICE
			inputs[i] = _brains[i].think(self, skaters[i]) if out_there else SkaterInput.new()
			inputs[i].power = out_there and Powers.wants(self, skaters[i])
			if whistle != null and out_there:
				whistle.tempt(self, skaters[i], inputs[i])
	return inputs


## Somebody other than the computer plays for this team.
func has_person(team: int) -> bool:
	for s: SkaterState in skaters:
		if s.team == team and s.id < played.size() and played[s.id]:
			return true
	return false


func _move_skater(s: SkaterState, input: SkaterInput) -> void:
	var has_puck: bool = puck.carrier == s.id
	s.pickup_wait = maxf(s.pickup_wait - DT, 0.0)
	s.fumble_left = maxf(s.fumble_left - DT, 0.0)
	s.gather_left = maxf(s.gather_left - DT, 0.0)
	s.since_puck = 0.0 if has_puck else s.since_puck + DT
	s.run_up = s.run_up + DT if s.sprinting and s.vel.length() > tuning.charge_speed else 0.0
	s.deke_wait = maxf(s.deke_wait - DT, 0.0)
	s.deke_left = maxf(s.deke_left - DT, 0.0) if has_puck else 0.0
	_remember_early_press(s, input)
	s.one_timer_ready = not s.stickless and (input.shoot or s.early_shot > 0.0) and pass_coming_to(s) and s.stun_left == 0.0
	_hear_call(s, input)
	s.defending = phase == Phase.PLAY and team_in_control() == 1 - s.team
	Contact.start_moves(self, s, input)
	s.protecting = has_puck and input.protect and s.windup == 0.0
	if s.protecting:
		var threat: SkaterState = IceSense.nearest_opponent(self, s.pos, s.team)
		s.threat_angle = (threat.pos - s.pos).angle() if threat != null else s.facing
	var kind: int = Dekes.asked(s, input)
	if kind >= 0 and has_puck and s.stun_left == 0.0 and s.deke_wait == 0.0 and s.windup == 0.0:
		Dekes.start(s, input, kind, tuning)
		emit(SimEvent.DEKE, puck.pos, s.id, 0.0, Dekes.NAMES[kind])

	var was_stopping: bool = s.stopping
	Skating.step(s, input, puck, tuning, DT)
	if s.stopping and not was_stopping:
		emit(SimEvent.HARD_STOP, on_ice(s.pos), s.id, s.vel.length())
	var impact: float = Skating.collide(s, rink, tuning)
	if s.flying and rink.boards_distance(s.pos) > -tuning.skater_radius - 0.05:
		s.wall_speed = impact
	for g: GoalieState in goalies:
		impact = maxf(impact, Skating.collide_goalie(s, g, tuning))
	if impact > tuning.bump_speed:
		emit(SimEvent.BUMP, on_ice(s.pos), s.id, impact)
		if impact > tuning.bump_lose_speed and has_puck and puck.carrier == s.id:
			lose_puck(s)


## His teammates hear him, for a moment.
func _hear_call(s: SkaterState, input: SkaterInput) -> void:
	s.wants_puck = maxf(s.wants_puck - DT, 0.0)
	# Also while it is on its way between two others, or loose.
	if input.want_puck and not s.call_was_down and team_with_puck() != 1 - s.team and puck.carrier != s.id:
		s.wants_puck = tuning.call_time
		emit(SimEvent.CALL, on_ice(s.pos), s.id, 0.0, "", s.team)
	s.call_was_down = input.want_puck


## Pressing a moment before a pass arrives is remembered, so good timing is never
## punished for being slightly too good.
func _remember_early_press(s: SkaterState, input: SkaterInput) -> void:
	s.early_shot = maxf(s.early_shot - DT, 0.0)
	s.early_pass = maxf(s.early_pass - DT, 0.0)
	if not pass_coming_to(s):
		return
	if input.shoot:
		s.early_shot = tuning.early_press_time
	if input.pass_puck and not s.pass_was_down:
		s.early_pass = tuning.early_press_time


## In a crowd, pushing two men apart pushes one of them into a third, so it takes a
## few rounds. Only the first one counts as running into somebody.
func _separate_skaters() -> void:
	var moved: Array[SkaterState] = []
	for turn: int in SEPARATE_ROUNDS:
		var touching: bool = false
		for i: int in active.size():
			for j: int in range(i + 1, active.size()):
				var a: SkaterState = active[i]
				var b: SkaterState = active[j]
				var spot: Vector2 = a.pos
				var closing: float = Skating.collide_pair(a, b, tuning, fight != null and fight.side_of(a.id) >= 0 and fight.side_of(b.id) >= 0)
				if a.pos != spot:
					touching = true
					for s: SkaterState in [a, b]:
						if s not in moved:
							moved.append(s)
				if turn == 0 and closing > 0.0 and a.team != b.team and (phase == Phase.PLAY or late_left > 0.0):
					Contact.collide(self, a, b, closing)
		if not touching:
			break
		# Nobody is pushed through the boards, a net or a goalie either.
		for s: SkaterState in moved:
			Skating.collide(s, rink, tuning)
			for g: GoalieState in goalies:
				Skating.collide_goalie(s, g, tuning)


func pass_coming_to(s: SkaterState) -> bool:
	return puck.carrier == PuckState.NOBODY and puck.pass_from != s.id and puck.pass_team == s.team


## Puts everyone somewhere, standing and rested, with play going on. The puck
## starts with one of them, or at centre ice.
func arrange(places: PackedVector2Array, holder: int) -> void:
	phase = Phase.PLAY
	star = -1
	dead_timer = 0.0
	_stuck_clock = 0.0
	for s: SkaterState in skaters:
		_rest(s)
		if s.id in extras:
			GoaliePull._sit(self, s)
		else:
			s.pos = places[s.id]
	for g: GoalieState in goalies:
		g.out = GoalieState.Out.IN
		g.by_hand = false
	_reset_puck()
	if holder != PuckState.NOBODY:
		_give_puck(skaters[holder])
	for g: GoalieState in goalies:
		GoalieBrain.reset(g, self)


## The same for a faceoff.
func arrange_faceoff(spot: Vector2) -> void:
	dead_timer = 0.0
	for s: SkaterState in skaters:
		_rest(s)
	_set_faceoff(spot)


func _rest(s: SkaterState) -> void:
	s.stand_ready(Vector2(0.0, attack_dir(s.team)).angle())
	s.stamina = 1.0
	s.winded = false
	s.deke_wait = 0.0
	s.check_wait = 0.0
	s.poke_wait = 0.0
	s.lift_wait = 0.0
	s.steady_left = 0.0


func _rest_puck() -> void:
	if held_by >= 0:
		var g: GoalieState = goalies[held_by]
		puck.pos = g.to_world(g.hands[0].x, maxf(g.hands[0].y, tuning.puck_half_height))
		puck.vel = Vector3.ZERO
	elif puck_is_out():
		_fly_out()
	else:
		_move_loose_puck()


## Over the glass or in a bench.
func puck_is_out() -> bool:
	return rink.boards_distance(puck.flat_pos()) > 0.0


## On into the seats, where somebody catches it.
func _fly_out() -> void:
	var deep: float = rink.boards_distance(puck.flat_pos())
	if puck.vel == Vector3.ZERO or deep > tuning.seats_deep or puck.pos.y < tuning.seats_height + tuning.seats_rise * deep and puck.vel.y < 0.0:
		puck.vel = Vector3.ZERO
		return
	puck.vel.y -= tuning.gravity * DT
	puck.pos += puck.vel * DT


func _wait_for_restart(inputs: Array[SkaterInput]) -> void:
	_rest_puck()
	for s: SkaterState in skaters:
		s.windup = 0.0
		s.pass_charge = 0.0
		s.saucer_charge = 0.0
	dead_timer -= DT
	late_left = maxf(late_left - DT, 0.0)
	if fight != null:
		dead_timer = maxf(dead_timer, tuning.fight_hold + mend_time() + Carry.time(self))
		fight.wait_for_answers(self, inputs)
		return
	if goofy != null:
		goofy.choose(self)
	if glass_out and not ice_clear and dead_timer <= tuning.glass_fix_time:
		_clear_ice()
	if dead_timer > 0.0:
		return
	dead_timer = 0.0
	if config.periods == 0:
		phase = Phase.PLAY
		_reset_puck()
	elif ref.shot_for >= 0 and not (is_overtime() and score[0] != score[1]):
		_start_solo(ref.shot_for, false)
		ref.shot_for = Referee.NOBODY
	elif is_decided():
		phase = Phase.OVER
		emit(SimEvent.GAME_END, puck.pos)
	elif config.mode == MatchConfig.Mode.DUEL:
		Duel.begin(self)
	elif config.mode == MatchConfig.Mode.SHOOTOUT:
		var man: int = ShooterPick.step(self, inputs)
		if man >= 0:
			_start_solo(ShooterPick.send(self, man), true)
	elif _period_over and (is_overtime() or (period == config.periods and config.overtime_factor <= 0.0)):
		_next_try()
	else:
		if _period_over:
			_period_over = false
			period += 1
			clock = config.period_seconds * (config.overtime_factor if is_overtime() else 1.0)
			faceoff_spot = Vector2.ZERO
			if shifts != null:
				shifts.rest_all(self)
			GoaliePull.forget(self)
			emit(SimEvent.PERIOD_START, puck.pos, -1, float(period))
		_set_faceoff(faceoff_spot)


## After the last period a lead wins, and any overtime goal ends it. Then it is
## the shootout, or a tie if there is none.
func is_decided() -> bool:
	if config.mode != MatchConfig.Mode.GAME:
		return shootout.winner() >= 0
	if config.first_to > 0:
		return maxi(score[0], score[1]) >= config.first_to
	if score[0] != score[1]:
		return is_overtime() or (_period_over and period == config.periods)
	var last: int = config.periods + int(config.overtime_factor > 0.0)
	return _period_over and period == last and config.shootout_rounds == 0


# --- One man against the goalie ---------------------------------------------

func _next_try() -> void:
	if shootout == null:
		shootout = Shootout.new(config.shootout_rounds, rng.randi_range(0, 1))
	var team: int = shootout.next_team()
	var mates: Array[SkaterState] = []
	for s: SkaterState in skaters:
		if s.team == team and s.id not in extras:
			mates.append(s)
	_start_solo(mates[shootout.tries[team].size() % mates.size()].id, true)


## Clears the ice for one man and puts the puck on his stick at centre.
func _start_solo(shooter: int, for_shootout: bool) -> void:
	solo = Solo.new(shooter, for_shootout, tuning.solo_wait)
	clear_ice_for([shooter])
	var man: SkaterState = skaters[shooter]
	man.pos = Vector2(0.0, -attack_dir(man.team) * tuning.stick_reach)
	man.facing = Vector2(0.0, attack_dir(man.team)).angle()
	phase = Phase.PLAY
	_give_puck(man)
	emit(SimEvent.SOLO_SET, puck.pos, shooter, 0.0, "shootout" if for_shootout else "", man.team)


## Only these stay out there, rested. Everybody else watches along the boards.
func clear_ice_for(staying: Array[int]) -> void:
	star = -1
	glass_out = false
	ice_clear = false
	carried = -1
	if goofy != null:
		goofy.finish()
	Smash.send_in(self)
	GoaliePull.forget(self)
	GoaliePull.at_stop(self)
	var watching: Array[int] = [0, 0]
	for s: SkaterState in skaters:
		s.stand_ready(0.0)
		if s.id in staying:
			s.place = SkaterState.Place.ICE
			s.stamina = 1.0
			s.winded = false
			s.deke_wait = 0.0
		elif s.place != SkaterState.Place.BOX and s.id not in extras:
			# Along the boards in front of his own bench.
			s.place = SkaterState.Place.ASIDE
			s.pos = Vector2(rink.bench_x(-tuning.skater_radius * 2.0), -attack_dir(s.team) * (2.0 + 1.6 * watching[s.team]))
			watching[s.team] += 1
	count_players()
	_reset_puck()
	for g: GoalieState in goalies:
		GoalieBrain.reset(g, self)


## He has to keep going forward, and there are no rebounds.
func _run_solo() -> void:
	if solo.wait > 0.0:
		solo.wait -= DT
		return
	solo.clock += DT
	var dir: float = attack_dir(skaters[solo.shooter].team)
	if puck.carrier != PuckState.NOBODY:
		if solo.clock > tuning.solo_time or puck.pos.z * dir > rink.goal_line_z() + tuning.puck_radius:
			_end_solo(false)
		return
	solo.loose += DT
	skaters[solo.shooter].pickup_wait = tuning.pickup_cooldown
	if puck.vel.z * dir <= 0.0 or puck.pos.z * dir > rink.goal_line_z() + tuning.puck_radius or solo.loose > tuning.solo_shot_time:
		_end_solo(false)


func _end_solo(scored: bool) -> void:
	var was: Solo = solo
	var team: int = skaters[was.shooter].team
	solo = null
	if puck.carrier != PuckState.NOBODY:
		release_puck(skaters[puck.carrier])
	if scored:
		emit(SimEvent.GOAL, puck.pos, was.shooter, puck.vel.length(), "shootout" if was.shootout else "penalty_shot", team)
	var side: float = 1.0 if puck.pos.x >= 0.0 else -1.0
	var corner: Vector2 = rink.nearest_dot(Vector2(side * 0.1, attack_dir(team) * rink.goal_line_z()))
	_stop_play(_goal_time() if scored else tuning.solo_pause, Vector2.ZERO if scored else corner)
	if scored:
		Celly.begin(self, team)
	if was.shootout:
		shootout.tries[team].append(int(scored))
		if config.mode == MatchConfig.Mode.SHOOTOUT:
			score[team] += int(scored)
		elif shootout.winner() >= 0:
			score[shootout.winner()] += 1
	elif scored:
		score[team] += 1
	emit(SimEvent.SOLO_DONE, puck.pos, was.shooter, 0.0, "scored" if scored else "missed", team)


func _stop_play(seconds: float, spot: Vector2) -> void:
	phase = Phase.DEAD
	late_left = 0.0
	dead_timer = seconds if ref.delayed.is_empty() else maxf(seconds, tuning.penalty_pause)
	if goofy != null:
		goofy.at_stop()
	Carry.at_stop(self)
	# Two men put a new pane in before anyone lines up, and whoever is hurt is helped off before that.
	dead_timer += mend_time() + Carry.time(self)
	ice_clear = false
	faceoff_spot = spot
	_stuck_clock = 0.0
	_shot_live = false
	trouble_left = 0.0
	hurt_team = -1
	puck.clear_pass()
	ref.on_stop(self)


## Seconds of the stop that belong to the men who mend the glass, and to anything goofy before that.
func mend_time() -> float:
	var goofing: float = goofy.time(tuning) if goofy != null else 0.0
	return goofing + (tuning.glass_fix_time if glass_out and config.periods > 0 else 0.0)


## Everybody goes to his bench while they work, and comes back for the faceoff.
func _clear_ice() -> void:
	ice_clear = true
	for s: SkaterState in skaters:
		if s.place != SkaterState.Place.BOX:
			s.place = SkaterState.Place.BENCH
			s.stand_ready(0.0)
			s.pos = Vector2(rink.bench_x(rink.box_outside), bench_spot(s).y)
	count_players()


## The gate he leaves by.
func bench_spot(s: SkaterState) -> Vector2:
	return Vector2(rink.bench_x(-tuning.skater_radius * 2.0), -attack_dir(s.team) * (2.0 + 1.6 * (0 if s.id in extras else s.id if s.team == 0 else s.id - config.skaters_team_0)))


## The referee's whistle.
func blow(seconds: float, spot: Vector2, why: String = "") -> void:
	if config.mode == MatchConfig.Mode.DUEL:
		Duel.finish(self, "out")
		return
	if puck.carrier != PuckState.NOBODY:
		release_puck(skaters[puck.carrier])
	emit(SimEvent.WHISTLE, puck.pos, -1, 0.0, why)
	_stop_play(seconds, spot)
	_allow_late_hits()
	Fight.maybe_offer(self)


## Not while somebody is hurt or the glass is out, and nobody ends up over the boards.
func _allow_late_hits() -> void:
	if config.periods > 0 and solo == null and not glass_out and Carry.time(self) == 0.0:
		late_left = tuning.late_hit_time


## 10 to 1 in the last ten seconds of a period while the clock runs, or else 0.
func last_second() -> int:
	return ceili(clock) if phase == Phase.PLAY and config.periods > 0 and solo == null and config.first_to == 0 and clock <= COUNTED_LOUD and not Duel.is_waiting(self) else 0


func _run_clock() -> void:
	if phase != Phase.PLAY or config.periods == 0:
		return
	if config.first_to > 0:
		# No clock to beat: it shows how long they have been at it.
		clock += DT
		return
	clock = maxf(clock - DT, 0.0)
	for sit: Fight.Sitting in sitting:
		sit.left -= DT
	if clock == 0.0:
		_period_over = true
		if puck.carrier != PuckState.NOBODY:
			release_puck(skaters[puck.carrier])
		_stop_play(tuning.period_pause, Vector2.ZERO)
		_allow_late_hits()
		emit(SimEvent.PERIOD_END, puck.pos, -1, float(period))


## Everyone skates in to his place round a dot, and then waits for the drop.
func _set_faceoff(spot: Vector2) -> void:
	phase = Phase.FACEOFF
	star = -1
	faceoff_spot = spot
	faceoff_timer = rng.randf_range(tuning.faceoff_wait_min, tuning.faceoff_wait_max)
	glass_out = false
	ice_clear = false
	carried = -1
	if goofy != null:
		goofy.finish()
	Smash.send_in(self)
	if shifts != null:
		shifts.at_stop(self)
	ref.line_up(self)
	GoaliePull.at_stop(self)
	var homes: PackedVector2Array = _faceoff_homes()
	for s: SkaterState in active:
		var home: Vector2 = homes[s.id]
		var ahead := Vector2(0.0, attack_dir(s.team))
		# He comes from where he was, but only the last few metres of it.
		var from: Vector2 = s.pos - home
		if s.pos == Vector2.ZERO:
			from = -ahead * tuning.faceoff_glide
		elif rink.boards_distance(s.pos) > 0.0:
			from = _on_the_ice(s.pos) - home
		# Never through the other team.
		if from.dot(ahead) > 0.0:
			from.y = 0.0
		s.pos = _on_the_ice(home + from.limit_length(tuning.faceoff_glide))
		if rink.net_between(s.pos, home):
			s.pos = home
		s.stand_ready((home - s.pos).angle() if s.pos.distance_to(home) > 1.0 else ahead.angle())
		s.stamina = minf(s.stamina + tuning.whistle_stamina, 1.0)
		s.winded = false
	_reset_puck()
	puck.pos = on_ice(spot)
	for g: GoalieState in goalies:
		GoalieBrain.reset(g, self)
	emit(SimEvent.FACEOFF_SET, puck.pos)


## Where everyone lines up, by skater.
func _faceoff_homes() -> PackedVector2Array:
	var homes := PackedVector2Array()
	homes.resize(skaters.size())
	var lined_up: Array[int] = [0, 0]
	for s: SkaterState in active:
		var place: int = lined_up[s.team]
		lined_up[s.team] += 1
		var side: float = 1.0 if place % 2 == 1 else -1.0
		var offset := Vector2(side * config.line_spacing * ceilf(place / 2.0),
			tuning.faceoff_gap if place == 0 else config.start_back)
		if place > 0 and place <= config.faceoff_spots.size():
			offset = config.faceoff_spots[place - 1]
		if s.id in extras:
			# Behind the others.
			offset = Vector2(0.0, config.start_back * 2.0)
		homes[s.id] = _on_the_ice(faceoff_spot + offset * Vector2(1.0, -attack_dir(s.team)))
	return homes


func _on_the_ice(at: Vector2) -> Vector2:
	var over: float = rink.boards_distance(at) + tuning.skater_radius
	return at - rink.boards_normal(at) * over if over > 0.0 else at


## The last few metres to the dot, slowing down. True once everyone is there.
func _glide_in() -> bool:
	var homes: PackedVector2Array = _faceoff_homes()
	var there: bool = true
	for s: SkaterState in active:
		var gap: Vector2 = homes[s.id] - s.pos
		var look: float = Vector2(0.0, attack_dir(s.team)).angle()
		if gap.length() < 0.03:
			s.pos = homes[s.id]
			s.vel = Vector2.ZERO
		else:
			there = false
			s.vel = gap.normalized() * minf(gap.length() * 3.2 + 0.5, tuning.faceoff_glide_speed)
			s.pos = s.pos.move_toward(homes[s.id], s.vel.length() * DT)
			if gap.length() > 1.0:
				look = gap.angle()
		s.facing = rotate_toward(s.facing, look, 7.0 * DT)
	return there


## The first centre to press shoot or pass after the drop wins it back to a
## teammate. Pressing early locks you out for a moment.
func _hold_faceoff(inputs: Array[SkaterInput]) -> void:
	if not _glide_in():
		return
	var dropped_before: bool = faceoff_timer <= 0.0
	faceoff_timer -= DT
	if faceoff_timer <= 0.0 and not dropped_before:
		emit(SimEvent.FACEOFF_DROP, puck.pos)
	var winners: Array[SkaterState] = []
	for team: int in 2:
		var s: SkaterState = centre_of(team)
		if s == null:
			continue
		s.pickup_wait = maxf(s.pickup_wait - DT, 0.0)
		var input: SkaterInput = inputs[s.id]
		var pressed: bool = (input.shoot and not s.shoot_was_down) or (input.pass_puck and not s.pass_was_down)
		if pressed and faceoff_timer > 0.0:
			s.pickup_wait = faceoff_timer + tuning.faceoff_jump_penalty
		elif pressed and s.pickup_wait == 0.0:
			winners.append(s)
		elif faceoff_timer < -tuning.faceoff_patience:
			winners.append(s)
	if not winners.is_empty():
		var winner: SkaterState = winners[rng.randi_range(0, winners.size() - 1)]
		_win_faceoff(winner, inputs[winner.id].move.x)


## Straight back to a defender, like a pass. The left stick picks which one.
func _win_faceoff(s: SkaterState, steer: float) -> void:
	var back: float = -attack_dir(s.team)
	var from: Vector2 = puck.flat_pos()
	var mate: SkaterState = _draw_man(s, steer)
	var target: Vector2 = s.pos + Vector2(0.0, back * config.start_back)
	if mate != null:
		target = Passing.lead(from, mate, tuning.faceoff_speed, self)
	var way: Vector2 = (target - from).normalized()
	way = way.rotated(deg_to_rad(rng.randfn(0.0, tuning.faceoff_error))) * tuning.faceoff_speed
	puck.vel = Vector3(way.x, 0.0, way.y)
	puck.last_touch = s.id
	puck.pass_from = s.id
	puck.pass_team = s.team
	puck.pass_target = mate.id if mate != null else PuckState.NOBODY
	for team: int in 2:
		if centre_of(team) != null:
			centre_of(team).pickup_wait = tuning.stripped_wait
	phase = Phase.PLAY
	emit(SimEvent.FACEOFF_WON, puck.pos, s.id, 0.0, "", s.team)
	emit(SimEvent.PASS, puck.pos, s.id, tuning.faceoff_speed, "draw", s.team, puck.pass_target)


## The men furthest back are the defenders. Without a side to go to, the one with more room.
func _draw_man(s: SkaterState, steer: float) -> SkaterState:
	var back: float = -attack_dir(s.team)
	var deepest: float = -INF
	var mates: Array[SkaterState] = []
	for mate: SkaterState in active:
		if mate.team == s.team and mate.id != s.id and mate.id not in extras and not mate.stickless:
			mates.append(mate)
			deepest = maxf(deepest, mate.pos.y * back)
	var best: SkaterState = null
	var most: float = -INF
	for mate: SkaterState in mates:
		if mate.pos.y * back < deepest - tuning.faceoff_back_line:
			continue
		var worth: float = IceSense.opponent_gap(self, mate.pos, s.team)
		if absf(steer) > tuning.faceoff_steer:
			worth = (mate.pos.x - s.pos.x) * signf(steer)
		if worth > most:
			most = worth
			best = mate
	return best


func _play(inputs: Array[SkaterInput]) -> void:
	if held_by >= 0:
		GoalieHold.step(self, inputs)
		if held_by >= 0:
			_rest_puck()
		return
	for s: SkaterState in active:
		if inputs[s.id].call_puck:
			_give_puck(s)
		_update_pass(s, inputs[s.id])
		_update_shot(s, inputs[s.id])
	if puck.carrier == PuckState.NOBODY:
		var before: Vector2 = puck.flat_pos()
		_move_loose_puck()
		if _physics.went_out:
			ref.puck_out(self)
			return
		if _physics.goal_end == 0:
			_try_pickup(before, inputs)
	else:
		_move_carried_puck()
	if _physics.goal_end != 0:
		_score_goal(_physics.goal_end)
	else:
		_goalie_poke()
		_goalie_hold()
	_whistle_stuck_puck()


## A puck resting on top of the net can never be played.
func _whistle_stuck_puck() -> void:
	var stuck: bool = (phase == Phase.PLAY and puck.carrier == PuckState.NOBODY
		and puck.vel.length() < 1.0 and puck.pos.y > tuning.pickup_height)
	_stuck_clock = _stuck_clock + DT if stuck else 0.0
	if _stuck_clock > tuning.stuck_time:
		blow(tuning.freeze_pause, rink.nearest_dot(puck.flat_pos()))


func _update_shot(s: SkaterState, input: SkaterInput) -> void:
	if puck.carrier != s.id:
		s.windup = 0.0
		s.swing = 0.0
		return
	if input.keep_puck and s.swing == 0.0:
		s.windup = 0.0
	elif input.shoot and s.swing == 0.0:
		# A press has to start with the puck, or already be winding up.
		if s.windup > 0.0 or not s.shoot_was_down:
			s.windup += DT
	elif s.windup > 0.0:
		if Shooting.is_slap(s, tuning):
			# The stick has to come down before it gets to the puck.
			s.swing += DT
			if s.swing < tuning.slap_swing_time:
				return
		_shoot(s, input.aim, Shooting.kind_of(s, tuning), input.assist)


func _shoot(s: SkaterState, aim: Vector3, kind: String, assist: bool = false) -> void:
	var gap: float = IceSense.opponent_gap(self, s.pos, s.team)
	var pressure: float = clampf(1.0 - gap / tuning.pressure_distance, 0.0, 1.0)
	release_puck(s)
	_mega = Powers.has(s, Powers.Kind.SHOT)
	puck.vel = Shooting.release(s, puck.pos, aim, kind, pressure, tuning, rng, assist, tuning.power_shot if _mega else 1.0)
	if _mega:
		kind = "mega"
		s.power_left = 0.0
		s.power = Powers.Kind.NONE
	s.windup = 0.0
	s.swing = 0.0
	_shot_live = true
	emit(SimEvent.SHOT, puck.pos, s.id, puck.vel.length(), kind, s.team)


func _update_pass(s: SkaterState, input: SkaterInput) -> void:
	if puck.carrier != s.id or s.windup > 0.0:
		s.pass_charge = 0.0
		s.saucer_charge = 0.0
		return
	# Both go when he lets go, and harder the longer he held it.
	if input.saucer and (s.saucer_charge > 0.0 or not s.saucer_was_down):
		s.saucer_charge += DT
		s.pass_charge = 0.0
	elif s.saucer_charge > 0.0:
		_pass(s, input.aim, Passing.saucer_speed_for(s.saucer_charge, tuning), true)
	elif input.pass_puck:
		if s.pass_charge > 0.0 or not s.pass_was_down:
			s.pass_charge += DT
	elif s.pass_charge > 0.0:
		_pass(s, input.aim, Passing.speed_for(s.pass_charge, tuning), false)


func _pass(s: SkaterState, aim: Vector3, speed: float, saucer: bool) -> void:
	var mate: SkaterState = Passing.pick_receiver(self, s, aim)
	var target := Vector2(aim.x, aim.z)
	if mate != null:
		target = Passing.lead(puck.flat_pos(), mate, speed, self)
	release_puck(s)
	s.pass_charge = 0.0
	s.saucer_charge = 0.0
	puck.vel = Passing.release(puck.pos, target, speed, saucer, tuning, rng, Skills.edge(s.skills, Skills.Skater.PASSING, tuning))
	puck.pass_from = s.id
	puck.pass_team = s.team
	puck.pass_target = mate.id if mate != null else PuckState.NOBODY
	puck.lobbed = saucer
	emit(SimEvent.PASS, puck.pos, s.id, speed, "saucer" if saucer else "pass", s.team, puck.pass_target)


func _move_loose_puck() -> void:
	var blockers: Array[SkaterState] = []
	for s: SkaterState in active:
		# A pass by his own team he takes with his stick, not with his shins, whoever it is for.
		if s.pickup_wait <= 0.0 and (not pass_coming_to(s) or s.fumble_left > 0.0 or s.stickless):
			blockers.append(s)
	_physics.move(puck, DT, tick_count, blockers, goalies)
	_report_hits()


func _report_hits() -> void:
	var knocked: GoalieState = null
	var knock: float = 0.0
	var glass: SimEvent = null
	for hit: SimEvent in _physics.hits:
		if hit.type == SimEvent.SAVE:
			# One shot is at most one save, however often it bounces off him.
			if not _shot_live:
				hit.type = SimEvent.GOALIE_TOUCH
			else:
				knocked = goalies[hit.team]
				knock = hit.power
			_shot_live = false
		elif hit.type == SimEvent.BODY:
			_drop_off(skaters[hit.skater])
		elif hit.type == SimEvent.GLASS:
			glass = hit
		events.append(hit)
	if knocked != null and _physics.goal_end == 0:
		Smash.shot_at_goalie(self, knocked, knock, _mega)
	if glass != null:
		Smash.shot_at_glass(self, glass.pos, glass.power, _mega)


## It hit him somewhere other than the stick. He has to find it first.
func _drop_off(s: SkaterState) -> void:
	s.fumble_left = tuning.body_drop_wait
	puck.last_touch = s.id
	if puck.pass_team != s.team:
		puck.clear_pass()


## The carried puck chases the blade instead of being glued to it, and still
## collides with everything, so it can be knocked or dragged off the stick.
func _move_carried_puck() -> void:
	var s: SkaterState = skaters[puck.carrier]
	var spot: Vector2 = _carry_spot(s)
	# His own speed carries it along, except round the corner of a net, where that would press it into the netting.
	var along: Vector2 = Vector2.ZERO if _round_corner else s.vel
	var chase: Vector2 = along + (spot - puck.flat_pos()) * (tuning.deke_tightness if s.deke_left > 0.0 else tuning.carry_tightness)
	puck.vel = Vector3(chase.x, puck.vel.y, chase.y)
	var before: Vector3 = puck.pos
	_physics.move(puck, DT, tick_count, [], goalies)
	if _physics.goal_end != 0 and float(_physics.goal_end) == -attack_dir(s.team):
		# Nobody drags the puck into his own net. It stops on the line instead.
		_physics.goal_end = 0
		puck.pos = before
		lose_puck(s)
		puck.vel = Vector3.ZERO
		return
	# Pulled in by the boards or round a net it lags a little, and that is fine
	# as long as he could still reach it.
	var free: bool = spot == Skating.blade(s, tuning)
	var far: float = puck.flat_pos().distance_to(spot if free else s.pos)
	if far <= tuning.lose_distance + (0.0 if free else tuning.stick_reach * Powers.size_of(s, tuning)):
		s.gather_left = 0.0
	elif s.gather_left == 0.0:
		lose_puck(s)


## Where he wants the puck: on his blade, or pulled in to where there is room when
## the blade is over the boards or through the side of a net.
func _carry_spot(s: SkaterState) -> Vector2:
	var blade: Vector2 = Skating.blade(s, tuning)
	var room: float = tuning.puck_radius * 1.5
	var over: float = rink.boards_distance(blade) + room
	if over > 0.0:
		blade -= rink.boards_normal(blade) * over
	if rink.net_between(s.pos, blade):
		blade = _short_of_net(s.pos, blade, room)
	_round_corner = rink.net_between(puck.flat_pos(), blade)
	if _round_corner:
		# The puck is round the corner from the stick, so it goes by way of the corner.
		return rink.net_corner(puck.flat_pos(), s.pos, room)
	return blade


## The last spot on the way that is still clear of the netting.
func _short_of_net(from: Vector2, to: Vector2, room: float) -> Vector2:
	var clear: float = 0.0
	var blocked: float = 1.0
	for i: int in 8:
		var middle: float = (clear + blocked) * 0.5
		if rink.net_between(from, from.lerp(to, middle)):
			blocked = middle
		else:
			clear = middle
	return from.lerp(to, clear).move_toward(from, room)


## A stick near a loose puck. Slow pucks and good passes stick to it. The faster
## it comes, the more likely it jumps off or slips by.
func _try_pickup(before: Vector2, inputs: Array[SkaterInput]) -> void:
	if puck.pos.y > maxf(tuning.pickup_height, tuning.receive_height):
		return
	var best: SkaterState = null
	var best_gap: float = INF
	var best_spot := Vector2.ZERO
	var speed := Vector2(puck.vel.x, puck.vel.z)
	for s: SkaterState in active:
		if s.pickup_wait > 0.0 or s.fumble_left > 0.0 or s.stun_left > 0.0 or s.lifted_left > 0.0 or s.stickless:
			continue
		var meant: bool = puck.pass_target == s.id
		if puck.pos.y > (tuning.receive_height if meant else tuning.saucer_clear if puck.lobbed else tuning.pickup_height):
			continue
		var closing: float = (speed - s.vel).length()
		if closing > (tuning.receive_max_speed if meant else tuning.pickup_max_speed):
			continue
		# Nobody gets in the way of a shot by his own team.
		if _shot_live and closing > tuning.intercept_speed and skaters[puck.last_touch].team == s.team:
			continue
		var reach: float = (tuning.saucer_radius if puck.lobbed else tuning.receive_radius) if meant else lerpf(tuning.pickup_radius, tuning.intercept_radius,
			clampf(inverse_lerp(tuning.intercept_speed, tuning.intercept_hard_speed, closing), 0.0, 1.0))
		var blade: Vector2 = Skating.blade(s, tuning)
		if pass_coming_to(s) or closing <= tuning.intercept_speed:
			# His own pass or a slow one at his feet counts too: anywhere along the stick will do.
			blade = Geometry2D.get_closest_point_to_segment(puck.flat_pos(), s.pos, blade)
		# The whole path this tick counts, so a crisp pass never skips a stick.
		var spot: Vector2 = Geometry2D.get_closest_point_to_segment(blade, before, puck.flat_pos())
		var gap: float = spot.distance_to(blade)
		if gap < minf(best_gap, reach) and not rink.net_between(spot, s.pos):
			best_gap = gap
			best = s
			best_spot = spot
	if best == null:
		return
	var input: SkaterInput = inputs[best.id]
	var hits_it: bool = pass_coming_to(best) and (input.shoot or best.early_shot > 0.0)
	if not hits_it and rng.randf() > _holds_on(best, speed - best.vel):
		_knock_off_stick(best, best_spot)
		return
	puck.pos.x = best_spot.x
	puck.pos.z = best_spot.y
	_take_puck(best, input)


## How likely he is to keep a puck coming at him this fast.
func _holds_on(s: SkaterState, coming: Vector2) -> float:
	var speed: float = coming.length()
	var holds: float
	if pass_coming_to(s):
		holds = lerpf(1.0, tuning.receive_hard_chance,
			clampf(inverse_lerp(tuning.receive_easy_speed, tuning.receive_max_speed, speed), 0.0, 1.0))
	else:
		speed *= 1.0 + tuning.behind_penalty * maxf(coming.normalized().dot(s.facing_dir()), 0.0)
		holds = lerpf(1.0, tuning.intercept_chance,
			clampf(inverse_lerp(tuning.intercept_speed, tuning.intercept_hard_speed, speed), 0.0, 1.0))
	return 1.0 - (1.0 - holds) * (1.0 - Skills.edge(s.skills, Skills.Skater.HANDS, tuning) * tuning.skill_hands)


## It jumps off his stick, or gets past it. Either way he had his one try.
func _knock_off_stick(s: SkaterState, spot: Vector2) -> void:
	var meant: bool = puck.pass_target == s.id
	s.fumble_left = tuning.bobble_wait
	if not meant and rng.randf() < tuning.stick_miss_chance:
		return
	var off: Vector2 = Vector2(puck.vel.x, puck.vel.z) - s.vel
	var power: float = off.length()
	var turn: float = deg_to_rad(tuning.bobble_angle if meant else tuning.deflect_angle)
	off = off.rotated(rng.randf_range(-turn, turn)) * (tuning.bobble_keep if meant else tuning.deflect_keep)
	puck.pos.x = spot.x
	puck.pos.z = spot.y
	puck.vel = Vector3(s.vel.x + off.x, rng.randf_range(0.0, tuning.bobble_hop), s.vel.y + off.y)
	puck.last_touch = s.id
	if not meant:
		puck.clear_pass()
		_shot_live = false
	emit(SimEvent.TOUCH, puck.pos, s.id, power, "bobble" if meant else "deflect", s.team)


func _take_puck(s: SkaterState, input: SkaterInput) -> void:
	var from: int = puck.pass_from
	var completed: bool = pass_coming_to(s)
	var one_timer: bool = completed and ((input.shoot and s.shoot_was_down) or s.early_shot > 0.0)
	var one_touch: bool = completed and s.early_pass > 0.0
	s.early_shot = 0.0
	s.early_pass = 0.0
	s.gather_left = tuning.gather_time
	puck.carrier = s.id
	puck.last_touch = s.id
	puck.clear_pass()
	_shot_live = false
	emit(SimEvent.PICKUP, puck.pos, s.id, 0.0, "", s.team)
	if completed:
		emit(SimEvent.PASS_DONE, puck.pos, from, 0.0, "", s.team, s.id)
	if one_timer:
		_shoot(s, input.aim, "one_timer", input.assist)
	elif one_touch:
		# Leaves as soon as the button is up.
		s.pass_charge = DT


## In tight, the goalie jabs at a puck an opponent is carrying.
func _goalie_poke() -> void:
	if puck.carrier == PuckState.NOBODY:
		return
	var foe: SkaterState = skaters[puck.carrier]
	for g: GoalieState in goalies:
		if g.team == foe.team or g.knocked_left > 0.0 or not g.in_net() or absf(puck.pos.z) > rink.goal_line_z():
			continue
		if puck.flat_pos().distance_to(g.pos) > tuning.goalie_poke_reach or g.pos.y * puck.pos.z < 0.0:
			continue
		var chance: float = levels[g.team].goalie_poke_rate * DT
		if foe.deke_left > 0.0:
			chance *= tuning.deke_steal_factor
		if rng.randf() < chance:
			var way: Vector2 = (puck.flat_pos() - g.pos).normalized().rotated(rng.randf_range(-0.8, 0.8))
			# Never towards his own goal line.
			way = Vector2(way.x, -absf(way.y) * g.end)
			lose_puck(foe)
			foe.pickup_wait = tuning.stripped_wait
			puck.vel = Vector3(way.x, 0.0, way.y) * tuning.poke_speed
			emit(SimEvent.POKE, puck.pos, -1, tuning.poke_speed, "won", g.team, foe.id)


## Glove saves, smothered shots and covering loose pucks.
func _goalie_hold() -> void:
	for hit: SimEvent in _physics.hits:
		if puck.carrier != PuckState.NOBODY or hit.type != SimEvent.SAVE or goalies[hit.team].knocked_left > 0.0:
			continue
		var chance: float = 0.0
		if hit.detail == "glove":
			chance = tuning.glove_catch_chance
		elif hit.detail == "body":
			chance = tuning.body_hold_chance
		if rng.randf() < chance:
			_catch(goalies[hit.team])
			return
	for g: GoalieState in goalies:
		var reachable: bool = (puck.carrier == PuckState.NOBODY and g.knocked_left == 0.0 and g.in_net()
			and puck.flat_pos().distance_to(g.pos) < tuning.cover_reach
			and puck.pos.y < tuning.pickup_height
			and absf(puck.pos.z) < rink.goal_line_z()
			and puck.vel.length() < tuning.cover_max_speed)
		g.cover_clock = g.cover_clock + DT if reachable else 0.0
		if g.cover_clock > tuning.cover_time:
			_catch(g)
			return


## He has it. In a match he may pass it on.
func _catch(g: GoalieState) -> void:
	g.cover_clock = 0.0
	if solo != null:
		held_by = g.team
		_end_solo(false)
	elif config.mode == MatchConfig.Mode.DUEL:
		held_by = g.team
		Duel.finish(self, "saved")
	elif config.periods > 0 and count_of(g.team) > 0:
		_shot_live = false
		GoalieHold.start(self, g)
	else:
		held_by = g.team
		cover(g)


## Down on top of it, and the whistle goes.
func cover(g: GoalieState) -> void:
	_stop_play(tuning.freeze_pause, rink.nearest_dot(Vector2(g.pos.x if absf(g.pos.x) > 0.05 else 0.1, g.pos.y)))
	_allow_late_hits()
	emit(SimEvent.FREEZE, puck.pos, -1, 0.0, "", g.team)
	Fight.maybe_offer(self)


func release_puck(s: SkaterState) -> void:
	puck.carrier = PuckState.NOBODY
	puck.last_touch = s.id
	s.pickup_wait = tuning.pickup_cooldown
	s.deke_left = 0.0
	puck.clear_pass()
	_shot_live = false


func lose_puck(s: SkaterState) -> void:
	release_puck(s)
	s.windup = 0.0
	s.pass_charge = 0.0
	s.saucer_charge = 0.0
	s.protecting = false
	puck.vel = puck.vel.limit_length(tuning.fumble_speed)
	emit(SimEvent.PUCK_LOST, puck.pos, s.id)


func _give_puck(s: SkaterState) -> void:
	var spot: Vector2 = Skating.blade(s, tuning)
	# Keep it on the ice side of the boards and in front of the skater's chest.
	if rink.boards_distance(spot) > -tuning.puck_radius or rink.net_between(spot, s.pos):
		spot = s.pos
	held_by = -1
	puck.pos = on_ice(spot)
	puck.vel = Vector3.ZERO
	puck.carrier = s.id
	puck.last_touch = s.id
	s.pickup_wait = 0.0
	puck.clear_pass()
	emit(SimEvent.PUCK_RESET, puck.pos, s.id)


func _score_goal(end: int) -> void:
	var team: int = 0 if attack_dir(0) == float(end) else 1
	if solo != null:
		_end_solo(team == skaters[solo.shooter].team)
		return
	if config.mode == MatchConfig.Mode.DUEL:
		Duel.goal(self, team)
		return
	ref.on_goal(self, team)
	GoaliePull.forget(self)
	score[team] += 1
	if puck.carrier != PuckState.NOBODY:
		release_puck(skaters[puck.carrier])
	emit(SimEvent.GOAL, puck.pos, puck.last_touch, puck.vel.length(), "", team)
	_stop_play(_goal_time(), Vector2.ZERO)
	Celly.begin(self, team)


## Whether a shot is on its way that nobody has stopped yet.
func shot_is_live() -> bool:
	return _shot_live and puck.carrier == PuckState.NOBODY


## Long enough for the celebration. Practice goes straight on.
func _goal_time() -> float:
	return tuning.goal_pause + (tuning.celly_time if config.periods > 0 else 0.0)


func _reset_puck() -> void:
	puck.pos = on_ice(Vector2.ZERO)
	puck.vel = Vector3.ZERO
	puck.carrier = PuckState.NOBODY
	puck.last_touch = PuckState.NOBODY
	puck.clear_pass()
	held_by = -1
	_shot_live = false
	for g: GoalieState in goalies:
		g.forget(puck)
	emit(SimEvent.PUCK_RESET, puck.pos)


func _add_team(team: int, count: int, config: MatchConfig) -> void:
	for i: int in count:
		var s := SkaterState.new()
		s.id = skaters.size()
		s.team = team
		s.man = i
		var across: float = (float(i) - float(count - 1) * 0.5) * config.line_spacing
		s.pos = Vector2(across, -attack_dir(team) * config.start_back)
		s.facing = Vector2(0.0, attack_dir(team)).angle()
		skaters.append(s)
		_brains.append(SkaterBrain.new())
		meet_tick.append(-1)
		meet_spot.append(Vector3.ZERO)


func _add_extra(team: int) -> void:
	var s := SkaterState.new()
	s.id = skaters.size()
	s.team = team
	s.man = roster_of(team)
	s.place = SkaterState.Place.BENCH
	s.pos = Vector2(rink.bench_x(rink.box_outside), -attack_dir(team) * 2.0)
	extras.append(s.id)
	skaters.append(s)
	_brains.append(SkaterBrain.new())
	meet_tick.append(-1)
	meet_spot.append(Vector3.ZERO)


## Who shoots left, as places on each team's roster.
func set_lefties(both: Array[PackedInt32Array]) -> void:
	lefties = both
	for s: SkaterState in skaters:
		put_man(s, s.man)


## How good everybody is. Each team's list has one PackedInt32Array for every place
## on its roster, and the goalies come separately.
func set_skills(both: Array[Array], keepers: Array[PackedInt32Array]) -> void:
	skills = both
	_ready_goalies(keepers)
	for s: SkaterState in skaters:
		put_man(s, s.man)


## The lines of both teams, by spot: see Shifts. Call it after the skills are in.
func set_lines(both: Array[Array]) -> void:
	shifts = Shifts.new(self, both)


func _ready_goalies(keepers: Array[PackedInt32Array]) -> void:
	_keepers.clear()
	for g: GoalieState in goalies:
		_keepers.append(Skills.goalie_level(levels[g.team], keepers[g.team], tuning, ai.goalie_help if ai != null else 0.0))


func skills_of(team: int, man: int) -> PackedInt32Array:
	return skills[team][man] if not skills.is_empty() and man < skills[team].size() else PackedInt32Array()


## This man from the roster plays as that skater from now on.
func put_man(s: SkaterState, man: int) -> void:
	s.man = man
	s.stickless = false
	s.left = not lefties.is_empty() and man in lefties[s.team]
	s.skills = skills_of(s.team, man)


func on_ice(p: Vector2) -> Vector3:
	return Vector3(p.x, tuning.puck_half_height, p.y)


func emit(type: StringName, pos: Vector3, skater: int = -1, power: float = 0.0, detail: String = "",
		team: int = -1, other: int = -1) -> void:
	events.append(SimEvent.new(type, tick_count, pos, skater, power, detail, team, other))
