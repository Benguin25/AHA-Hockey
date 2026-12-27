class_name HostLink
extends Link
## The host's end. His game is the real one: it takes the friend's inputs, one
## per tick, and sends back what happened.

## Called the friend, and he is not there or not there any more.
signal out_of_reach
## The friend wants this team in this jersey.
signal friend_picked(team: int, jersey: int)

## Ticks over which the smallest number of waiting inputs is watched.
const WATCH: int = 30
## Ticks between two inputs left out while catching up after a stall.
const CATCH_UP: int = 2
const FURTHEST: int = 240
const AWAY: int = 45

## The host's own router stays shut, so he calls the friend instead of waiting for him.
var calling: bool = false
## The player the friend made, or null.
var guest: CreatedPlayer
## Why the friend was turned away, if he was.
var refused: String = ""
var mail := EventMail.new()
## Ticks on which no new input was there yet.
var late: int = 0
## Ticks in a row without one. After a while the AI minds his skater until he is back.
var silent: int = 0
var _frames: Dictionary[int, InputFrame] = {}
var _newest: int = 0
var _used: int = 0
var _last := InputFrame.new()
var _reader := PressReader.new()
var _least: int = 1000
var _watched: int = 0
## How many more waiting inputs to leave out.
var _extra: int = 0
var _placed: int = 0
var _met_at: float = -1.0
## The friend's last pick, so he knows which of his picks an answer is about.
var _pick: int = 0


func open(port: int, bind: String = "*") -> Error:
	return net.host(port, bind)


## Only who calls whom is different. The match still runs here.
func call_friend(addresses: PackedStringArray, port: int) -> Error:
	refused = ""
	_met_at = -1.0
	calling = true
	return net.join(addresses, port)


func poll(now: float) -> void:
	super.poll(now)
	if calling and net.state == Transport.State.CLOSED:
		calling = false
		out_of_reach.emit()
	if connected or net.state != Transport.State.OPEN:
		_met_at = -1.0
	elif _met_at < 0.0:
		_met_at = now
		if calling:
			var p := Packet.new()
			p.put_u8(Say.KNOCK)
			p.put_u32(MAGIC)
			p.put_u32(code)
			net.send(p.bytes, true)
	elif now - _met_at > HELLO_MSEC:
		net.drop()


## Shows the friend what the next game will be. Other rules mean he has to say
## READY again. Other teams or jerseys do not.
func propose(next: LobbySetup) -> void:
	if next.same(setup):
		return
	if not next.same_game(setup):
		setup_number = (setup_number + 1) & 0xff
		if stage_there == Stage.READY:
			stage_there = Stage.LOBBY
	setup = next
	_send_setup()
	lobby_changed.emit()


func _send_setup() -> void:
	if not connected or setup == null:
		return
	var p := Packet.new()
	p.put_u8(Say.SETUP)
	p.put_u8(match_number)
	p.put_u8(setup_number)
	p.put_u8(_pick)
	setup.write(p)
	net.send(p.bytes, true)


## Tells the friend what to load. The teams are as the host
## sees them, and the tuning is his too, because his rules are the ones that count.
func start_match(p_mode: Mode, teams: League.Matchup, minutes: int, level: int, rules: Array[int], config: MatchConfig, sim_tuning: SimTuning) -> void:
	mode = p_mode
	match_number = (match_number + 1) & 0xff
	side = Side.new(false, [config.skaters_team_0, config.skaters_team_1])
	mail = EventMail.new()
	_frames.clear()
	_newest = 0
	_used = 0
	_last = InputFrame.new()
	_reader = PressReader.new()
	_least = 1000
	_watched = 0
	_extra = 0
	_placed = 0
	silent = 0
	_begin_match()
	var p := Packet.new()
	p.put_u8(Say.START)
	for value: int in [match_number, mode, teams.clubs.x, teams.clubs.y, teams.wear.x, teams.wear.y, minutes, level]:
		p.put_u8(value)
	for value: int in rules:
		p.put_u8(value)
	for team: Array in teams.guests:
		p.put_u8(team.size())
		for player: CreatedPlayer in team:
			player.write(p)
	var names: Array[StringName] = JoinLink.tuning_names(sim_tuning)
	p.put_u16(names.size())
	for name: StringName in names:
		p.put_float(sim_tuning.get(name))
	net.send(p.bytes, true)


