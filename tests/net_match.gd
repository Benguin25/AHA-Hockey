class_name NetMatch
extends RefCounted
## A host and one to three friends in one game inside one program, on a pretend clock,
## so ten minutes of bad internet take seconds. All the "humans" are AI brains that
## only see what their own screen shows.


const SWITCH_GAP: int = 10

## A friend's screen moved on one tick.
signal shown(pal: Pal)


## One friend: his end of the connection and what his screen shows.
class Pal:
	extends RefCounted
	var link: JoinLink
	var tuning: NetTuning
	var bad: BadNet
	var view: MatchSim
	var stats := MatchStats.new()
	## New presses made by him, and seen by the host.
	var pressed: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
	var arrived: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
	## Events he was shown, as text, to compare.
	var events := PackedStringArray()
	## Furthest his own skater and the puck moved on his screen in one tick beyond their speed.
	var jumps: Array[float] = []
	var puck_jumps: Array[float] = []
	var worst_desync: float = 0.0
	var compared: int = 0
	## Milliseconds from his keys to the host, and how far behind he sees everybody else.
	var key_delay: Array[float] = []
	var view_delay: Array[float] = []
	var gone: bool = false
	## Plays nothing for now, as if his PC hangs.
	var frozen: bool = false
	## Ticks since he last switched. Two presses a few ticks apart with a message lost in between
	## count as one, and nobody's thumb is that fast.
	var since_switch: int = SWITCH_GAP
	var _was_pressed: Array[bool] = [false, false, false, false, false, false, false]
	var _host_down: Array[bool] = [false, false, false, false, false, false, false]


var host: HostLink
var pals: Array[Pal] = []
## The first friend, where there is only one.
var friend: JoinLink:
	get:
		return pals[0].link
var view: MatchSim:
	get:
		return pals[0].view
var friend_stats: MatchStats:
	get:
		return pals[0].stats
var tuning: NetTuning:
	get:
		return pals[0].tuning
var bad: BadNet:
	get:
		return pals[0].bad
var friend_seat: HumanSeat:
	get:
		return seats[1]
var host_seat: HumanSeat:
	get:
		return seats[0]
var sim: MatchSim
## In the order of the host's crew.
var seats: Array[HumanSeat] = []
var now: float = 0.0
var stats := MatchStats.new()
var host_events := PackedStringArray()
## Host positions by tick, for comparing.
var truth: Dictionary[int, PackedVector2Array] = {}
var problems := PackedStringArray()
var play_ticks: int = 0
## Ticks on which two humans had the same skater, or one of the other team.
var shared: int = 0
## Bytes of each snapshot message to each friend.
var sizes: Array[float] = []
var switching: bool = true
## As GameSettings.rules().
var rules: Array[int] = []
var _rng := RandomNumberGenerator.new()


func _init(ping: float, jitter: float, loss: float, mode: Link.Mode = Link.Mode.VERSUS, seed_value: int = 1,
		p_rules: Array[int] = GameSettings.new().rules(), star: CreatedPlayer = null, sides: Array[int] = []) -> void:
	rules = p_rules
	_rng.seed = seed_value
	if sides.is_empty():
		sides = [1 if mode == Link.Mode.VERSUS else 0]
	var hall: LoopTransport = LoopTransport.hall()
	host = HostLink.new(hall, load("res://tuning/net.tres") as NetTuning)
	host.code = 77
	host.friend_left.connect(_on_left)
	host.friend_back.connect(_on_back)
	var setup := LobbySetup.new()
	setup.rules = rules
	setup.mode = mode
	host.propose(setup)
	for i: int in sides.size():
		var pal := Pal.new()
		pal.tuning = (load("res://tuning/net.tres") as NetTuning).duplicate() as NetTuning
		pal.tuning.fake_ping = ping
		pal.tuning.fake_jitter = jitter
		pal.tuning.fake_loss = loss
		pal.bad = BadNet.new(hall.let_in(), pal.tuning, seed_value + i)
		pal.link = JoinLink.new(pal.bad, pal.tuning)
		pal.link.name_here = "PAL%d" % (i + 1)
		pal.link.failed.connect(func(why: String) -> void: problems.append(why))
		pal.link.match_offered.connect(_build_friend.bind(i))
		pal.link.code = 77
		if i == 0:
			pal.link.star = star
		pals.append(pal)
		for k: int in 120:
			wait()
		if pal.link.myself.team != sides[i]:
			pal.link.ask_side(sides[i])
		for k: int in 60:
			wait()
	if host.people.size() != sides.size() + 1:
		problems.append("only %d are in" % host.people.size())
		return
	for i: int in sides.size():
		if host.people[i + 1].team != sides[i]:
			problems.append("friend %d is on side %d" % [i + 1, host.people[i + 1].team])
	var config: MatchConfig = GameSettings.config_for(4, rules)
	sim = MatchSim.new(load(config.rink_file) as RinkSpec, load("res://tuning/sim.tres") as SimTuning, config,
		seed_value, _levels(), load(config.ai_file) as AiTuning)
	host.start_match(League.Matchup.new(), 4, 1, 0, 0, rules, config, sim.tuning)
	for who: Person in host.crew:
		seats.append(HumanSeat.new(who.team, 0))
	HumanSeat.share(seats, sim)
	for i: int in 120:
		wait()
	host.set_ready()
	for pal: Pal in pals:
		if pal.link.playback == null:
			problems.append("the match never started")
			return
		pal.link.set_ready()
	for i: int in 120:
		wait()


