class_name HostLink
extends Link
## The host's end. His game is the real one: it takes everybody's inputs, one
## per tick, and sends back what happened.

## Somebody on the other side wants this team in this jersey.
signal friend_picked(team: int, jersey: int)

## How often everybody hears everybody's ping. Never while the puck is in play.
const NEWS_MSEC: float = 1000.0
## Once the host has seen a replay, he waits this much longer for the others, so one bad
## connection does not hold everybody up.
const PATIENCE_MSEC: float = 2500.0

var guests: Array[Guest] = []
var side: Side
var _placed: int = 0
var _changed: bool = false
var _news_at: float = 0.0
var _seen_at: float = -1.0
var _rest_at: float = 0.0
## What this match was started with, for whoever comes back to it.
var _start: PackedByteArray
var _is_over: bool = false
var _fair := FairWait.new()


func open(port: int, bind: String = "*") -> Error:
	return net.host(port, bind)


func poll(now: float) -> void:
	super.poll(now)
	net.poll(now)
	for line: Transport in net.arrivals():
		guests.append(Guest.new(line, tuning, code))
	for g: Guest in guests.duplicate():
		_poll_guest(g, now)
	if myself.in_match and myself.seen and in_replay():
		if _seen_at < 0.0:
			_seen_at = now
		elif now - _seen_at > PATIENCE_MSEC:
			for who: Person in _players():
				who.seen = true
			_changed = true
	else:
		_seen_at = -1.0
	if myself.in_match and resting() and now - _rest_at > tuning.rest_seconds * 1000.0:
		for who: Person in _players():
			who.rested = true
		_changed = true
	var live: bool = playing() and not paused() and not in_replay() and not resting() and myself.stage == Stage.PLAYING
	if not live and now - _news_at >= NEWS_MSEC:
		_news_at = now
		_changed = true
	if _changed:
		_send_people()


func _poll_guest(g: Guest, now: float) -> void:
	g.net.poll(now)
	for data: PackedByteArray in g.net.receive():
		if data.is_empty():
			continue
		var p: Packet = Packet.from(data)
		if data[0] in STREAMS:
			g.line.heard(now)
		_hear(g, p.get_u8(), p)
		if g not in guests:
			return
	if g.net.state != Transport.State.OPEN:
		_lose(g, "lost the connection")
		return
	if g.person == null:
		if g.met_at < 0.0:
			g.met_at = now
		elif now - g.met_at > HELLO_MSEC:
			_lose(g, "")
		return
	var live: bool = playing() and not paused() and not in_replay() and not resting() and myself.stage == Stage.PLAYING and g.person.stage == Stage.PLAYING
	g.line.step(now, g.net.ping(), live)
	g.person.ping = roundi(g.net.ping())
	g.person.line = g.line.level if live else LineQuality.guess(g.net.ping(), g.net.wobble(), tuning)


func _has_company() -> bool:
	for g: Guest in guests:
		if g.person != null and (g.person.in_match or not myself.in_match):
			return true
	return false


## Everybody has a side and a team, and everybody else has pressed READY.
func can_start() -> bool:
	return all_ready() and all_seated() and fits()


## Everybody hears who is there and how far each of them is.
func _send_people() -> void:
	_changed = false
	var p := Packet.new()
	p.put_u8(Say.PEOPLE)
	p.put_u8(match_number)
	p.put_u8(people.size())
	for who: Person in people:
		who.write(p)
	for g: Guest in guests:
		if g.person != null:
			g.net.send(p.bytes, true)
	lobby_changed.emit()


func _tell(_what: Say, _on: bool) -> void:
	_changed = true


func _say_stage() -> void:
	if myself.stage == Stage.LOBBY:
		_follow_sides()
	_changed = true


func call_replay() -> void:
	_start_replay()
	for g: Guest in guests:
		if g.is_playing():
			_send_flag(g, Say.REPLAY, true)
	_changed = true


