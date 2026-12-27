class_name NetMatch
extends RefCounted
## A host and a friend playing each other inside one program, on a pretend clock,
## so ten minutes of bad internet take seconds. Both "humans" are AI brains that
## only see what their own screen shows.

var host: HostLink
var friend: JoinLink
var tuning: NetTuning
var bad: BadNet
var sim: MatchSim
var view: MatchSim
var host_seat: HumanSeat
var friend_seat: HumanSeat
var now: float = 0.0
var stats := MatchStats.new()
var friend_stats := MatchStats.new()
## New presses made by the friend, and seen by the host.
var pressed: Array[int] = [0, 0, 0, 0, 0, 0, 0]
var arrived: Array[int] = [0, 0, 0, 0, 0, 0, 0]
## Events each side has shown, as text, to compare.
var host_events := PackedStringArray()
var friend_events := PackedStringArray()
## Furthest the friend's own skater and puck moved on his screen in one tick beyond their speed.
var jumps: Array[float] = []
var puck_jumps: Array[float] = []
## Host positions by tick, for comparing.
var truth: Dictionary[int, PackedVector2Array] = {}
var worst_desync: float = 0.0
var compared: int = 0
var problems := PackedStringArray()
var play_ticks: int = 0
var switching: bool = true
## As GameSettings.rules().
var rules: Array[int] = []
var _was_pressed: Array[bool] = [false, false, false, false, false, false]
var _host_down: Array[bool] = [false, false, false, false, false, false]
var _rng := RandomNumberGenerator.new()


func _init(ping: float, jitter: float, loss: float, mode: Link.Mode = Link.Mode.VERSUS, seed_value: int = 1,
		p_rules: Array[int] = GameSettings.new().rules(), star: CreatedPlayer = null) -> void:
	rules = p_rules
	_rng.seed = seed_value
	tuning = (load("res://tuning/net.tres") as NetTuning).duplicate() as NetTuning
	tuning.fake_ping = ping
	tuning.fake_jitter = jitter
	tuning.fake_loss = loss
	var ends: Array[LoopTransport] = LoopTransport.pair()
	bad = BadNet.new(ends[1], tuning, seed_value)
	host = HostLink.new(ends[0], tuning)
	friend = JoinLink.new(bad, tuning)
	friend.failed.connect(func(why: String) -> void: problems.append(why))
	friend.match_offered.connect(_build_friend)
	host.code = 77
	friend.code = 77
	friend.star = star
	for i: int in 120:
		wait()
	if not host.connected:
		problems.append("never connected")
		return
	var config: MatchConfig = GameSettings.config_for(4, rules)
	sim = MatchSim.new(load(config.rink_file) as RinkSpec, load("res://tuning/sim.tres") as SimTuning, config,
		seed_value, _levels(), load(config.ai_file) as AiTuning)
	host_seat = HumanSeat.new(0, sim.centre_of(0).id)
	friend_seat = HumanSeat.new(1 if mode == Link.Mode.VERSUS else 0, sim.centre_of(1).id)
	if mode == Link.Mode.COOP:
		HumanSeat.share(host_seat, friend_seat, sim)
	host.start_match(mode, League.Matchup.new(), 4, 1, rules, config, sim.tuning)
	for i: int in 120:
		wait()
	host.set_ready()
	if friend.playback == null:
		problems.append("the match never started")
		return
	friend.set_ready()
	for i: int in 120:
		wait()


## Time passes but nobody plays.
func wait() -> void:
	now += 1000.0 / 60.0
	host.poll(now)
	friend.poll(now)


func tick() -> void:
	wait()
	_tick_host()
	_tick_friend()


func _tick_host() -> void:
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	inputs[host_seat.skater] = null
	var order: PressReader.Order = host.take_order()
	if order != null:
		if order.switched:
			arrived[InputFrame.Press.SWITCH] += 1
			friend_seat.switch_player(sim)
		for i: int in InputFrame.BUTTONS:
			arrived[i] += int(order.down[i] and not _host_down[i])
			_host_down[i] = order.down[i]
		var theirs: SkaterInput = order.input()
		friend_seat.assist(theirs, sim)
		inputs[friend_seat.skater] = theirs
	sim.tick(inputs)
	host_seat.follow_play(sim)
	friend_seat.follow_play(sim)
	stats.update(sim)
	for e: SimEvent in sim.events:
		host_events.append(_name(e, null))
	host.after_tick(sim, [host_seat.skater, friend_seat.skater])
	play_ticks += int(sim.phase == MatchSim.Phase.PLAY)
	var spots := PackedVector2Array()
	for s: SkaterState in sim.skaters:
		spots.append(s.pos)
	spots.append(sim.puck.flat_pos())
	truth[sim.tick_count] = spots
	truth.erase(sim.tick_count - 200)


