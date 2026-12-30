class_name JoinLink
extends Link
## A friend's end. It keeps a sim that is never run, only filled in from two
## others: the host's match a moment ago (Playback, always true) and a guess at
## how it is right now (Forecast). His own skater and whoever is close come from
## now, everything far away from a moment ago, and in between it is blended.

signal match_offered(offer: Offer)
## One more tick of what really happened, for replays: see truth.
signal truth_moved

## Each message repeats this many ticks of input, in case others were lost.
const REPEATS: int = 12
## Moves by your own skater that are shown at once instead of when the host says so.
const FORETOLD: Array[StringName] = [
	SimEvent.SHOT, SimEvent.PASS, SimEvent.PICKUP, SimEvent.DEKE, SimEvent.HARD_STOP, SimEvent.FACEOFF_DROP]
## The host has this many ticks to confirm one, or it was a mistake.
const CONFIRM: int = 60
## A change of speed (m/s) up to this is eased in after a correction. More is a hit, and shows at once.
const EASED_SPEED: float = 4.0


## What the host wants to play.
class Offer:
	extends RefCounted
	## Whether anybody plays against the host, and whether we do: then the rink is turned round.
	var mode: Link.Mode
	var turned: bool
	## Who is team 0 and who is team 1 on this side.
	var team: int
	var foe: int
	## What they wear, in the same order.
	var wear: Vector2i
	var minutes: int
	var kind: int
	var length: int
	var level: int
	## Which of the two is at home.
	var home: int
	## Players, referee, offside and icing, as GameSettings numbers them.
	var rules: Array[int] = []
	## Created players on either team, first places first.
	var guests: Array[Array] = [[], []]
	var tuning: SimTuning
	## We were in this match before, and the connection broke.
	var again: bool = false


## The player you made, who comes along. Null for none.
var star: CreatedPlayer
var side: Side
var line: LineQuality
var playback: Playback
var forecast: Forecast
## What to draw this tick, and what to play sounds and effects for.
var sim: MatchSim
## The host's match and nothing else, some way behind. Nobody plays from it.
var truth: MatchSim
var _record: Playback
## How many times a team or jersey was picked here, and the last one the host answered.
var _picks: int = 0
var _answered: int = 0
var shown: Array[SimEvent] = []
## Biggest correction of our own skater so far, for tests.
var corrections: Array[float] = []
var _mail := EventMail.new()
var _own_tick: int = 0
var _heard: int = 0
var _last := InputFrame.new()
var _recent: Array[InputFrame] = []
var _reader := PressReader.new()
var _fresh: Snapshot
## The host let us in.
var _in: bool = false
var _said_hello: bool = false
var _again: bool = false
## The host said goodbye himself, so there is nothing to go back to.
var told_bye: bool = false
## Already told why it did not work out.
var _over: bool = false
var _foretold: Array[SimEvent] = []
## Where each skater was drawn last, and how far he still is from where he should be.
var _drawn: Array[Vector2] = []
var _turned: Array[float] = []
var _slide: Array[Vector2] = []
## How fast that is changing, so a correction starts and ends gently.
var _slide_speed: Array[Vector2] = []
var _twist: Array[float] = []
var _was_me: int = -1
## How much each skater is shown in the forecast, 0 to 1.
var _here: Array[float] = []
var _puck_mine: float = 0.0
var _puck_slide := Vector3.ZERO
var _puck_drawn := Vector3.ZERO
var _puck_held_by: int = -1


func _init(p_net: Transport, p_tuning: NetTuning) -> void:
	super(p_net, p_tuning)
	line = LineQuality.new(tuning)
	# Until the host says who else is in.
	people = [Person.new(), myself]
	myself.place = 1


func _has_company() -> bool:
	return _in


func host_person() -> Person:
	return people[0]


func open(addresses: PackedStringArray, port: int) -> Error:
	return net.join(addresses, port)