## The period is over. Everybody looks at the numbers until all are ready for the next one.
func call_rest() -> void:
	_start_rest()
	_rest_at = _now
	for g: Guest in guests:
		if g.is_playing():
			_send_flag(g, Say.REST, true)
	_changed = true


## Shows everybody what the next game will be. Other rules mean they have to say
## READY again. Other teams or jerseys do not.
func propose(next: LobbySetup) -> void:
	if next.same(setup):
		return
	var sides: bool = setup == null or next.mode != setup.mode
	var moved_on: bool = setup != null and next.step != setup.step
	if moved_on or not next.same_game(setup):
		_ask_again()
	if moved_on and next.step == LobbySetup.Step.SIDES:
		for who: Person in people:
			who.seated = false
	setup = next
	if sides and people.size() > 1 and next.mode != mode():
		_arrange()
		_follow_sides()
	_after_setup()


# ---- a tournament or a season ----

## Everybody who is in is in it from now on.
func open_night(made: Night) -> void:
	night = made
	for who: Person in people:
		night.meet(who.place, who.title(), who.club)
	_nobody_ready()
	send_night()


func _nobody_ready() -> void:
	for who: Person in others():
		if who.stage == Stage.READY:
			who.stage = Stage.LOBBY


func send_night() -> void:
	for g: Guest in guests:
		if g.person != null:
			_send_night(g)
	_changed = true
	night_changed.emit()


func _send_night(g: Guest) -> void:
	if night == null:
		return
	var p := Packet.new()
	p.put_u8(Say.NIGHT)
	night.write(p)
	g.net.send(p.bytes, true)


func choose_club(club: int) -> void:
	if night != null and night.choose(0, club):
		send_night()


func go_away(on: bool) -> void:
	_send_away(0, on)


func _send_away(place: int, on: bool) -> void:
	var man: Night.Man = night.man_at(place) if night != null else null
	if man != null and man.away != on:
		man.away = on
		send_night()


func tell_score(game: int, score: Vector2i, late: bool) -> void:
	var before: int = night.day() if night != null else 0
	if night != null and night.record(game, score, late):
		_after_game(before)


## On another day, whoever was ready was ready for something else.
func _after_game(before: int) -> void:
	if night.day() != before:
		_nobody_ready()
	night.keep()
	send_night()


func _hear_score(who: Person, p: Packet) -> void:
	var what: int = p.get_u8()
	var game: int = p.get_u16()
	var score := Vector2i(p.get_u8(), p.get_u8())
	var late: bool = p.get_u8() == 1
	if p.bad or night == null:
		return
	var before: int = night.day()
	if what < 2:
		_send_away(who.place, what == 1)
	elif night.hear_score(who.place, game, score, late):
		_after_game(before)
	else:
		# So he sees what counts.
		_send_away(who.place, false)
		send_night()


## READY was about something else.
func _ask_again() -> void:
	setup_number = (setup_number + 1) & 0xff
	for who: Person in others():
		if who.stage == Stage.READY:
			who.stage = Stage.LOBBY


func chirp(words: String) -> void:
	_send_chirp(myself, words)


func _send_chirp(who: Person, words: String) -> void:
	var p := Packet.new()
	for value: int in [Say.CHIRP, match_number, who.place]:
		p.put_u8(value)
	p.put_text(words)
	for g: Guest in guests:
		if g.person != null and g.person != who and g.person.in_match:
			g.net.send(p.bytes, true)


## One at a time, whatever his game sends.
func _hear_chirp(who: Person, p: Packet) -> void:
	var number: int = p.get_u8()
	var words: String = Chirps.clean(p.get_text())
	if p.bad or number != match_number or not who.in_match or words == "" or _now < who.quiet_until:
		return
	# A little less than he waits himself, for messages that come close together.
	who.quiet_until = _now + tuning.chirp_wait * 800.0
	_send_chirp(who, words)
	chirped.emit(who, words)


func _say_looks() -> void:
	_changed = true
	lobby_changed.emit()


