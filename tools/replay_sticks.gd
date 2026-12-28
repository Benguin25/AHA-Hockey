extends "res://tools/smash_look.gd"
## Has everybody got his stick in a replay, after a fight, a dance and a big hit?
## Run: godot --headless --path . res://tools/replay_sticks.tscn

var _wrong: int = 0


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	var sim: MatchSim = _main.sim
	_idle.clear()
	for s: SkaterState in sim.skaters:
		_idle.append(SkaterInput.new())
	sim.arrange(PackedVector2Array([Vector2(-6, 4), Vector2(-3, 6), Vector2(3, -9), Vector2(6, 0), Vector2(9, 8), Vector2(-9, -6)]), PuckState.NOBODY)
	_go(200)
	_say(_in_hand() == 6, "they all start with one: %d" % _in_hand())
	# One has lost his for a while already when the clip begins.
	var lost: SkaterState = sim.skaters[2]
	lost.stickless = true
	lost.stick_at = lost.pos + Vector2(5, 0)
	_go(240)
	Contact._hit(sim, sim.skaters[0], sim.skaters[3], sim.tuning.smash_force + 1.0)
	_main._tell_everyone(sim.events.duplicate())
	_go(130)
	# The end of a fight and a dance: sticks thrown aside.
	_main._skater_views[0]._bare_hands(true)
	_main._skater_views[1].perform(Celly.Kind.DANCE)
	_main._skater_views[4].perform(Celly.Kind.ROBOT)
	_go(6)
	_say(_in_hand() <= 2, "thrown aside before the replay: %d still have one" % _in_hand())
	_say(_main._replay.ready(), "there is a replay")
	_main._start_replay()
	_main._process(MatchSim.DT)
	_main._process(MatchSim.DT)
	_say(_in_hand() == 5, "in the replay everybody but the one who lost it: %d" % _in_hand())
	var there: Vector3 = _main._skater_views[2].global_transform * _main._skater_views[2]._shaft.position
	_say(Vector2(there.x, there.z).distance_to(lost.stick_at) < 1.6, "his lies where he lost it")
	while _main._replay.showing:
		_main._process(MatchSim.DT)
	_go(20)
	var have: int = 0
	for s: SkaterState in sim.active:
		have += int(not s.stickless and not s.down)
	_say(_in_hand() >= have, "after it as well: %d of %d" % [_in_hand(), have])
	print("%d wrong" % _wrong)
	get_tree().quit()


func _go(ticks: int) -> void:
	for i: int in ticks:
		_tick()
		_main._process(MatchSim.DT)


## How many have a glove on the shaft of their stick.
func _in_hand() -> int:
	var found: int = 0
	for view: SkaterView in _main._skater_views:
		if not view.visible:
			# On the bench until his goalie goes off.
			continue
		var near: float = INF
		var up: Vector3 = view._shaft.transform.basis.y.normalized()
		for bone: StringName in [&"hand_L", &"hand_R"]:
			var off: Vector3 = view._rig.place_of(bone) - view._shaft.position
			near = minf(near, (off - up * off.dot(up)).length() + maxf(off.length() - 1.8, 0.0))
		found += int(near < 0.2)
	return found


func _say(good: bool, what: String) -> void:
	_wrong += int(not good)
	print(("ok    " if good else "FAIL  ") + what)