func poll(now: float) -> void:
	super.poll(now)
	net.poll(now)
	_listen(now)
	if _in and net.state != Transport.State.OPEN:
		_lose("The connection to the host was lost.")
	line.step(now, ping(), playing() and not paused() and not in_replay() and not resting() and myself.stage == Stage.PLAYING)
	if net.state == Transport.State.OPEN and not _said_hello:
		_say_hello()
	elif net.state == Transport.State.CLOSED and not _in and not _over:
		_over = true
		failed.emit(NOBODY)


func _listen(now: float) -> void:
	for data: PackedByteArray in net.receive():
		if data.is_empty():
			continue
		var p: Packet = Packet.from(data)
		if data[0] in STREAMS:
			line.heard(now)
		_hear(p.get_u8(), p)


func _lose(why: String) -> void:
	if not _in:
		return
	_in = false
	_over = true
	net.drop()
	host_lost.emit(why)


func leave() -> void:
	if _in:
		var p := Packet.new()
		p.put_u8(Say.BYE)
		net.send(p.bytes, true)
		net.poll(_now)
	_in = false
	_over = true
	_let_go()
	net.drop()
	net.close()


func _let_go() -> void:
	if forecast != null:
		HumanSeat.part(forecast.seats)


func ping() -> float:
	return net.ping()


func level() -> LineQuality.Level:
	return line.level


func summary() -> String:
	return line.summary()


func _say_hello() -> void:
	_said_hello = true
	var p := Packet.new()
	p.put_u8(Say.HELLO)
	p.put_u32(MAGIC)
	p.put_u16(PROTOCOL)
	p.put_text(version())
	p.put_u32(code)
	p.put_u32(myself.ticket)
	net.send(p.bytes, true)


## Every number the host may have tuned, always in the same order.
static func tuning_names(tuning_file: Resource) -> Array[StringName]:
	var names: Array[StringName] = []
	for property: Dictionary in tuning_file.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(property["type"]) == TYPE_FLOAT:
			names.append(StringName(property["name"]))
	return names


## Call when the match on this side is built. Config and levels are already
## turned to this side.
func begin(p_sim: MatchSim, ahead: MatchSim, p_truth: MatchSim = null) -> void:
	sim = p_sim
	truth = p_truth
	_record = Playback.new(tuning)
	_record.patience = tuning.replay_patience
	_let_go()
	var seats: Array[HumanSeat] = []
	for who: Person in crew:
		seats.append(HumanSeat.new(side.team(who.team), 0))
	HumanSeat.share(seats, sim)
	forecast = Forecast.new(ahead, seats, crew.find(myself))
	playback = Playback.new(tuning)
	_mail = EventMail.new()
	_last = InputFrame.new()
	_recent.clear()
	_reader = PressReader.new()
	_fresh = null
	_foretold.clear()
	_own_tick = 0
	_heard = 0
	_was_me = -1
	_puck_mine = 0.0
	_puck_slide = Vector3.ZERO
	_puck_held_by = -1
	_slide.resize(sim.skaters.size())
	_slide.fill(Vector2.ZERO)
	_slide_speed.resize(sim.skaters.size())
	_slide_speed.fill(Vector2.ZERO)
	_twist.resize(sim.skaters.size())
	_twist.fill(0.0)
	_here.resize(sim.skaters.size())
	_here.fill(0.0)
	_drawn.resize(sim.skaters.size())
	_turned.resize(sim.skaters.size())


## Nothing new from the host for about a second.
func is_quiet() -> bool:
	return playback != null and playback.newest != null and _own_tick - _heard > 60


func seat_now() -> HumanSeat:
	return forecast.seat


## One tick: send our input, move our own skater at once and everyone else along.
func step(input: SkaterInput, switched: bool) -> void:
	_own_tick += 1
	_last = InputFrame.take(input, switched, _last)
	_send_input()
	shown.clear()
	if _fresh != null:
		_correct()
	var me: int = forecast.seat.skater
	if playback.newest != null:
		forecast.step(_reader.read(_last))
		_foretell(me)
	playback.step(_own_tick, sim)
	if truth != null and _record.newest != null:
		_record.step(_own_tick, truth)
		truth_moved.emit()
	for e: SimEvent in sim.events:
		if not _was_foretold(e):
			shown.append(e)
	_combine()