func _after_setup() -> void:
	for g: Guest in guests:
		_send_setup(g)
	_changed = true
	lobby_changed.emit()


func _send_setup(g: Guest) -> void:
	if g.person == null or setup == null:
		return
	var p := Packet.new()
	p.put_u8(Say.SETUP)
	p.put_u8(match_number)
	p.put_u8(setup_number)
	p.put_u8(g.pick)
	setup.write(p)
	g.net.send(p.bytes, true)


## Puts everybody where the host's choice of versus or co-op says.
func _arrange() -> void:
	var moved: Array[Person] = others()
	for who: Person in moved:
		who.team = -1
	for who: Person in moved:
		who.team = _open_side()


## Against each other the emptier side, on the same team the host's as long as there is room.
func _open_side() -> int:
	if setup != null and setup.mode == Mode.COOP:
		return 0 if count_on(0) < setup.size() else 1
	return 0 if count_on(0) < count_on(1) else 1


## To the left (0), the right (1) or back to the middle. The host is always side 0, so when he goes
## to the other half it is everybody else who is on another side.
func choose_side(who: Person, half: int) -> void:
	if setup == null or half_of(who) == half or who.stage not in [Stage.LOBBY, Stage.READY]:
		return
	if half == MIDDLE:
		who.seated = false
		who.stage = Stage.LOBBY
	elif who == myself:
		if half == int(setup.away):
			if count_on(0) >= setup.size():
				return
		else:
			if count_on(1) >= setup.size():
				return
			var next: LobbySetup = setup.copy()
			next.turn()
			setup = next
			for other: Person in others():
				other.team = 1 - other.team
			_ask_again()
		who.seated = true
	else:
		var team: int = half ^ int(setup.away)
		if count_on(team) - int(who.seated and who.team == team) >= setup.size():
			return
		who.team = team
		who.seated = true
		if who.stage == Stage.READY:
			who.stage = Stage.LOBBY
	_follow_sides()
	_after_setup()


## Versus or co-op is whatever the sides say.
func _follow_sides() -> void:
	if setup == null or people.size() < 2 or setup.mode == mode():
		return
	setup = setup.copy()
	setup.mode = mode()
	_after_setup()


## Tells everybody what to load. The teams are as the host
## sees them, and the tuning is his too, because his rules are the ones that count.
func start_match(teams: League.Matchup, minutes: int, level_here: int, kind: int, length: int, rules: Array[int], config: MatchConfig, sim_tuning: SimTuning, who_plays: Array[Person] = []) -> void:
	match_number = (match_number + 1) & 0xff
	side = Side.new(false, [config.skaters_team_0, config.skaters_team_1])
	_placed = 0
	# The others stay in the lobby.
	crew = who_plays if not who_plays.is_empty() else people.duplicate()
	for who: Person in people:
		# Also whoever is still looking at the numbers of the last one.
		who.in_match = false
	for who: Person in crew:
		who.begin_match()
	var p := Packet.new()
	p.put_u8(Say.START)
	for value: int in [match_number, mode(), teams.clubs.x, teams.clubs.y, teams.wear.x, teams.wear.y, minutes, level_here, teams.home, kind, length]:
		p.put_u8(value)
	for value: int in rules:
		p.put_u8(value)
	p.put_u8(crew.size())
	for who: Person in crew:
		p.put_u8(who.place)
		p.put_u8(who.team)
	for team: Array in teams.guests:
		p.put_u8(team.size())
		for player: CreatedPlayer in team:
			player.write(p)
	var names: Array[StringName] = JoinLink.tuning_names(sim_tuning)
	p.put_u16(names.size())
	for name: StringName in names:
		p.put_float(sim_tuning.get(name))
	_start = p.bytes
	_is_over = false
	_fair = FairWait.new()
	_fair.wait = fair_ticks()
	for g: Guest in guests:
		if g.is_playing():
			g.begin_match()
			g.net.send(p.bytes, true)
	_send_people()


