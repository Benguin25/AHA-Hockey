extends TestCase
## The pieces of online play: messages, invites, turning the rink, lost presses.


func _match() -> MatchSim:
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var levels: Array[AiLevel] = [pro, pro]
	var sim := MatchSim.new(rink(), tuning(), load("res://tuning/match.tres") as MatchConfig, 5, levels,
		load("res://tuning/ai.tres") as AiTuning)
	var none: Array[SkaterInput] = []
	none.resize(sim.skaters.size())
	for i: int in 900:
		sim.tick(none)
	return sim


func test_no_fake_bad_internet_is_shipped() -> void:
	var t: NetTuning = load("res://tuning/net.tres") as NetTuning
	check(t.fake_ping == 0.0 and t.fake_jitter == 0.0 and t.fake_loss == 0.0 and t.fake_stall == 0.0, "tuning/net.tres still fakes a bad connection")


func test_penalties_and_shootouts_reach_the_friend() -> void:
	var sim: MatchSim = _match()
	sim.ref.penalties.append(Penalty.new(4, 1, "hooking", 36.0, false))
	sim.ref.delayed.append(Penalty.new(1, 0, "boarding", 90.0, true))
	sim.skaters[4].place = SkaterState.Place.BOX
	sim.shootout = Shootout.new(3, 1)
	sim.shootout.tries = [PackedInt32Array([1, 0]), PackedInt32Array([0, 1, 1])]
	sim.solo = Solo.new(2, true, 0.5)
	for turned: bool in [false, true]:
		var side := Side.new(turned, [3, 3])
		var p := Packet.new()
		Snapshot.write(p, sim, [0, 3], 12, 3)
		var n: Snapshot = Snapshot.read(Packet.from(p.bytes), side, sim.tuning)
		check(n != null, "refused")
		var there: MatchSim = _match()
		n.load_into(there)
		var given: Penalty = there.ref.penalties[0]
		check(given.skater == side.skater(4) and given.team == side.team(1) and given.kind == "hooking" and absf(given.left - 36.0) < 0.1, "penalty changed")
		check(there.ref.delayed[0].major and there.ref.delayed[0].team == side.team(0), "delayed penalty changed")
		check(there.count_of(side.team(1)) == 2, "he is not in the box there")
		check(there.shootout.tries[side.team(1)] == PackedInt32Array([0, 1, 1]) and there.shootout.first == side.team(1), "shootout changed")
		check(there.solo.shooter == side.skater(2) and there.solo.shootout, "shooter changed")


func test_invite_survives_copying_and_catches_mistakes() -> void:
	var a := Invite.new()
	a.addresses = ["127.0.0.1", "127.0.0.2", "127.255.0.9"]
	a.port = 24816
	a.code = 0xfedcba98
	var words: String = a.to_text()
	var b: Invite = Invite.from_text("  " + words.to_lower().insert(9, " ") + "\n")
	check(b != null, "a good invite was refused")
	if b != null:
		check(b.addresses == a.addresses and b.port == a.port and b.code == a.code, "the invite changed on the way")
	for wrong: String in ["", "hello", words.left(-3), words.left(12) + "7" + words.substr(13), words + "AAAA", "AHA-"]:
		if wrong != words:
			check(Invite.from_text(wrong) == null, "accepted a broken invite: " + wrong)


func test_snapshot_says_what_the_host_has() -> void:
	var sim: MatchSim = _match()
	for turned: bool in [false, true]:
		var side := Side.new(turned, [3, 3])
		var p := Packet.new()
		Snapshot.write(p, sim, [0, 3], 12, 3)
		check(p.bytes.size() < 600, "a snapshot is %d bytes" % p.bytes.size())
		var n: Snapshot = Snapshot.read(Packet.from(p.bytes), side, sim.tuning)
		check(n != null, "a good snapshot was refused")
		for s: SkaterState in sim.skaters:
			var there: SkaterState = n.skaters[side.skater(s.id)]
			check(there.pos.distance_to(side.flat(s.pos)) < 0.002, "position changed")
			check(there.vel.distance_to(side.flat(s.vel)) < 0.004, "speed changed")
			check(there.team == side.team(s.team), "team changed")
			check(absf(angle_difference(there.facing, side.angle(s.facing))) < 0.001, "facing changed")
			var stick: Vector2 = Skating.blade(there, sim.tuning)
			check(stick.distance_to(side.flat(Skating.blade(s, sim.tuning))) < 0.01, "the stick is on the wrong side")
			for name: StringName in Snapshot.SKATER_TIMERS:
				# Sent as half floats, which are good to one part in 2048.
				var close: float = maxf(0.002, absf(float(s.get(name))) / 2048.0)
				check(absf(float(there.get(name)) - float(s.get(name))) < close, "%s changed" % name)
			for name: StringName in Snapshot.SKATER_FLAGS:
				check(there.get(name) == s.get(name), "%s changed" % name)
		for g: GoalieState in sim.goalies:
			var there: GoalieState = n.goalies[side.team(g.team)]
			for i: int in g.parts.size():
				check(there.parts[i].b.distance_to(side.place(g.parts[i].b)) < 0.01, "a goalie's %s moved" % g.parts[i].name)
		check(n.score[side.team(0)] == sim.score[0], "score changed")


