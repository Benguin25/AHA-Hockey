extends TestCase
## Replays: the right moment is kept, it plays back what happened, and online
## nobody goes on until both are done.


func _playing() -> MatchSim:
	var sim: MatchSim = match_sim(3)
	sim.phase = MatchSim.Phase.PLAY
	return sim


func _record(replay: Replay, sim: MatchSim, ticks: int, extra: Array[SimEvent] = []) -> void:
	for i: int in ticks:
		sim.skaters[0].pos.x += 0.01
		replay.record(sim, extra if i == 0 else ([] as Array[SimEvent]))


func _event(type: StringName, detail: String = "", skater: int = 0, other: int = 3) -> SimEvent:
	return SimEvent.new(type, 0, Vector3.ZERO, skater, 12.0, detail, 0, other)


func test_the_best_moment_since_the_last_whistle_is_kept() -> void:
	var sim: MatchSim = _playing()
	var replay := Replay.new(sim)
	_record(replay, sim, 100)
	check(not replay.ready(), "nothing happened, so nothing to show")
	_record(replay, sim, 100, [_event(SimEvent.HIT, "down")])
	check(not replay.ready(), "an ordinary hit is not worth it")
	_record(replay, sim, 100, [_event(SimEvent.HIT, "smash")])
	check(replay.ready() and replay.best.kind == SimEvent.HIT and replay.best.skater == 3, "the huge hit should be kept")
	_record(replay, sim, 100, [_event(SimEvent.GOAL)])
	_record(replay, sim, 10, [_event(SimEvent.HIT, "smash")])
	check(replay.best.kind == SimEvent.GOAL, "the goal should win")
	_record(replay, sim, 1, [_event(SimEvent.FACEOFF_SET)])
	check(not replay.ready(), "it is gone at the next faceoff")


func test_an_old_hit_is_not_shown() -> void:
	var sim: MatchSim = _playing()
	var replay := Replay.new(sim)
	_record(replay, sim, 100)
	_record(replay, sim, 60 * 14, [_event(SimEvent.HIT, "smash")])
	check(replay.ready(), "14 seconds is still fresh")
	_record(replay, sim, 60 * 4)
	check(not replay.ready(), "18 seconds is too long ago")


func test_a_jump_starts_before_the_fall() -> void:
	var sim: MatchSim = _playing()
	var replay := Replay.new(sim)
	_record(replay, sim, 100)
	sim.skaters[3].down = true
	_record(replay, sim, 200, [_event(SimEvent.HIT, "smash")])
	check(Replay.run_up(replay.tape, 50, 45, 600) == 5, "nobody is down yet, so a short run-up will do")
	var from: int = Replay.run_up(replay.tape, 290, 45, 600)
	check(from < 100 and from > 90, "he fell at 100, but it starts at %d" % from)
	check(Replay.run_up(replay.tape, 290, 45, 120) >= 169, "never longer than the longest")


func _shown(replay: Replay) -> Array[String]:
	var seen: Array[String] = []
	while replay.ready():
		seen.append(replay.best.foul if replay.best.foul != "" else String(replay.best.kind))
		replay.begin()
		replay.finish()
	return seen


func test_one_replay_a_stop() -> void:
	var sim: MatchSim = _playing()
	var replay := Replay.new(sim)
	_record(replay, sim, 100)
	_record(replay, sim, 100, [_event(SimEvent.ARM_UP, "hooking", 1, 4)])
	_record(replay, sim, 100, [_event(SimEvent.ARM_UP, "high_stick", 2, 5)])
	_record(replay, sim, 100, [_event(SimEvent.HIT, "smash"), _event(SimEvent.ARM_UP, "boarding")])
	_record(replay, sim, 60 * 20)
	_record(replay, sim, 100, [_event(SimEvent.GOAL)])
	_record(replay, sim, 60, [_event(SimEvent.PENALTY, "hooking", 1, -1), _event(SimEvent.PENALTY, "boarding", 0, -1)])
	var seen: Array[String] = _shown(replay)
	check(seen == ["goal"], "a goal beats them all, showed %s" % [seen])
	# The next stop: a huge hit after a foul by somebody else.
	_record(replay, sim, 100, [_event(SimEvent.FACEOFF_SET)])
	_record(replay, sim, 100, [_event(SimEvent.ARM_UP, "hooking", 1, 4)])
	_record(replay, sim, 100, [_event(SimEvent.HIT, "smash")])
	_record(replay, sim, 60, [_event(SimEvent.PENALTY, "hooking", 1, -1)])
	seen = _shown(replay)
	check(seen == ["hooking"], "the penalty and nothing else, showed %s" % [seen])
	# One nobody called loses to the hit.
	_record(replay, sim, 100, [_event(SimEvent.FACEOFF_SET)])
	_record(replay, sim, 100, [_event(SimEvent.ARM_UP, "hooking", 1, 4)])
	_record(replay, sim, 100, [_event(SimEvent.HIT, "smash")])
	seen = _shown(replay)
	check(seen == ["hit"], "only the hit, showed %s" % [seen])
	# A long delayed penalty, that was a huge hit too.
	_record(replay, sim, 100, [_event(SimEvent.FACEOFF_SET)])
	_record(replay, sim, 60 * 20, [_event(SimEvent.ARM_UP, "boarding"), _event(SimEvent.HIT, "smash")])
	_record(replay, sim, 60, [_event(SimEvent.PENALTY, "boarding", 0, -1)])
	seen = _shown(replay)
	check(seen == ["boarding"], "even 20 seconds later, showed %s" % [seen])