## Everybody's input for this tick, in the order of the seats. Null where the AI should
## play, and for the host himself.
func take_orders() -> Array[PressReader.Order]:
	var orders: Array[PressReader.Order] = []
	orders.resize(crew.size())
	for g: Guest in guests:
		if g.is_playing():
			orders[crew.find(g.person)] = g.take_order()
	return orders


## Fair online is on, and somebody plays against him.
func is_fair() -> bool:
	return setup != null and setup.fair and guests.any(_is_foe)


func _is_foe(g: Guest) -> bool:
	return g.is_playing() and g.person.team == 1


## The host's own input, after the same wait as his friends'. The wait only changes at a
## faceoff, so it never feels different in the middle of a play.
func take_own(input: SkaterInput, switched: bool, at_faceoff: bool) -> PressReader.Order:
	if at_faceoff:
		_fair.wait = fair_ticks()
	return _fair.take(input, switched)


## As long as the quickest of those against him, so one bad line does not slow him down.
func fair_ticks() -> int:
	if not is_fair():
		return 0
	var least: float = INF
	for g: Guest in guests:
		if _is_foe(g):
			least = minf(least, g.net.ping())
	return FairWait.ticks_for(least, tuning)


## Call after every tick of the sim, with the skater everybody plays: -1 for who left.
func after_tick(sim: MatchSim, seats: Array[int]) -> void:
	for e: SimEvent in sim.events:
		if e.type in [SimEvent.FACEOFF_SET, SimEvent.PUCK_RESET, SimEvent.SOLO_SET, SimEvent.PENALTY_OVER, SimEvent.OVER_BOARDS, SimEvent.FIGHT_START]:
			_placed = sim.tick_count
	_is_over = sim.phase == MatchSim.Phase.OVER
	if not connected:
		return
	var due: bool = sim.tick_count % int(tuning.send_every) == 0
	var body := Packet.new()
	if due:
		body.put_u8(Say.SNAPSHOT)
		body.put_u8(match_number)
		Snapshot.write(body, sim, seats, 0, _placed)
	for g: Guest in guests:
		if not g.is_playing():
			continue
		g.mail.post(sim.events)
		if due:
			# Only the number of his own last input and his events are different.
			var p: Packet = Packet.from(body.bytes.duplicate())
			p.bytes.encode_u32(2 + Snapshot.USED_AT, g.used)
			g.mail.write(p)
			g.net.send(p.bytes, false)


## How it is right now, for somebody who came back while the game stands still.
func show_now(sim: MatchSim, seats: Array[int], who: Person) -> void:
	for g: Guest in guests:
		if g.person == who and g.is_playing():
			var p := Packet.new()
			p.put_u8(Say.SNAPSHOT)
			p.put_u8(match_number)
			Snapshot.write(p, sim, seats, g.used, _placed)
			g.mail.write(p)
			g.net.send(p.bytes, true)


## Somebody came back while the host, alone until then, was between two periods or in a replay.
func wait_with(resting_now: bool, replay_now: bool) -> void:
	if resting_now and not resting():
		myself.rested = false
		_rest_at = _now
	if replay_now and not in_replay():
		myself.seen = false
	_changed = true


func _hear(g: Guest, what: int, p: Packet) -> void:
	if what == Say.HELLO:
		if g.person == null:
			_greet(g, p)
		return
	var who: Person = g.person
	if who == null:
		return
	match what:
		Say.INPUT:
			if who.in_match and p.get_u8() == match_number:
				g.hear_inputs(p)
		Say.PICK:
			_take_pick(g, p)
		Say.GUEST:
			g.star = CreatedPlayer.read(p)
		Say.STAGE:
			_hear_stage(g, p)
		Say.SIDE:
			var team: int = p.get_u8()
			if not p.bad and team <= MIDDLE:
				choose_side(who, team)
			# Always an answer, even if there was no room.
			_changed = true
		Say.CHOOSE:
			var club: int = p.get_u8()
			if not p.bad and night != null and night.choose(who.place, club):
				who.stage = Stage.LOBBY
				send_night()
		Say.SCORE:
			_hear_score(who, p)
		Say.CHIRP:
			_hear_chirp(who, p)
		Say.LOOKS:
			who.read_looks(p)
			_say_looks()
		Say.BYE:
			_lose(g, "left")
		Say.READY, Say.PAUSE, Say.SEEN, Say.SKIP, Say.REST:
			_hear_flag(who, what, p)