## Anything from outside may be broken or made up. It must never crash or get in.
func test_junk_messages_are_ignored() -> void:
	var sim: MatchSim = _match()
	var good := Packet.new()
	Snapshot.write(good, sim, [0, 3], 12, 3)
	var side := Side.new(true, [3, 3])
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for cut: int in good.bytes.size():
		check(Snapshot.read(Packet.from(good.bytes.slice(0, cut)), side, sim.tuning) == null, "took a snapshot cut at %d" % cut)
	var m := NetMatch.new(0.0, 0.0, 0.0)
	for i: int in 3000:
		var junk := PackedByteArray()
		junk.append(rng.randi_range(0, Link.Say.size()))
		junk.append(m.host.match_number)
		for k: int in rng.randi_range(0, 400):
			junk.append(rng.randi() & 0xff)
		# A real goodbye is not junk.
		if junk[0] != Link.Say.BYE and junk[0] != Link.Say.START and junk[0] != Link.Say.REFUSE and junk[0] != Link.Say.PAUSE:
			m.host._hear(m.host.guests[0], junk[0], _after_type(junk))
			m.friend._hear(junk[0], _after_type(junk))
		if i % 20 == 0:
			m.tick()
	check(m.stats.bad_numbers == 0 and m.friend_stats.bad_numbers == 0, "junk became a bad number")
	check(m.sim.skaters[0].pos.is_finite(), "junk broke the host's game")


func _after_type(junk: PackedByteArray) -> Packet:
	var p: Packet = Packet.from(junk)
	p.get_u8()
	return p


func test_a_press_whose_messages_were_lost_still_happens() -> void:
	var reader := PressReader.new()
	var last := InputFrame.new()
	var input := SkaterInput.new()
	last = InputFrame.take(input, false, last)
	check(not reader.read(last).down[0], "shoot is down before any press")
	# Pressed and let go in frames that never arrive.
	input.shoot = true
	last = InputFrame.take(input, true, last)
	input.shoot = false
	last = InputFrame.take(input, false, last)
	var order: PressReader.Order = reader.read(last)
	check(order.down[0] and order.switched, "the lost press never came")
	order = reader.read(last)
	check(not order.down[0] and not order.switched, "the lost press came twice")
	# Held, then let go and pressed again out of sight: that is a new press.
	input.shoot = true
	last = InputFrame.take(input, false, last)
	check(reader.read(last).down[0], "a normal press is late")
	input.shoot = false
	last = InputFrame.take(input, false, last)
	input.shoot = true
	last = InputFrame.take(input, false, last)
	check(not reader.read(last).down[0], "no gap between two presses")
	check(reader.read(last).down[0], "the second press got lost")