func _correct() -> void:
	var me: int = forecast.seat.skater
	var was: Array[Vector2] = []
	var went: Array[Vector2] = []
	var faced: Array[float] = []
	for s: SkaterState in forecast.sim.skaters:
		was.append(s.pos)
		went.append(s.vel)
		faced.append(s.facing)
	var puck_was: Vector3 = forecast.sim.puck.pos
	forecast.correct(_fresh)
	_fresh = null
	if _was_me < 0 or forecast.seat.skater != me:
		return
	var puck_off: Vector3 = puck_was - forecast.sim.puck.pos
	if puck_off.length() < tuning.longest_slide:
		_puck_slide += puck_off * _puck_mine
	# Everyone keeps his place on the screen and slides to the better guess.
	for s: SkaterState in forecast.sim.skaters:
		var off: Vector2 = was[s.id] - s.pos
		if s.id == me:
			corrections.append(off.length())
		if off.length() < tuning.longest_slide:
			_slide[s.id] += off * _here[s.id]
			_slide_speed[s.id] = (_slide_speed[s.id] + (went[s.id] - s.vel) * _here[s.id]).limit_length(EASED_SPEED)
			_twist[s.id] += angle_difference(s.facing, faced[s.id]) * _here[s.id]


## Our own moves of this tick are heard and seen now.
func _foretell(me: int) -> void:
	for e: SimEvent in forecast.sim.events:
		if e.type not in FORETOLD or (e.skater != me and e.type != SimEvent.FACEOFF_DROP):
			continue
		var again: bool = false
		for old: SimEvent in _foretold:
			again = again or (old.type == e.type and old.skater == e.skater and _own_tick - old.tick < 12)
		if not again:
			e.tick = _own_tick
			_foretold.append(e)
			shown.append(e)


func _was_foretold(e: SimEvent) -> bool:
	while not _foretold.is_empty() and _own_tick - _foretold[0].tick > CONFIRM:
		_foretold.pop_front()
	for old: SimEvent in _foretold:
		if old.type == e.type and old.skater == e.skater:
			_foretold.erase(old)
			return true
	return false


func _combine() -> void:
	if playback.newest == null:
		return
	var ahead: MatchSim = forecast.sim
	var me: int = forecast.seat.skater
	# While players are being placed for a faceoff, stay with what is certain.
	var lining_up: bool = (ahead.phase == MatchSim.Phase.FACEOFF) != (sim.phase == MatchSim.Phase.FACEOFF)
	var mine: int = -1 if lining_up else me
	var shifts: Array[Vector2] = []
	for s: SkaterState in sim.skaters:
		var now: SkaterState = ahead.skaters[s.id]
		var sure: Vector2 = s.pos
		if mine < 0:
			_here[s.id] = 0.0
		elif s.id == me:
			_here[me] = 1.0
			var defending: bool = s.defending if sim.phase != MatchSim.Phase.PLAY else now.defending
			s.copy_from(now)
			s.defending = defending
		else:
			var here: float = 1.0 - smoothstep(tuning.skater_near, tuning.skater_far, now.pos.distance_to(ahead.skaters[me].pos))
			# Never all at once, or a better guess of where he is would be a jump by itself.
			here = lerpf(_here[s.id], here, 1.0 - exp(-tuning.skater_blend_rate * MatchSim.DT))
			_here[s.id] = here
			s.pos = s.pos.lerp(now.pos, here)
			s.vel = s.vel.lerp(now.vel, here)
			s.facing = lerp_angle(s.facing, now.facing, here)
			s.stick_angle = lerpf(s.stick_angle, now.stick_angle, here)
		if mine != _was_me:
			# You switched players, so everyone's share changed. Slide, do not jump.
			_slide[s.id] = _drawn[s.id] + s.vel * MatchSim.DT - s.pos
			_slide_speed[s.id] = Vector2.ZERO
			_twist[s.id] = angle_difference(s.facing, _turned[s.id])
			if _slide[s.id].length() > tuning.longest_slide or _own_tick < 5:
				_slide[s.id] = Vector2.ZERO
				_twist[s.id] = 0.0
		# Like a door closer: no jump in place or in speed, and no swinging past.
		var pull: float = 1.0 / (tuning.settle_time if s.id == me else tuning.settle_others)
		var fade: float = exp(-MatchSim.DT * pull)
		var step_on: Vector2 = (_slide_speed[s.id] + _slide[s.id] * pull) * MatchSim.DT
		_slide_speed[s.id] = (_slide_speed[s.id] - step_on * pull) * fade
		_slide[s.id] = (_slide[s.id] + step_on) * fade
		_twist[s.id] *= fade
		s.pos += _slide[s.id]
		s.facing += _twist[s.id]
		_drawn[s.id] = s.pos
		_turned[s.id] = s.facing
		shifts.append(s.pos - sure)
	_was_me = mine
	if sim.fight != null and ahead.fight != null and sim.fight.side_of(me) >= 0 and ahead.fight.side_of(me) >= 0:
		# Our own fists move at once. What they did is the host's to say.
		var ours: Fight.Man = sim.fight.men[sim.fight.side_of(me)]
		var soon: Fight.Man = ahead.fight.men[ahead.fight.side_of(me)]
		ours.act = soon.act
		ours.clock = soon.clock
		ours.length = soon.length
	_place_puck(ahead, me, mine >= 0, shifts)
	_place_goalies(ahead)