func _hear_flag(who: Person, what: int, p: Packet) -> void:
	var number: int = p.get_u8()
	var on: bool = p.get_u8() == 1
	if p.bad or number != match_number or not who.in_match:
		return
	_changed = true
	match what:
		Say.READY:
			who.ready = true
		Say.PAUSE:
			who.paused = on
			friend_paused.emit(on)
		Say.SEEN:
			who.seen = true
		Say.REST:
			who.rested = true
		Say.SKIP:
			if on:
				who.skip = true
			else:
				who.hurry = true


func _hear_stage(g: Guest, p: Packet) -> void:
	var in_number: int = p.get_u8()
	var saw: int = p.get_u8()
	var stage: int = p.get_u8()
	var name: String = Person.read_name(p)
	if p.bad or stage >= Stage.size():
		return
	g.person.name = _own_name(name, g.person)
	if night != null and (night.man_at(g.person.place) == null or night.man_at(g.person.place).name != g.person.title()):
		night.meet(g.person.place, g.person.title(), g.person.club)
		send_night()
	# Said before he heard that a match began: he is in it by now.
	if in_number == match_number or not g.person.in_match:
		g.person.stage = stage as Stage
		if g.person.stage == Stage.READY and saw != setup_number:
			g.person.stage = Stage.LOBBY
		if g.person.stage in [Stage.LOBBY, Stage.READY]:
			g.person.in_match = false
	_changed = true
	lobby_changed.emit()


## Two people with one name could not be told apart.
func _own_name(name: String, who: Person) -> String:
	var tried: String = name
	var number: int = 1
	while people.any(func(other: Person) -> bool: return other != who and other.name == tried):
		number += 1
		tried = "%s %d" % [name.left(GameSettings.NAME_LENGTH - 2), number]
	return tried


func _take_pick(g: Guest, p: Packet) -> void:
	var number: int = p.get_u8()
	var team: int = p.get_u8()
	var jersey: int = p.get_u8()
	if p.bad or team >= League.size() or jersey >= League.Wear.size() or setup == null:
		return
	g.pick = number
	if g.person.team == 1 and g.person.seated and g.person.stage in [Stage.LOBBY, Stage.READY] and myself.stage in [Stage.LOBBY, Stage.READY]:
		friend_picked.emit(team, jersey)
	# Always an answer, even if nothing came of it, or he would wait for it forever.
	_send_setup(g)


## Lets go at once, so he can come straight back in.
func _lose(g: Guest, why: String) -> void:
	guests.erase(g)
	g.net.drop()
	if g.person == null:
		return
	people.erase(g.person)
	if night != null:
		night.lose(g.person.place)
		night.keep()
		send_night()
	g.person.in_match = false
	g.person.paused = false
	_changed = true
	if not myself.in_match:
		_follow_sides()
	friend_left.emit(g.person, why)
	lobby_changed.emit()


func _greet(g: Guest, p: Packet) -> void:
	var magic: int = p.get_u32()
	var protocol: int = p.get_u16()
	var theirs: String = p.get_text()
	var their_code: int = p.get_u32()
	var ticket: int = p.get_u32()
	var why: String = ""
	if p.bad or magic != MAGIC or their_code != g.code:
		why = "That code is not for this game. Ask for a new one."
	elif protocol != PROTOCOL or theirs != version():
		why = "You have different versions of the game. The host has %s." % version()
	elif _was_here(ticket) != null:
		if _take_back(g, _was_here(ticket)):
			return
		why = "Somebody else has your place now."
	elif people.size() >= MOST_PEOPLE:
		why = "That game is full. %d can play." % MOST_PEOPLE
	if why != "":
		var no := Packet.new()
		no.put_u8(Say.REFUSE)
		no.put_text(why)
		g.net.send(no.bytes, true)
		_lose(g, why)
		return
	g.person = Person.new(_free_place(), _open_side())
	g.person.ticket = new_code()
	# While they pick sides he starts in the middle, like everybody.
	g.person.seated = all_seated()
	people.append(g.person)
	people.sort_custom(func(a: Person, b: Person) -> bool: return a.place < b.place)
	_welcome(g, false)
	if not myself.in_match:
		_follow_sides()
	_send_setup(g)
	_send_night(g)
	friend_joined.emit(g.person)
	_send_people()


