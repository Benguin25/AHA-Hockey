extends "res://tests/test_case.gd"
## The arena announcer has a recording for everything he may have to say.


var _seen: Dictionary[String, bool] = {}


func _has(parts: PackedStringArray, what: String) -> void:
	check(not parts.is_empty(), "nothing to say about " + what)
	for part: String in parts:
		if part not in _seen:
			_seen[part] = ResourceLoader.exists(Announcer.FOLDER + part + ".ogg")
		check(_seen[part], "no recording of %s for %s" % [part, what])


func test_there_is_a_recording_of_everything() -> void:
	var before: League.Matchup = League.now
	for club: int in League.size():
		League.now = League.Matchup.new(club, (club + 1) % League.size(), 0, Vector2i(League.Wear.AWAY, League.Wear.HOME))
		var helpers: Array[int] = [1, 2]
		for man: int in League.team(0).player_numbers.size():
			_has(Announcer.goal(0, man, helpers), "a goal")
		for kind: String in Penalty.KINDS:
			_has(Announcer.penalty(1, 0, kind, 60.0, false), kind)
			_has(Announcer.penalty(1, 0, kind, 60.0, true), kind)
	League.now = before
	_has(Announcer.penalty(0, 0, "hooking", 0.0, false), "a penalty shot")
	for n: int in range(1, 100):
		_has(["n_%d" % n], "a number")
	for act: String in [Goofy.AMBULANCE, Goofy.RUN_OVER, Goofy.FIRE_TRUCK, Goofy.HATS, Goofy.HOT_DOGS, Goofy.TRASH, Goofy.BEATING,
			Goofy.ZAMBONI, Goofy.FAN, Goofy.FAN_DOWN, Goofy.CANNON, Goofy.MASCOTS, Goofy.STANDS]:
		for way: int in range(1, Announcer.WAYS + 1):
			_has(["line_%s_%d" % [act, way]], act)
	for star: int in 3:
		_has(["line_star_%d" % star, "line_star_%d_goalie" % star], "a star")


func test_he_says_one_thing_after_the_other() -> void:
	var man := Announcer.new()
	man._ready()
	man.say(["line_goal", "line_scored_by", "n_9"], 1.0)
	man._process(0.5)
	check(man._waiting.size() == 1 and man._waiting[0].parts.size() == 3, "he did not wait")
	man._process(0.6)
	check(man._waiting[0].parts.size() == 2 and man._busy > 0.0, "he did not begin")
	for i: int in 300:
		man._process(0.05)
	check(man._waiting.is_empty(), "he never finished")
	man.outdoors = true
	man.say(["line_goal"])
	check(man._waiting.is_empty(), "he speaks on a pond")
	man.free()


func test_the_helpers_are_the_last_two_who_had_it() -> void:
	var sim: MatchSim = practice_sim(1)
	var stats := MatchStats.new()
	for man: int in [2, 1, 0]:
		stats._count_man(SimEvent.new(SimEvent.PICKUP, 1, Vector3.ZERO, man, 0.0, "", 0), sim)
	stats._count_man(SimEvent.new(SimEvent.GOAL, 2, Vector3.ZERO, 0, 0.0, "", 0), sim)
	check(stats.helpers == [1, 2], "helped by %s" % [stats.helpers])