func _tick_friend() -> void:
	var me: int = friend.seat_now().skater
	var input: SkaterInput = _think(me)
	var switched: bool = switching and _rng.randf() < 0.01
	pressed[InputFrame.Press.SWITCH] += int(switched)
	var down: Array[bool] = [input.shoot, input.pass_puck, input.saucer, input.deke, input.toe_drag, input.spin]
	for i: int in InputFrame.BUTTONS:
		pressed[i] += int(down[i] and not _was_pressed[i])
	_was_pressed = down
	var before: Vector2 = view.skaters[me].pos
	var puck_before: Vector3 = view.puck.pos
	friend.step(input, switched)
	friend_stats.update(view)
	var placed: bool = false
	for e: SimEvent in view.events:
		friend_events.append(_name(e, friend.side))
		placed = placed or e.type == SimEvent.FACEOFF_SET
	if view.phase == MatchSim.Phase.PLAY and not placed:
		if friend.seat_now().skater == me:
			jumps.append(maxf(before.distance_to(view.skaters[me].pos) - view.skaters[me].vel.length() / 60.0, 0.0))
		puck_jumps.append(maxf(puck_before.distance_to(view.puck.pos) - view.puck.vel.length() / 60.0, 0.0))
	_compare()


## The newest snapshot has to say the same as the host's real state on that tick.
func _compare() -> void:
	var n: Snapshot = friend.playback.newest
	if n == null or not truth.has(n.tick):
		return
	compared += 1
	var spots: PackedVector2Array = truth[n.tick]
	for i: int in sim.skaters.size():
		worst_desync = maxf(worst_desync, n.skaters[friend.side.skater(i)].pos.distance_to(friend.side.flat(spots[i])))
	worst_desync = maxf(worst_desync, n.puck.flat_pos().distance_to(friend.side.flat(spots[-1])))


## Plays from what is on the friend's own screen.
func _think(me: int) -> SkaterInput:
	if friend.playback.newest == null:
		return SkaterInput.new()
	view.plans[0].update(view)
	var input: SkaterInput = view._brains[me].think(view, view.skaters[me])
	if view.fight != null and view.fight.stage == Fight.Stage.OFFER:
		# He answers for his man, whoever he is skating as himself.
		for m: Fight.Man in view.fight.men:
			input.protect = input.protect or (view.skaters[m.id].team == 0 and m.will and view.fight.clock < 2.0)
	return input


func _build_friend(offer: JoinLink.Offer) -> void:
	var real: MatchConfig = GameSettings.config_for(offer.minutes, offer.rules)
	friend.side = Side.new(offer.mode == Link.Mode.VERSUS, [real.skaters_team_0, real.skaters_team_1])
	var config: MatchConfig = friend.side.config(real)
	view = _copy(config, offer.tuning)
	var ahead: MatchConfig = config.duplicate() as MatchConfig
	ahead.ref_strictness = 0.0
	ahead.offside = false
	ahead.icing = false
	friend.begin(view, _copy(ahead, offer.tuning), _copy(config, offer.tuning))


func _copy(config: MatchConfig, sim_tuning: SimTuning) -> MatchSim:
	return MatchSim.new(load(config.rink_file) as RinkSpec, sim_tuning, config, 1, _levels(),
		load(config.ai_file) as AiTuning)


static func _levels() -> Array[AiLevel]:
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	return [pro, pro]


## As the host would call it.
static func _name(e: SimEvent, side: Side) -> String:
	if side == null:
		return "%d %s %s %d %d %d" % [e.tick, e.type, e.detail, e.skater, e.other, e.team]
	return "%d %s %s %d %d %d" % [e.tick, e.type, e.detail, _back(e.skater, side), _back(e.other, side), side.team(e.team)]


static func _back(id: int, side: Side) -> int:
	for i: int in side.count():
		if side.skater(i) == id:
			return i
	return -1


static func share_of(values: Array[float], part: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	return sorted[mini(int(sorted.size() * part), sorted.size() - 1)]