func test_lobby_names_ready_and_changes() -> void:
	var hall: LoopTransport = LoopTransport.hall()
	var t: NetTuning = load("res://tuning/net.tres") as NetTuning
	var a := Online.new(t)
	var b := Online.new(t)
	a.host = HostLink.new(hall, t)
	check(a.status_there() == "OPEN", "an empty spot is " + a.status_there())
	a.mark_invited()
	check(a.status_there() == "INVITED", "after copying it is " + a.status_there())
	b.join = JoinLink.new(hall.let_in(), t)
	a.host.poll(0.0)
	check(a.status_there() == "JOINING", "on his way in he is " + a.status_there())
	a.host.name_here = "ANNA"
	b.join.name_here = "a very\nlong name indeed"
	a.host.propose(LobbySetup.new())
	var talk := func() -> void:
		for i: int in 4:
			a.host.poll(0.0)
			b.join.poll(0.0)
	talk.call()
	check(b.friend_name() == "ANNA" and a.friend_name() == "A VERYLONG", "names are %s and %s" % [b.friend_name(), a.friend_name()])
	check(b.setup().same(a.setup()), "the friend sees another setup")
	check(a.status_there() == "NOT READY" and b.status_there() == "READY" and not a.can_start(), "wrong before he is ready")
	b.join.set_stage(Link.Stage.READY)
	talk.call()
	check(a.can_start() and a.status_there() == "READY", "ready did not arrive")
	# He pressed READY just before he saw the change, so it does not count.
	b.join.set_stage(Link.Stage.LOBBY)
	b.join.set_stage(Link.Stage.READY)
	var other := LobbySetup.new()
	var plain: Array[int] = [1, 100, 1, 1, 60, 1, 2]
	other.rules = plain
	for i: int in GameSettings.sliders().all.size():
		other.rules.append(i * 5)
	other.step = LobbySetup.Step.RULES
	a.host.propose(other)
	talk.call()
	check(not a.can_start() and b.status_here() == "NOT READY", "still ready for a game he had not seen")
	check(b.setup().size() == 5 and b.setup().step == LobbySetup.Step.RULES and b.setup().rules == other.rules, "the change did not arrive")
	b.join.set_stage(Link.Stage.READY)
	talk.call()
	a.host.start_match(League.Matchup.new(), 4, 1, 0, 0, other.rules, GameSettings.config_for(4, other.rules), load("res://tuning/sim.tres") as SimTuning)
	talk.call()
	check(a.status_there() == "LOADING" and b.status_there() == "LOADING", "not loading but " + a.status_there())
	b.join.set_ready()
	a.host.set_ready()
	talk.call()
	check(a.status_there() == "PLAYING" and b.status_there() == "PLAYING", "not playing but " + a.status_there())
	b.join.set_stage(Link.Stage.RESULTS)
	talk.call()
	check(a.status_there() == "AFTER GAME", "after the game he is " + a.status_there())
	a.back_to_lobby()
	b.back_to_lobby()
	talk.call()
	check(a.status_there() == "NOT READY" and b.status_there() == "READY", "back in the lobby he is " + a.status_there())


func test_the_friend_picks_his_own_team_and_jersey() -> void:
	var hall: LoopTransport = LoopTransport.hall()
	var t: NetTuning = load("res://tuning/net.tres") as NetTuning
	var a := HostLink.new(hall, t)
	var b := JoinLink.new(hall.let_in(), t)
	var lineup := GameSettings.new()
	var offer := func(mode: Link.Mode) -> void:
		var next := LobbySetup.new()
		next.mode = mode
		next.team = lineup.team
		next.foe = lineup.foe
		next.wear = lineup.wear
		a.propose(next)
	var heard := func(team: int, jersey: int) -> void:
		lineup.take(1, team, jersey)
		offer.call(Link.Mode.VERSUS)
	a.friend_picked.connect(heard)
	var talk := func() -> void:
		for i: int in 4:
			a.poll(0.0)
			b.poll(0.0)
	offer.call(Link.Mode.VERSUS)
	talk.call()
	check(not b.has_picked() and b.is_settled(), "he picked something by himself")
	b.pick(5, League.Wear.SPECIAL)
	check(not b.is_settled(), "settled before the host heard it")
	talk.call()
	check(b.is_settled() and b.setup.foe == 5 and b.setup.wear.y == League.Wear.SPECIAL, "his pick did not count: %d in %d" % [b.setup.foe, b.setup.wear.y])
	# The host changes his own team: the friend stays ready, and settled.
	b.set_stage(Link.Stage.READY)
	talk.call()
	lineup.take(0, 3, League.Wear.HOME)
	offer.call(Link.Mode.VERSUS)
	talk.call()
	check(b.setup.team == 3 and b.is_settled(), "the host's new team did not arrive")
	check(a.others()[0].stage == Link.Stage.READY and b.myself.stage == Link.Stage.READY, "another team made him not ready")
	# Both may have the same team.
	b.pick(3, League.Wear.HOME)
	talk.call()
	check(b.is_settled() and b.setup.foe == 3 and b.setup.team == 3, "he did not get the host's team")
	b.pick(5, League.Wear.HOME)
	talk.call()
	# In co-op the host picks both teams.
	offer.call(Link.Mode.COOP)
	talk.call()
	check(a.others()[0].stage != Link.Stage.READY, "still ready for another mode")
	b.pick(6, League.Wear.HOME)
	talk.call()
	check(b.is_settled(), "he still waits for an answer in co-op")
	check(lineup.foe == 5 and b.setup.foe == 5, "a co-op friend changed a team")
	# Nonsense changes nothing.
	b.pick(200, 9)
	talk.call()
	check(lineup.foe == 5, "a team that does not exist was picked")
	a.friend_picked.disconnect(heard)


