extends TestCase
## Whole online matches over a pretend bad connection. Slow, so tools/test.ps1
## runs each of these on its own.

const FIVE_MINUTES: int = 60 * 60 * 5
const THREE_MINUTES: int = 60 * 60 * 3


func _play(m: NetMatch, ticks: int) -> void:
	if not m.problems.is_empty():
		check(false, m.problems[0])
		return
	for i: int in ticks:
		if m.sim.phase == MatchSim.Phase.OVER:
			break
		m.tick()
	# Let the last messages land, without new presses.
	m.tuning.fake_loss = 0.0
	for i: int in 60:
		m.wait()
		m._tick_host()
		m.friend.step(SkaterInput.new(), false)
		for e: SimEvent in m.view.events:
			m.friend_events.append(NetMatch._name(e, m.friend.side))


func _check_all(m: NetMatch, name: String) -> void:
	print("      %s: %d lost, %d late, own skater: correction half %.3f, 95%% %.3f, worst %.2f m, jump 99%% %.3f, puck jump 99%% %.3f, score %s" % [
		name, m.bad.lost, m.host.late, NetMatch.share_of(m.friend.corrections, 0.5), NetMatch.share_of(m.friend.corrections, 0.95),
		NetMatch.share_of(m.friend.corrections, 1.0), NetMatch.share_of(m.jumps, 0.99), NetMatch.share_of(m.puck_jumps, 0.99), m.sim.score])
	print("      presses made %s, arrived %s" % [m.pressed, m.arrived])
	check(m.compared > 1000, "the friend's game got hardly any snapshots")
	check(m.worst_desync < 0.01, "the two games disagree by %.3f m about the same tick" % m.worst_desync)
	for i: int in InputFrame.PRESSES:
		check(m.pressed[i] == m.arrived[i], "button %d: pressed %d times, arrived %d" % [i, m.pressed[i], m.arrived[i]])
	var shown: int = m.friend_events.size()
	check(shown > m.host_events.size() - 40, "only %d of %d events shown" % [shown, m.host_events.size()])
	check(m.host_events.slice(0, shown) == m.friend_events, "events differ or came in another order")
	check(m.friend_stats.bad_numbers == 0, "bad numbers on the friend's side")


## Ten minutes in two halves, so they can run side by side.
func test_five_minutes_at_120_ms_with_loss() -> void:
	var m := NetMatch.new(120.0, 15.0, 2.0)
	_play(m, FIVE_MINUTES)
	_check_all(m, "120 ms, 2% lost")


func test_five_more_minutes_at_120_ms_with_loss() -> void:
	var m := NetMatch.new(120.0, 15.0, 2.0, Link.Mode.VERSUS, 11)
	_play(m, FIVE_MINUTES)
	_check_all(m, "120 ms, 2% lost, again")


func test_three_minutes_at_60_ms() -> void:
	var m := NetMatch.new(60.0, 10.0, 1.0, Link.Mode.VERSUS, 2)
	_play(m, THREE_MINUTES)
	_check_all(m, "60 ms, 1% lost")


func test_three_minutes_at_200_ms() -> void:
	var m := NetMatch.new(200.0, 30.0, 5.0, Link.Mode.VERSUS, 3)
	_play(m, THREE_MINUTES)
	_check_all(m, "200 ms, 5% lost")


func test_three_minutes_of_five_on_five_with_every_rule() -> void:
	var m := NetMatch.new(120.0, 15.0, 2.0, Link.Mode.VERSUS, 6, [1, 3, 1, 1, 2, 3, 3, 2, 3, 2])
	_play(m, THREE_MINUTES)
	_check_all(m, "5 on 5, 120 ms, 2% lost")
	var seen: Dictionary[String, int] = {}
	for e: String in m.friend_events:
		seen[e.get_slice(" ", 1)] = seen.get(e.get_slice(" ", 1), 0) + 1
	print("      penalties %d, whistles %d" % [seen.get("penalty", 0), seen.get("whistle", 0)])


func test_three_minutes_of_co_op() -> void:
	var m := NetMatch.new(120.0, 15.0, 2.0, Link.Mode.COOP, 4)
	var shared: int = 0
	if m.problems.is_empty():
		for i: int in THREE_MINUTES:
			m.tick()
			shared += int(m.host_seat.skater == m.friend_seat.skater)
			shared += int(m.sim.skaters[m.friend_seat.skater].team != 0)
	check(shared == 0, "both humans had the same skater for %d ticks" % shared)
	_play(m, 1)
	_check_all(m, "co-op, 120 ms, 2% lost")
