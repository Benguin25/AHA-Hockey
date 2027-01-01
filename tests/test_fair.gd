extends TestCase
## Fair online: the host's own keys wait as long as his friends' do.


## A host with friends on these sides (0 with him, 1 against him), and the ping of each.
func _game(sides: Array[int], pings: Array[float], fair: bool) -> HostLink:
	var hall: LoopTransport = LoopTransport.hall()
	var host := HostLink.new(hall, load("res://tuning/net.tres") as NetTuning)
	var setup := LobbySetup.new()
	setup.rules = GameSettings.new().rules()
	setup.fair = fair
	setup.box = MenuBoxes.Box.POND
	host.propose(setup)
	var friends: Array[JoinLink] = []
	var now: float = 0.0
	for side: int in sides:
		friends.append(JoinLink.new(hall.let_in(), host.tuning))
		for i: int in 8:
			now += 20.0
			host.poll(now)
			for f: JoinLink in friends:
				f.poll(now)
	check(friends[0].setup != null and friends[0].setup.fair == fair, "the friend does not see the setting")
	check(friends[0].setup != null and friends[0].setup.box == MenuBoxes.Box.POND, "the friend does not see what the host points at")
	for i: int in sides.size():
		var line: NetTuning = host.tuning.duplicate() as NetTuning
		line.fake_ping = pings[i]
		host.guests[i].net = BadNet.new(host.guests[i].net, line)
		host.guests[i].person.team = sides[i]
	var config: MatchConfig = GameSettings.config_for(4, setup.rules)
	host.start_match(League.Matchup.new(), 4, 1, 0, 0, setup.rules, config, load("res://tuning/sim.tres") as SimTuning)
	return host


func test_the_wait_is_the_ping_of_the_quickest_foe() -> void:
	check(_game([1], [50.0], true).fair_ticks() == 3, "50 ms are 3 ticks")
	check(_game([1], [400.0], true).fair_ticks() == int((load("res://tuning/net.tres") as NetTuning).fair_most), "a bad line makes him wait forever")
	check(_game([1, 1], [400.0, 33.0], true).fair_ticks() == 2, "one bad line slows him down")
	check(_game([0, 1], [17.0, 50.0], true).fair_ticks() == 3, "a friend on his own side counts")


func test_no_wait_when_off_or_together() -> void:
	check(not _game([1], [50.0], false).is_fair(), "it waits while it is off")
	check(not _game([0], [50.0], true).is_fair(), "it waits in co-op")


func test_keys_come_out_later_and_none_is_lost() -> void:
	for wait: int in [0, 3, 5]:
		var fair := FairWait.new()
		fair.wait = wait
		var came: int = -1
		for tick: int in 20:
			var input := SkaterInput.new()
			input.shoot = tick == 8
			if fair.take(input, false).down[InputFrame.Press.SHOOT] and came < 0:
				came = tick
		check(came == 8 + wait, "with a wait of %d the press came on tick %d" % [wait, came])
	# One tap on every sixth tick, while the wait goes up and down.
	var fair := FairWait.new()
	var pressed: int = 0
	var arrived: int = 0
	var switched: int = 0
	for tick: int in 620:
		if tick % 50 == 0:
			fair.wait = [0, 5, 2, 4, 1][tick / 50 % 5]
		var tap: bool = tick % 6 == 0 and tick < 600
		var input := SkaterInput.new()
		input.pass_puck = tap
		pressed += int(tap)
		var order: PressReader.Order = fair.take(input, tap)
		arrived += int(order.input().pass_puck)
		switched += int(order.switched)
	check(pressed == arrived and pressed == switched, "pressed %d, passes %d, switches %d" % [pressed, arrived, switched])


func test_the_wait_changes_at_faceoffs_only() -> void:
	var host: HostLink = _game([1], [50.0], true)
	(host.guests[0].net as BadNet).tuning.fake_ping = 17.0
	host.take_own(SkaterInput.new(), false, false)
	check(host._fair.wait == 3, "it changed in the middle of a play")
	host.take_own(SkaterInput.new(), false, true)
	check(host._fair.wait == 1, "it did not change at the faceoff")