## Time passes but nobody plays.
func wait() -> void:
	now += 1000.0 / 60.0
	host.poll(now)
	for pal: Pal in pals:
		if not pal.gone and not pal.frozen:
			pal.link.poll(now)


func tick() -> void:
	wait()
	_tick_host()
	for i: int in pals.size():
		if not pals[i].gone and not pals[i].frozen:
			_tick_friend(i)


## His line breaks without a word. The host may not know for a while.
func break_line(which: int) -> void:
	pals[which].gone = true
	for g: Guest in host.guests:
		if g.person == host.crew[which + 1]:
			g.net.state = Transport.State.CLOSED
			(g.net as LoopTransport).other = null


## A new line and his old ticket.
func come_back(which: int) -> void:
	var pal: Pal = pals[which]
	var ticket: int = pal.link.myself.ticket
	pal.bad = BadNet.new((host.net as LoopTransport).let_in(), pal.tuning, 99)
	pal.link = JoinLink.new(pal.bad, pal.tuning)
	pal.link.name_here = "PAL%d" % (which + 1)
	pal.link.code = 77
	pal.link.myself.ticket = ticket
	pal.link.failed.connect(func(why: String) -> void: problems.append(why))
	pal.link.match_offered.connect(_build_friend.bind(which))
	pal.events.clear()
	pal.gone = false
	pal.frozen = true
	for i: int in 60:
		pal.link.poll(now)
		tick()
	pal.link.set_ready()
	pal.frozen = false


func _on_back(who: Person) -> void:
	var seat: HumanSeat = seats[host.crew.find(who)]
	seat.come_back(sim)
	var ids: Array[int] = []
	for one: HumanSeat in seats:
		ids.append(-1 if one.gone else one.skater)
	host.show_now(sim, ids, who)


func _on_left(who: Person, _why: String) -> void:
	var at: int = host.crew.find(who)
	if at >= 0 and at < seats.size():
		seats[at].gone = true


func _tick_host() -> void:
	var inputs: Array[SkaterInput] = []
	inputs.resize(sim.skaters.size())
	var orders: Array[PressReader.Order] = host.take_orders()
	for i: int in orders.size():
		var order: PressReader.Order = orders[i]
		if order == null:
			continue
		var pal: Pal = pals[i - 1]
		pal.key_delay.append((pal.link._own_tick - order.number) * 1000.0 / 60.0)
		if order.switched:
			pal.arrived[InputFrame.Press.SWITCH] += 1
			seats[i].switch_player(sim)
	for i: int in orders.size():
		var order: PressReader.Order = orders[i]
		if order == null:
			continue
		var pal: Pal = pals[i - 1]
		for k: int in InputFrame.BUTTONS:
			pal.arrived[k] += int(order.down[k] and not pal._host_down[k])
			pal._host_down[k] = order.down[k]
		var theirs: SkaterInput = order.input()
		seats[i].assist(theirs, sim)
		inputs[seats[i].skater] = theirs
	sim.tick(inputs)
	var ids: Array[int] = []
	for seat: HumanSeat in seats:
		seat.follow_play(sim)
	for i: int in seats.size():
		ids.append(-1 if seats[i].gone else seats[i].skater)
		if not seats[i].gone:
			shared += int(ids.find(ids[i]) != i) + int(sim.skaters[ids[i]].team != seats[i].team)
	stats.update(sim)
	for e: SimEvent in sim.events:
		host_events.append(_name(e, null))
	host.after_tick(sim, ids)
	if sim.tick_count % int(host.tuning.send_every) == 0:
		_weigh(ids)
	play_ticks += int(sim.phase == MatchSim.Phase.PLAY)
	var spots := PackedVector2Array()
	for s: SkaterState in sim.skaters:
		spots.append(s.pos)
	spots.append(sim.puck.flat_pos())
	truth[sim.tick_count] = spots
	truth.erase(sim.tick_count - 200)