## The puck is in our time while we have it or it is close, and in the host's
## time by the time it gets to a goalie or somebody far away.
func _place_puck(ahead: MatchSim, me: int, playing: bool, shifts: Array[Vector2]) -> void:
	var there: PuckState = sim.puck
	var here: PuckState = ahead.puck
	var want: float = 0.0
	if playing and sim.phase == MatchSim.Phase.PLAY and ahead.phase == MatchSim.Phase.PLAY:
		if here.carrier == me:
			want = 1.0
		elif there.carrier == PuckState.NOBODY or there.carrier == me:
			# A shot has to be in the others' time by the time it reaches the goalie.
			var net := Vector2(0.0, sim.rink.goal_line_z() * signf(here.pos.z))
			var far: float = clampf(sim.skaters[me].pos.distance_to(net) * 0.8, tuning.puck_near + 0.5, tuning.puck_far)
			want = 1.0 - smoothstep(tuning.puck_near, far, here.flat_pos().distance_to(sim.skaters[me].pos))
		if there.carrier == me and here.carrier != me:
			there.carrier = PuckState.NOBODY
	if there.carrier >= 0 and there.carrier != me:
		# It stays on the stick of whoever has it, wherever he is drawn.
		there.pos += Vector3(shifts[there.carrier].x, 0.0, shifts[there.carrier].y)
	_puck_mine = move_toward(_puck_mine, want, tuning.puck_blend_rate * MatchSim.DT) if playing else 0.0
	if here.carrier == me and playing and want > 0.0:
		there.carrier = me
		there.clear_pass()
	elif here.carrier == PuckState.NOBODY and playing:
		there.pass_from = here.pass_from
		there.pass_team = here.pass_team
		there.pass_target = here.pass_target
		there.lobbed = here.lobbed
	var slide := Vector3(_slide[me].x, 0.0, _slide[me].y) if there.carrier == me else Vector3.ZERO
	there.pos = there.pos.lerp(here.pos + slide, _puck_mine)
	there.vel = there.vel.lerp(here.vel, _puck_mine)
	if there.carrier != _puck_held_by:
		# On or off a stick, it starts from where it was seen last.
		_puck_slide = _puck_drawn + there.vel * MatchSim.DT - there.pos
		_puck_held_by = there.carrier
	if _placed_now() or _puck_slide.length() > tuning.longest_slide:
		_puck_slide = Vector3.ZERO
	_puck_slide *= exp(-MatchSim.DT / tuning.settle_time)
	there.pos += _puck_slide
	there.pos.y = maxf(there.pos.y, sim.tuning.puck_half_height)
	_puck_drawn = there.pos