func test_a_huge_hit_that_was_a_foul_is_shown_once() -> void:
	var sim: MatchSim = _playing()
	var replay := Replay.new(sim)
	_record(replay, sim, 100)
	_record(replay, sim, 100, [_event(SimEvent.ARM_UP, "charging"), _event(SimEvent.HIT, "smash")])
	_record(replay, sim, 10, [_event(SimEvent.PENALTY, "charging", 0, -1)])
	check(replay.ready() and replay.best.kind == SimEvent.HIT and replay.best.foul == "charging" and replay.best.by == 0, "the hit should carry its name")
	replay.begin()
	replay.finish()
	check(not replay.ready(), "it came by twice")


func test_it_shows_what_happened_in_slow_motion_and_ends() -> void:
	var sim: MatchSim = _playing()
	var replay := Replay.new(sim)
	_record(replay, sim, 200)
	var hit_at: float = sim.skaters[0].pos.x
	_record(replay, sim, 120, [_event(SimEvent.HIT, "smash")])
	var real: float = sim.skaters[0].pos.x
	check(replay.ready(), "nothing to show")
	replay.begin()
	var ticks: int = 0
	var hits: int = 0
	var slowest: float = 1.0
	while replay.advance(MatchSim.DT) and ticks < 1000:
		ticks += 1
		slowest = minf(slowest, replay.speed)
		while replay.next_frame() != null:
			for e: SimEvent in replay.stage.events:
				hits += int(e.type == SimEvent.HIT)
				check(absf(replay.stage.skaters[0].pos.x - hit_at) < 0.02, "he was somewhere else when it happened")
	check(hits == 1, "the hit came by %d times" % hits)
	check(slowest < 0.4, "never slower than %.2f" % slowest)
	check(ticks > 150 and ticks < 420, "it took %.1f s" % (ticks / 60.0))
	check(sim.skaters[0].pos.x == real, "the real match moved")


func test_online_both_have_to_see_it_or_skip_it() -> void:
	var m := NetMatch.new(80.0, 10.0, 1.0, Link.Mode.VERSUS, 5)
	var called: Array[int] = [0]
	m.friend.replay_called.connect(func() -> void: called[0] += 1)
	m.host.call_replay()
	check(m.host.in_replay(), "the host should wait at once")
	for i: int in 60:
		m.wait()
	check(called[0] == 1 and m.friend.in_replay(), "the friend was not told")
	m.host.set_skip()
	for i: int in 60:
		m.wait()
	check(not m.host.skipped() and not m.friend.skipped(), "one skip is not enough")
	m.friend.set_skip()
	for i: int in 60:
		m.wait()
	check(m.host.skipped() and m.friend.skipped(), "both skipped")
	m.host.set_hurry()
	for i: int in 60:
		m.wait()
	check(m.friend.people[0].hurry and not m.friend.hurried(), "the friend should know who is in a hurry")
	m.host.set_seen()
	for i: int in 60:
		m.wait()
	check(m.host.in_replay() and m.friend.in_replay(), "the friend is still watching")
	m.friend.set_seen()
	for i: int in 60:
		m.wait()
	check(not m.host.in_replay() and not m.friend.in_replay(), "both are done")