## Over the real connection, on this PC only.
func test_friend_leaves_the_lobby_and_comes_back_on_the_same_invite() -> void:
	var t: NetTuning = load("res://tuning/net.tres") as NetTuning
	Online.only_this_pc = true
	var a := Online.new(t)
	a.open_host()
	check(a.invite != "", "no invite")
	a.host.propose(LobbySetup.new())
	a.mark_invited()
	for round_number: int in 2:
		var b := Online.new(t)
		b.player_name = "BUDDY"
		b.open_join(a.invite)
		_wait_for([a, b], func() -> bool: return a.status_there() == "NOT READY")
		check(a.status_there() == "NOT READY" and a.friend_name() == "BUDDY", "visit %d: he is %s" % [round_number, a.status_there()])
		b.join.set_stage(Link.Stage.READY)
		_wait_for([a, b], a.can_start)
		check(a.can_start(), "visit %d: ready did not count" % round_number)
		b.close()
		_wait_for([a, b], func() -> bool: return a.status_there() == "LEFT")
		check(a.status_there() == "LEFT" and not a.can_start(), "visit %d: after leaving he is %s" % [round_number, a.status_there()])
	a.close()


func _wait_for(both: Array[Online], done: Callable) -> void:
	for i: int in 600:
		for one: Online in both:
			one.poll()
		if done.call():
			return
		OS.delay_msec(5)


func test_wrong_code_or_version_is_refused() -> void:
	for wrong: String in ["code", "version"]:
		var hall: LoopTransport = LoopTransport.hall()
		var end: LoopTransport = hall.let_in()
		var t: NetTuning = load("res://tuning/net.tres") as NetTuning
		var host := HostLink.new(hall, t)
		host.code = 5
		var said := PackedStringArray()
		var friend := JoinLink.new(end, t)
		friend.failed.connect(func(why: String) -> void: said.append(why))
		var hello := Packet.new()
		hello.put_u8(Link.Say.HELLO)
		hello.put_u32(Link.MAGIC)
		hello.put_u16(Link.PROTOCOL)
		hello.put_text(Link.version() if wrong == "code" else "0.0.1")
		hello.put_u32(6 if wrong == "code" else 5)
		friend._said_hello = true
		end.send(hello.bytes, true)
		host.poll(0.0)
		friend.poll(0.0)
		check(not host.connected and not friend.connected, "let in with the wrong " + wrong)
		check(said.size() == 1, "was not told about the wrong %s once, but %s" % [wrong, said])


## When the friend goes quiet the AI plays his skater, and he gets him back.
func test_ai_minds_the_skater_while_the_friend_is_silent() -> void:
	var m := NetMatch.new(60.0, 0.0, 0.0)
	for i: int in 200:
		m.tick()
	check(m.host.take_orders()[1] != null, "the friend had no control to begin with")
	for i: int in 120:
		m.now += 1000.0 / 60.0
		m._tick_host()
	check(m.host.take_orders()[1] == null, "nobody took over the silent friend's skater")
	for i: int in 60:
		m.tick()
	check(m.host.take_orders()[1] != null, "he did not get his skater back")


## The same connection the real game uses, on this PC only.
func test_two_ends_meet_over_enet() -> void:
	var a := EnetTransport.new()
	var b := EnetTransport.new()
	var port: int = 24900 + OS.get_process_id() % 500
	check(a.host(port, "127.0.0.1") == OK, "could not host")
	# One wrong address in the invite must not matter.
	check(b.join(["127.0.0.3", "127.0.0.1"], port) == OK, "could not join")
	var heard: Array[PackedByteArray] = []
	var sent: bool = false
	var line: Transport
	for i: int in 300:
		a.poll(0.0)
		b.poll(0.0)
		for came: Transport in a.arrivals():
			line = came
		if b.state == Transport.State.OPEN and not sent:
			sent = true
			b.send(PackedByteArray([1, 2, 3]), true)
		if line != null:
			heard.append_array(line.receive())
		if not heard.is_empty():
			break
		OS.delay_msec(5)
	check(heard.size() == 1 and heard[0] == PackedByteArray([1, 2, 3]), "the message did not arrive")
	b.close()
	for i: int in 100:
		a.poll(0.0)
		if line != null and line.state != Transport.State.OPEN:
			break
		OS.delay_msec(5)
	check(line != null and line.state == Transport.State.CLOSED and a.state == Transport.State.OPENING, "the host did not notice him leave")
	a.close()