## What was just sent to each of them.
func _weigh(ids: Array[int]) -> void:
	var body := Packet.new()
	body.put_u16(0)
	Snapshot.write(body, sim, ids, 0, 0)
	for g: Guest in host.guests:
		if g.is_playing():
			var p: Packet = Packet.from(body.bytes.duplicate())
			g.mail.write(p)
			sizes.append(p.bytes.size())


func _tick_friend(which: int = 0) -> void:
	var pal: Pal = pals[which]
	var link: JoinLink = pal.link
	var me: int = link.seat_now().skater
	var input: SkaterInput = _think(pal, me)
	var switched: bool = switching and _rng.randf() < 0.01
	if switched and pal.since_switch < SWITCH_GAP:
		print("      a second switch after %d ticks was left out" % pal.since_switch)
		switched = false
	pal.since_switch = 0 if switched else pal.since_switch + 1
	pal.pressed[InputFrame.Press.SWITCH] += int(switched)
	var down: Array[bool] = [input.shoot, input.pass_puck, input.saucer, input.deke, input.toe_drag, input.spin, input.one_hand]
	for i: int in InputFrame.BUTTONS:
		pal.pressed[i] += int(down[i] and not pal._was_pressed[i])
	pal._was_pressed = down
	var before: Vector2 = pal.view.skaters[me].pos
	var puck_before: Vector3 = pal.view.puck.pos
	link.step(input, switched)
	pal.stats.update(pal.view)
	pal.view_delay.append((sim.tick_count - link.playback.at) * 1000.0 / 60.0)
	var placed: bool = false
	shown.emit(pal)
	for e: SimEvent in pal.view.events:
		pal.events.append(_name(e, link.side))
		placed = placed or e.type == SimEvent.FACEOFF_SET
	if pal.view.phase == MatchSim.Phase.PLAY and not placed:
		if link.seat_now().skater == me:
			pal.jumps.append(maxf(before.distance_to(pal.view.skaters[me].pos) - pal.view.skaters[me].vel.length() / 60.0, 0.0))
		pal.puck_jumps.append(maxf(puck_before.distance_to(pal.view.puck.pos) - pal.view.puck.vel.length() / 60.0, 0.0))
	_compare(pal)


## The newest snapshot has to say the same as the host's real state on that tick.
func _compare(pal: Pal) -> void:
	var n: Snapshot = pal.link.playback.newest
	if n == null or not truth.has(n.tick):
		return
	pal.compared += 1
	var spots: PackedVector2Array = truth[n.tick]
	var side: Side = pal.link.side
	for i: int in sim.skaters.size():
		pal.worst_desync = maxf(pal.worst_desync, n.skaters[side.skater(i)].pos.distance_to(side.flat(spots[i])))
	pal.worst_desync = maxf(pal.worst_desync, n.puck.flat_pos().distance_to(side.flat(spots[-1])))


## Plays from what is on his own screen.
func _think(pal: Pal, me: int) -> SkaterInput:
	if pal.link.playback.newest == null:
		return SkaterInput.new()
	var shown: MatchSim = pal.view
	shown.plans[0].update(shown)
	var input: SkaterInput = shown._brains[me].think(shown, shown.skaters[me])
	if shown.fight != null and shown.fight.stage == Fight.Stage.OFFER:
		# He answers for his man, whoever he is skating as himself.
		for m: Fight.Man in shown.fight.men:
			input.protect = input.protect or (shown.skaters[m.id].team == 0 and m.will and shown.fight.clock < 2.0)
	return input


func _build_friend(offer: JoinLink.Offer, which: int) -> void:
	var link: JoinLink = pals[which].link
	var real: MatchConfig = GameSettings.config_for(offer.minutes, offer.rules)
	link.side = Side.new(offer.turned, [real.skaters_team_0, real.skaters_team_1])
	var config: MatchConfig = link.side.config(real)
	var rink: RinkSpec = link.side.rink(load(config.rink_file) as RinkSpec)
	pals[which].view = _copy(config, offer.tuning, rink)
	var ahead: MatchConfig = config.duplicate() as MatchConfig
	ahead.ref_strictness = 0.0
	ahead.offside = false
	ahead.icing = false
	link.begin(pals[which].view, _copy(ahead, offer.tuning, rink), _copy(config, offer.tuning, rink))


func _copy(config: MatchConfig, sim_tuning: SimTuning, rink: RinkSpec) -> MatchSim:
	return MatchSim.new(rink, sim_tuning, config, 1, _levels(),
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