func _placed_now() -> bool:
	for e: SimEvent in sim.events:
		if e.type in [SimEvent.FACEOFF_SET, SimEvent.PUCK_RESET, SimEvent.SOLO_SET]:
			return true
	return sim.phase == MatchSim.Phase.FACEOFF


## Goalies share the puck's time, so saves look like saves.
func _place_goalies(ahead: MatchSim) -> void:
	if _puck_mine == 0.0:
		return
	for g: GoalieState in sim.goalies:
		var now: GoalieState = ahead.goalies[g.team]
		g.pos = g.pos.lerp(now.pos, _puck_mine)
		g.facing = lerp_angle(g.facing, now.facing, _puck_mine)
		g.drop = lerpf(g.drop, now.drop, _puck_mine)
		for i: int in 2:
			g.hands[i] = g.hands[i].lerp(now.hands[i], _puck_mine)
		GoalieBrain.place_parts(g, sim.tuning)


func _send_input() -> void:
	_recent.append(_last)
	if _recent.size() > REPEATS:
		_recent.pop_front()
	var p := Packet.new()
	p.put_u8(Say.INPUT)
	p.put_u8(match_number)
	p.put_u32(_mail.last)
	p.put_u32(_recent[0].number)
	p.put_u8(_recent.size())
	for f: InputFrame in _recent:
		f.write(p, side)
	net.send(p.bytes, false)


func _hear(what: int, p: Packet) -> void:
	match what:
		Say.WELCOME:
			if not _in and _said_hello and not _over:
				var place: int = p.get_u8()
				myself.ticket = p.get_u32()
				_again = p.get_u8() == 1
				_come_in(place)
			return
		Say.REFUSE:
			if not _in and not _over:
				_over = true
				failed.emit(p.get_text())
			return
	if not _in:
		return
	match what:
		Say.PEOPLE:
			_read_people(p)
		Say.SETUP:
			_read_setup(p)
		Say.START:
			_read_offer(p)
		Say.REPLAY:
			if p.get_u8() == match_number and myself.in_match:
				_start_replay()
				replay_called.emit()
		Say.REST:
			if p.get_u8() == match_number and myself.in_match:
				_start_rest()
				rest_called.emit()
		Say.SNAPSHOT:
			if playback != null and myself.in_match and p.get_u8() == match_number:
				_read_snapshot(p)
		Say.CHIRP:
			_hear_chirp(p)
		Say.NIGHT:
			var heard: Night = Night.read(p)
			if heard != null:
				# Ready was for the day before, or for the teams.
				if myself.stage == Stage.READY and (night == null or night.day() != heard.day()):
					set_stage(Stage.LOBBY)
				night = heard
				if night.season != null and night.club_of(myself.place) != Night.NOBODY:
					night.season.club = night.club_of(myself.place)
				night_changed.emit()
		Say.BYE:
			told_bye = true
			_lose("The host closed the game.")


func _come_in(place: int) -> void:
	if place < 1 or place >= MOST_PEOPLE:
		return
	_in = true
	myself.place = place
	if star != null:
		var hello := Packet.new()
		hello.put_u8(Say.GUEST)
		star.write(hello)
		net.send(hello.bytes, true)
	_say_looks()
	friend_joined.emit(host_person())


