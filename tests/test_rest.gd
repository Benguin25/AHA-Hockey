extends TestCase
## Between two periods, and the numbers that are shown there and after the game.


func test_online_the_next_period_waits_for_everybody_but_not_for_ever() -> void:
	var m := NetMatch.new(80.0, 10.0, 1.0, Link.Mode.VERSUS, 5)
	var called: Array[int] = [0]
	m.friend.rest_called.connect(func() -> void: called[0] += 1)
	m.host.call_rest()
	for i: int in 60:
		m.wait()
	check(called[0] == 1 and m.friend.resting() and m.host.resting(), "the friend was not told")
	m.host.set_rested()
	for i: int in 60:
		m.wait()
	check(m.friend.resting() and m.host.resting(), "the friend was not ready")
	m.friend.set_rested()
	for i: int in 60:
		m.wait()
	check(not m.friend.resting() and not m.host.resting(), "both are ready")
	m.host.call_rest()
	m.host.set_rested()
	for i: int in roundi((m.host.tuning.rest_seconds - 1.0) * 60.0):
		m.wait()
	check(m.friend.resting() and m.host.resting(), "too early")
	for i: int in 120:
		m.wait()
	check(not m.friend.resting() and not m.host.resting(), "still waiting for somebody who is asleep")


func _event(type: StringName, team: int, skater: int, detail: String = "", other: int = -1) -> SimEvent:
	return SimEvent.new(type, 0, Vector3(0, 0, -20), skater, 5.0, detail, team, other)


func test_the_three_stars_are_the_ones_who_did_the_most() -> void:
	var sim: MatchSim = match_sim(3)
	var stats := MatchStats.new()
	var story: Array[SimEvent] = [_event(SimEvent.PICKUP, 0, 1), _event(SimEvent.PASS, 0, 1), _event(SimEvent.PICKUP, 0, 0), _event(SimEvent.SHOT, 0, 0),
		_event(SimEvent.GOAL, 0, 0), _event(SimEvent.PICKUP, 1, 3), _event(SimEvent.PICKUP, 0, 0), _event(SimEvent.GOAL, 0, 0), _event(SimEvent.PENALTY, 1, 4, "tripping")]
	for i: int in 3:
		story.append(_event(SimEvent.SAVE, 1, -1))
	for e: SimEvent in story:
		sim.events = [e]
		stats.update(sim)
	sim.score = [2, 0]
	check(stats.men[Vector2i(0, 0)]["goal"] == 2, "two goals")
	check(stats.men[Vector2i(0, 1)].get("assist", 0) == 1, "one assist, and none for a goal after the others had it")
	check(stats.men[Vector2i(1, MatchStats.GOALIE)]["against"] == 2, "two went in")
	var best: Array[Vector2i] = stats.stars(sim, load("res://tuning/stars.tres") as StarTuning)
	check(best.size() == 3 and best[0] == Vector2i(0, 0) and best[1] == Vector2i(0, 1), "the stars are %s" % [best])
	check(stats.sheet.size() == 3 and stats.sheet[2]["detail"] == "tripping", "the sheet: %s" % [stats.sheet])
	check(StarsCard.told(stats.men[best[0]]) == "2 goals", "said: " + StarsCard.told(stats.men[best[0]]))


func test_the_last_thirty_seconds_and_the_goals_are_kept_past_a_whistle() -> void:
	var sim: MatchSim = match_sim(3)
	var replay := Replay.new(sim)
	var nothing: Array[SimEvent] = []
	for i: int in 200:
		replay.record(sim, [_event(SimEvent.GOAL, 0, 0)] as Array[SimEvent] if i == 100 else nothing)
	check(replay.goals.size() == 1 and replay.goals[0].frames.size() > 20, "the goal was not kept")
	replay.record(sim, [_event(SimEvent.FACEOFF_SET, -1, -1)])
	check(replay.tape.size() == 201 and replay.tape[-1].cut, "the tape was cut off at the whistle")
	check(replay.goals.size() == 1 and replay.goals[0].frames.size() > 20 and replay.top != null, "the goal is gone")
	for i: int in 2000:
		replay.record(sim, nothing)
	check(replay.tape.size() == 60 * 30, "%d on the tape" % replay.tape.size())
	replay.record(sim, [_event(SimEvent.PERIOD_START, -1, -1)])
	check(replay.goals.is_empty() and replay.top != null, "the goals of the last period")