## The host's router stays shut, so he calls the friend. The match is still his.
func test_the_host_can_call_a_friend_with_his_code() -> void:
	var t: NetTuning = load("res://tuning/net.tres") as NetTuning
	Online.only_this_pc = true
	var a := Online.new(t)
	a.open_host()
	a.host.propose(LobbySetup.new())
	var own: String = a.invite
	a.call_friend(own)
	check(not a.host.calling, "called himself with his own invite")
	for round_number: int in 2:
		var b := Online.new(t)
		b.player_name = "BUDDY"
		b.open_door()
		check(b.invite.begins_with(Invite.FRIEND_START), "no friend code: %s" % b.invite)
		a.call_friend(b.invite)
		_wait_for([a, b], func() -> bool: return a.status_there() == "NOT READY")
		check(a.friend_name() == "BUDDY" and b.connected(), "visit %d: he is %s, '%s'" % [round_number, a.status_there(), a.status])
		b.join.set_stage(Link.Stage.READY)
		_wait_for([a, b], a.can_start)
		check(a.can_start(), "visit %d: ready did not count" % round_number)
		b.close()
		_wait_for([a, b], func() -> bool: return a.host.guests.is_empty())
		check(not a.connected() and not a.host.calling and a.status.contains("left"), "after he left: '%s'" % a.status)
	# His own invite works again afterwards.
	var c := Online.new(t)
	c.open_join(own)
	_wait_for([a, c], a.connected)
	check(a.connected(), "nobody can join the ordinary way any more")
	c.close()
	a.close()


func test_a_stranger_at_the_friends_door_hears_nothing() -> void:
	for right: bool in [false, true]:
		var ends: Array[LoopTransport] = LoopTransport.pair()
		var friend := JoinLink.new(ends[1], load("res://tuning/net.tres") as NetTuning)
		friend.waiting = true
		friend.code = 5
		friend.poll(0.0)
		check(ends[0].receive().is_empty(), "he spoke before anybody knocked")
		var knock := Packet.new()
		knock.put_u8(Link.Say.KNOCK)
		knock.put_u32(Link.MAGIC)
		knock.put_u32(5 if right else 6)
		ends[0].send(knock.bytes, true)
		friend.poll(16.0)
		check(ends[0].receive().size() == int(right), "wrong answer to a %s code" % right)
		check((ends[1].state == Transport.State.OPEN) == right, "a wrong code was not dropped")


func test_connection_is_judged_by_its_gaps() -> void:
	var t: NetTuning = load("res://tuning/net.tres") as NetTuning
	for want: LineQuality.Level in [LineQuality.Level.GOOD, LineQuality.Level.UNSTABLE, LineQuality.Level.BAD]:
		var line := LineQuality.new(t)
		var hole: float = [50.0, 180.0, 400.0][want]
		var next: float = 0.0
		for i: int in 600:
			var now: float = i * 1000.0 / 60.0
			if now >= next:
				line.heard(now)
				next = now + (hole if i % 120 < 3 else 30.0)
			line.step(now, 40.0, true)
		check(line.level == want, "a hole of %.0f ms is called %s" % [hole, LineQuality.WORDS[line.level]])
		check(line.summary().contains("40 ms"), "summary is '%s'" % line.summary())


## What the friend's replays are made from is the host's match, however bad the line.
func test_the_friends_replay_is_the_hosts_match() -> void:
	var m := NetMatch.new(120.0, 40.0, 4.0, Link.Mode.VERSUS, 8)
	m.tuning.fake_stall = 200.0
	var worst: float = 0.0
	var compared: Array[int] = [0]
	var off: Array[float] = []
	m.friend.truth_moved.connect(func() -> void:
		var at: MatchSim = m.friend.truth
		if not m.truth.has(at.tick_count) or at.phase != MatchSim.Phase.PLAY:
			return
		compared[0] += 1
		for i: int in at.skaters.size():
			off.append(at.skaters[m.friend.side.skater(i)].pos.distance_to(m.friend.side.flat(m.truth[at.tick_count][i]))))
	for i: int in 60 * 40:
		m.tick()
	worst = NetMatch.share_of(off, 0.999)
	check(compared[0] > 600, "only %d ticks compared" % compared[0])
	check(worst < 0.35, "somebody was %.2f m from where he was" % worst)