## Who is in, as the host says. What we did ourselves we know best.
func _read_people(p: Packet) -> void:
	var number: int = p.get_u8()
	var count: int = p.get_u8()
	if number != match_number and myself.in_match or count < 2 or count > MOST_PEOPLE:
		return
	var fresh: Array[Person] = []
	var place: int = -1
	for i: int in count:
		var who: Person = Person.read(p)
		if who == null or who.place <= place:
			return
		place = who.place
		fresh.append(who)
	if fresh[0].place != 0 or not fresh.any(func(who: Person) -> bool: return who.place == myself.place):
		return
	var was_paused: bool = _others_paused()
	var before: Array[Person] = people
	var back: Array[Person] = []
	people = []
	for who: Person in fresh:
		var old: Person = null
		for known: Person in before:
			if known.place == who.place:
				old = known
		if old == null and who.in_match and myself.in_match:
			# He is back. The seats go by the one we know.
			for known: Person in crew:
				if known.place == who.place and not known.in_match and known != myself:
					old = known
					back.append(known)
		if old == null or old == myself and who.place != myself.place:
			people.append(who)
			continue
		people.append(old)
		if old == myself:
			myself.team = who.team
			myself.seated = who.seated
			myself.ping = who.ping
			myself.line = who.line
			# The host does not wait for anybody for ever.
			myself.rested = myself.rested or who.rested
			continue
		for name: StringName in [&"name", &"team", &"stage", &"ping", &"line", &"club", &"celly", &"cellies", &"hand"] + Person.FLAGS:
			old.set(name, who.get(name))
	for old: Person in before:
		if old not in people:
			old.in_match = false
			friend_left.emit(old, "left")
	for who: Person in back:
		friend_back.emit(who)
	if _others_paused() != was_paused:
		friend_paused.emit(not was_paused)
	lobby_changed.emit()


func _others_paused() -> bool:
	return _players().any(func(who: Person) -> bool: return who != myself and who.paused)


func _tell(what: Say, on: bool) -> void:
	var p := Packet.new()
	p.put_u8(what)
	p.put_u8(match_number)
	p.put_u8(int(on))
	net.send(p.bytes, true)


func _say_stage() -> void:
	if not _in:
		return
	var p := Packet.new()
	p.put_u8(Say.STAGE)
	for value: int in [match_number, setup_number, myself.stage]:
		p.put_u8(value)
	Person.write_name(p, myself.name)
	net.send(p.bytes, true)


func chirp(words: String) -> void:
	var p := Packet.new()
	p.put_u8(Say.CHIRP)
	p.put_u8(match_number)
	p.put_text(words)
	net.send(p.bytes, true)


func _hear_chirp(p: Packet) -> void:
	var number: int = p.get_u8()
	var place: int = p.get_u8()
	var words: String = Chirps.clean(p.get_text())
	if p.bad or number != match_number or not myself.in_match or words == "":
		return
	for who: Person in crew:
		if who.place == place and who != myself:
			chirped.emit(who, words)


func _say_looks() -> void:
	if _in:
		var p := Packet.new()
		p.put_u8(Say.LOOKS)
		myself.write_looks(p)
		net.send(p.bytes, true)


func choose_club(club: int) -> void:
	var p := Packet.new()
	p.put_u8(Say.CHOOSE)
	p.put_u8(club)
	net.send(p.bytes, true)


func go_away(on: bool) -> void:
	_say_score(int(on), 0, Vector2i.ZERO, false)


func tell_score(game: int, score: Vector2i, late: bool) -> void:
	_say_score(2, game, score, late)


func _say_score(what: int, game: int, score: Vector2i, late: bool) -> void:
	var p := Packet.new()
	p.put_u8(Say.SCORE)
	p.put_u8(what)
	p.put_u16(game)
	for value: int in [score.x, score.y, int(late)]:
		p.put_u8(value)
	net.send(p.bytes, true)


## Asks the host for the left half (0), the right one (1) or the middle. He says whether there is room.
func ask_side(half: int) -> void:
	myself.stage = Stage.LOBBY
	_say_stage()
	var p := Packet.new()
	p.put_u8(Say.SIDE)
	p.put_u8(half)
	net.send(p.bytes, true)


## Asks the host for this team in this jersey.
func pick(team: int, jersey: int) -> void:
	# Never back to 0, which means nothing was picked yet.
	_picks = _picks % 255 + 1
	var p := Packet.new()
	for value: int in [Say.PICK, _picks, team, jersey]:
		p.put_u8(value)
	net.send(p.bytes, true)


func has_picked() -> bool:
	return _picks > 0