func _welcome(g: Guest, again: bool) -> void:
	var yes := Packet.new()
	yes.put_u8(Say.WELCOME)
	yes.put_u8(g.person.place)
	yes.put_u32(g.person.ticket)
	yes.put_u8(int(again))
	g.net.send(yes.bytes, true)


## The lowest one, and not that of somebody who may still come back, as long as there is another.
func _free_place() -> int:
	var spare: int = 0
	for place: int in range(MOST_PEOPLE - 1, 0, -1):
		var is_his := func(who: Person) -> bool: return who.place == place
		if people.any(is_his):
			continue
		if spare == 0 or not myself.in_match or not crew.any(is_his):
			spare = place
	return spare


## Who had this ticket in the match that is on now, or null.
func _was_here(ticket: int) -> Person:
	if ticket == 0 or not myself.in_match or myself.stage != Stage.PLAYING or _start.is_empty() or _is_over:
		return null
	for who: Person in crew:
		if who != myself and who.ticket == ticket:
			return who
	return null


## Back into the same match, in his own place. Nobody waits for him: until his game is there
## the computer plays on. False if his place is taken.
func _take_back(g: Guest, who: Person) -> bool:
	for old: Guest in guests.duplicate():
		if old != g and old.person == who:
			# We had not noticed yet that his line broke.
			_lose(old, "lost the connection")
	if people.size() >= MOST_PEOPLE or people.any(func(other: Person) -> bool: return other.place == who.place):
		return false
	var watching: bool = in_replay()
	g.person = who
	who.begin_match()
	who.ready = true
	who.skip = watching
	people.append(who)
	people.sort_custom(func(a: Person, b: Person) -> bool: return a.place < b.place)
	g.begin_match()
	g.silent = Guest.AWAY
	_welcome(g, true)
	# Before anything else, or he would say that he is in the lobby.
	g.net.send(_start, true)
	_send_setup(g)
	if night != null:
		night.meet(who.place, who.title(), who.club)
		send_night()
	friend_back.emit(who)
	_send_people()
	return true


func _send_flag(g: Guest, what: Say, on: bool) -> void:
	var p := Packet.new()
	p.put_u8(what)
	p.put_u8(match_number)
	p.put_u8(int(on))
	g.net.send(p.bytes, true)


func leave() -> void:
	for g: Guest in guests:
		if g.person != null:
			var p := Packet.new()
			p.put_u8(Say.BYE)
			g.net.send(p.bytes, true)
			g.net.poll(_now)
		g.net.drop()
	guests.clear()
	people = [myself]
	myself.in_match = false
	net.close()


## The worst of them.
func ping() -> float:
	var worst: float = 0.0
	for g: Guest in guests:
		if g.person != null and (g.person.in_match or not myself.in_match):
			worst = maxf(worst, g.net.ping())
	return worst


func level() -> LineQuality.Level:
	var worst: int = 0
	for g: Guest in guests:
		if g.is_playing():
			worst = maxi(worst, g.line.level)
	return worst as LineQuality.Level


func summary() -> String:
	var lines := PackedStringArray()
	for g: Guest in guests:
		if g.is_playing():
			var words: String = g.line.summary("" if crew.size() == 2 else g.person.title())
			if words != "":
				lines.append(words)
	return "\n".join(lines)