func test_a_hit_after_the_whistle_is_only_shown_if_it_is_called() -> void:
	for called: bool in [false, true]:
		var sim: MatchSim = _playing()
		var replay := Replay.new(sim)
		_record(replay, sim, 100)
		sim.phase = MatchSim.Phase.DEAD
		_record(replay, sim, 10)
		var hit: Array[SimEvent] = [_event(SimEvent.HIT, "smash"), _event(SimEvent.INJURY, "", 3), _event(SimEvent.GLASS_BREAK, "", 3)]
		if called:
			hit.append(_event(SimEvent.PENALTY, "roughing"))
		_record(replay, sim, 100, hit)
		check(_shown(replay) == (["roughing"] if called else []), "called %s" % called)


func test_a_hit_just_before_the_whistle_is_still_shown() -> void:
	var sim: MatchSim = _playing()
	var replay := Replay.new(sim)
	_record(replay, sim, 100)
	sim.phase = MatchSim.Phase.DEAD
	_record(replay, sim, 100, [_event(SimEvent.HIT, "smash")])
	check(replay.ready() and replay.best.kind == SimEvent.HIT, "the whistle came in the same tick")


func test_a_knockout_in_a_fight_is_not_shown() -> void:
	for dead: bool in [false, true]:
		var sim: MatchSim = _playing()
		var replay := Replay.new(sim)
		_record(replay, sim, 100)
		if dead:
			sim.phase = MatchSim.Phase.DEAD
			_record(replay, sim, 10)
		_record(replay, sim, 100, [_event(SimEvent.INJURY, "knockout", 3)])
		check(not replay.ready(), "dead %s: the knockout is shown" % dead)


## The hardest hit is kept until the period is over, through every whistle after it.
func test_the_hit_of_the_period() -> void:
	var sim := MatchSim.new(load("res://tuning/rink.tres") as RinkSpec, load("res://tuning/sim.tres") as SimTuning, load("res://tuning/match.tres") as MatchConfig, 3)
	var replay := Replay.new(sim)
	var hits: Dictionary[int, SimEvent] = {60: SimEvent.new(SimEvent.HIT, 60, Vector3.ZERO, 0, 9.0, "down", 0, 3),
		200: SimEvent.new(SimEvent.HIT, 200, Vector3(1, 0, 0), 1, 14.0, "smash", 0, 4), 420: SimEvent.new(SimEvent.HIT, 420, Vector3.ZERO, 2, 11.0, "down", 0, 5),
		460: SimEvent.new(SimEvent.HIT, 460, Vector3.ZERO, 2, 30.0, "stagger", 0, 5)}
	var none: Array[SimEvent] = []
	check(replay.hit_of_period() == null, "nobody was hit yet")
	for tick: int in 700:
		var events: Array[SimEvent] = []
		if hits.has(tick):
			events.append(hits[tick])
		if tick == 230:
			# A whistle right after it cuts it short, but does not lose it.
			events.append(SimEvent.new(SimEvent.FACEOFF_SET, tick, Vector3.ZERO))
		replay.record(sim, events)
	var best: Replay.Moment = replay.hit_of_period()
	check(best != null and best.by == 1 and best.skater == 4, "the smash is the one")
	check(best.clip.size() > 60 and best.clip.any(func(f: Replay.Frame) -> bool: return hits[200] in f.events), "and it is in the clip")
	replay.begin_old(best)
	check(replay.is_hardest() and replay.showing, "it can be shown")
	replay.finish()
	replay.record(sim, [SimEvent.new(SimEvent.PERIOD_START, 701, Vector3.ZERO)] as Array[SimEvent])
	check(replay.hit_of_period() == null, "a new period starts from nothing")
	replay.record(sim, [SimEvent.new(SimEvent.HIT, 702, Vector3.ZERO, 0, 9.0, "down", 0, 3)] as Array[SimEvent])
	for i: int in 100:
		replay.record(sim, none)
	check(replay.hit_of_period() != null and not replay.is_hardest(), "a softer one is not the hit of the game")


func test_chirps() -> void:
	for line: String in Chirps.HUGE + Chirps.BIG:
		check(line.length() <= 28, "%s fits" % line)
	check(Chirps.line_for(true, 77) == Chirps.line_for(true, 77), "the same on every screen")
	var said: int = 0
	for tick: int in 300:
		said += int(Chirps.speaks(false, tick))
	check(said > 60 and said < 140, "%d of 300 smaller hits get one" % said)