## The host has answered the last pick, so what he says is the latest word.
func is_settled() -> bool:
	return _answered == _picks


func _read_setup(p: Packet) -> void:
	var number: int = p.get_u8()
	var change: int = p.get_u8()
	var heard: int = p.get_u8()
	var next: LobbySetup = LobbySetup.read(p)
	if next == null:
		return
	# The host may have played games before this friend came in.
	if myself.stage in [Stage.LOBBY, Stage.READY]:
		match_number = number
		if setup == null or change != setup_number:
			myself.stage = Stage.LOBBY
	setup = next
	_answered = heard
	setup_number = change
	_say_stage()
	lobby_changed.emit()


func _read_offer(p: Packet) -> void:
	var offer := Offer.new()
	var number: int = p.get_u8()
	var raw_mode: int = p.get_u8()
	var team: int = p.get_u8()
	var foe: int = p.get_u8()
	var wear := Vector2i(p.get_u8(), p.get_u8())
	offer.minutes = p.get_u8()
	offer.level = p.get_u8()
	offer.home = p.get_u8()
	offer.kind = p.get_u8()
	offer.length = p.get_u8()
	for i: int in GameSettings.rule_count():
		offer.rules.append(p.get_u8())
	var plays: Dictionary[int, int] = {}
	var count_in: int = p.get_u8()
	for i: int in mini(count_in, MOST_PEOPLE):
		var place: int = p.get_u8()
		plays[place] = p.get_u8()
	for side_now: int in 2:
		# One for each person at most.
		var count: int = mini(p.get_u8(), MOST_PEOPLE)
		for i: int in count:
			var player: CreatedPlayer = CreatedPlayer.read(p)
			if player == null:
				p.bad = true
				break
			offer.guests[side_now].append(player)
	offer.turned = plays.get(myself.place, 0) == 1
	if offer.turned:
		offer.guests.reverse()
	offer.tuning = (load("res://tuning/sim.tres") as SimTuning).duplicate() as SimTuning
	var names: Array[StringName] = tuning_names(offer.tuning)
	if p.get_u16() != names.size():
		p.bad = true
	for name: StringName in names:
		offer.tuning.set(name, p.get_float())
	if p.bad or not GameSettings.good_rules(offer.rules) or not GameSettings.good_kind(offer.kind, offer.length) or raw_mode >= Mode.size() or not LobbySetup.good_teams(team, foe, wear) or offer.level > 2 or offer.home > 1 or offer.minutes < 1 \
			or count_in < 2 or count_in > MOST_PEOPLE or not plays.has(myself.place) or not plays.has(0) or plays.values().max() > 1:
		_over = true
		failed.emit("The host's game sent something this one does not understand.")
		return
	offer.mode = raw_mode as Mode
	offer.again = _again
	_again = false
	if offer.turned:
		offer.home = 1 - offer.home
	offer.team = foe if offer.turned else team
	offer.foe = team if offer.turned else foe
	offer.wear = Vector2i(wear.y, wear.x) if offer.turned else wear
	match_number = number
	playback = null
	_begin_match(plays)
	match_offered.emit(offer)


func _begin_match(plays: Dictionary[int, int]) -> void:
	line = LineQuality.new(tuning)
	crew = []
	for place: int in plays:
		var who: Person = null
		for known: Person in people:
			if known.place == place:
				who = known
		if who == null:
			who = Person.new(place)
			people.append(who)
		who.team = plays[place]
		who.begin_match()
		crew.append(who)


func _read_snapshot(p: Packet) -> void:
	var snapshot: Snapshot = Snapshot.read(p, side, sim.tuning)
	if snapshot == null:
		return
	var events: Array[SimEvent] = _mail.read(p, side)
	if p.bad:
		return
	var newer: bool = playback.newest == null or snapshot.tick > playback.newest.tick
	_heard = _own_tick
	playback.add(snapshot, events, _own_tick)
	_record.add(snapshot, events, _own_tick)
	if newer:
		_fresh = snapshot