## The friend's input for this tick, or null when he is gone and the AI should play.
func take_order() -> PressReader.Order:
	if not connected:
		return null
	var waiting: int = _newest - _used
	_least = mini(_least, waiting)
	_watched += 1
	if _watched >= WATCH:
		# More in hand than we ever needed only adds delay.
		# After a stall a whole heap arrives at once. Presses are counted, so none is lost.
		_extra = maxi(_least - int(tuning.input_spare), 0)
		_least = 1000
		_watched = 0
	if _extra > 0 and _watched % CATCH_UP == 0:
		_extra -= 1
		_use_next()
	if _use_next():
		silent = 0
	else:
		late += 1
		silent += 1
		if silent > AWAY:
			return null
	return _reader.read(_last)


func _use_next() -> bool:
	while _used < _newest:
		_used += 1
		if _frames.has(_used):
			_last = _frames[_used]
			_frames.erase(_used)
			return true
	return false


## Call after every tick of the sim.
func after_tick(sim: MatchSim, seats: Array[int]) -> void:
	if not connected:
		return
	mail.post(sim.events)
	for e: SimEvent in sim.events:
		if e.type in [SimEvent.FACEOFF_SET, SimEvent.PUCK_RESET, SimEvent.SOLO_SET, SimEvent.PENALTY_OVER, SimEvent.OVER_BOARDS, SimEvent.FIGHT_START]:
			_placed = sim.tick_count
	if sim.tick_count % int(tuning.send_every) != 0:
		return
	var p := Packet.new()
	p.put_u8(Say.SNAPSHOT)
	p.put_u8(match_number)
	Snapshot.write(p, sim, seats, _used, _placed)
	mail.write(p)
	net.send(p.bytes, false)


func _hear(what: int, p: Packet) -> void:
	super._hear(what, p)
	if what == Say.HELLO and not connected:
		_greet(p)
	elif what == Say.INPUT and connected and p.get_u8() == match_number and side != null:
		_take_inputs(p)
	elif what == Say.PICK and connected:
		_take_pick(p)
	elif what == Say.GUEST and connected:
		guest = CreatedPlayer.read(p)


func _take_pick(p: Packet) -> void:
	var number: int = p.get_u8()
	var team: int = p.get_u8()
	var jersey: int = p.get_u8()
	if p.bad or team >= League.size() or jersey >= League.Wear.size() or setup == null:
		return
	_pick = number
	var choosing: bool = stage_there in [Stage.LOBBY, Stage.READY] and stage_here in [Stage.LOBBY, Stage.READY]
	if choosing and setup.mode == Mode.VERSUS:
		friend_picked.emit(team, jersey)
	# Always an answer, even if nothing came of it, or he would wait for it forever.
	_send_setup()


## Lets go at once, so he can come straight back in.
func _lose(why: String) -> void:
	net.drop()
	super._lose(why)


func _greet(p: Packet) -> void:
	var magic: int = p.get_u32()
	var protocol: int = p.get_u16()
	var theirs: String = p.get_text()
	var their_code: int = p.get_u32()
	var why: String = ""
	if p.bad or magic != MAGIC or their_code != code:
		why = "That invite is not for this game. Ask for a new one."
	elif protocol != PROTOCOL or theirs != version():
		why = "You have different versions of the game. The host has %s." % version()
	refused = why
	if why != "":
		var no := Packet.new()
		no.put_u8(Say.REFUSE)
		no.put_text(why)
		net.send(no.bytes, true)
		net.drop()
		return
	connected = true
	paused_there = false
	name_there = ""
	stage_there = Stage.LOBBY
	_pick = 0
	guest = null
	_send(Say.WELCOME)
	_send_setup()
	send_stage()
	friend_joined.emit()


func _take_inputs(p: Packet) -> void:
	var got_events: int = p.get_u32()
	var first: int = p.get_u32()
	var count: int = p.get_u8()
	if count > JoinLink.REPEATS:
		return
	var frames: Array[InputFrame] = []
	for i: int in count:
		frames.append(InputFrame.read(p, first + i))
	if p.bad:
		return
	mail.confirm(got_events)
	for f: InputFrame in frames:
		if f.number > _used and f.number <= _used + FURTHEST:
			_frames[f.number] = f
			_newest = maxi(_newest, f.number)
