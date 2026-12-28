extends "res://tools/online_check.gd"
## Real copies of the game without a window: scores a goal at once and says when
## the replay came, when it ended and when play went on. Role "alone" needs no second copy.
## Args: role(alone|host|friend) mode ping skip(none|both|one) folder way people what(goal|hurt). tools/stops_check.sh runs it.

var _since: int = 0


func _shot(_title: String) -> void:
	await get_tree().process_frame


func _run() -> void:
	if _args[0] == "alone":
		_main.start(false)
		_since = Time.get_ticks_msec()
		await _watch()
	else:
		await super._run()


func _to_the_end(_hosting: bool) -> void:
	_since = Time.get_ticks_msec()
	await _watch()


func _say(words: String) -> void:
	print("%s: %5.2f s  %s" % [_args[0], (Time.get_ticks_msec() - _since) / 1000.0, words])


func _watch() -> void:
	var sim: MatchSim = _main.sim
	if _args[0] != "friend":
		await _until(func() -> bool: return sim.phase == MatchSim.Phase.PLAY)
		await get_tree().create_timer(1.5).timeout
		await _until(func() -> bool: return sim.phase == MatchSim.Phase.PLAY)
		if _args[7] == "hurt":
			await _carry_off(true)
			return
		if sim.puck.carrier >= 0:
			sim.release_puck(sim.skaters[sim.puck.carrier])
		sim.puck.pos = Vector3(0.7, 0.05, -sim.rink.goal_line_z() + 0.4)
		sim.puck.vel = Vector3(0, 0, -20)
	elif _args[7] == "hurt":
		await _carry_off(false)
		return
	await _until(func() -> bool: return sim.phase == MatchSim.Phase.DEAD)
	_say("goal, score %s" % [sim.score])
	await _until(func() -> bool: return _main._replay.showing)
	_say("replay starts (%s), tick %d" % [_main._replay.best.kind, sim.tick_count])
	await get_tree().create_timer(1.0).timeout
	if _args[3] == "both" or (_args[3] == "one" and _args[0] != "friend"):
		_main._skip_shot()
	await _until(func() -> bool: return not _main._replay.showing)
	_say("replay over, tick %d" % sim.tick_count)
	await _until(func() -> bool: return sim.phase == MatchSim.Phase.FACEOFF)
	_say("faceoff")
	await _until(func() -> bool: return sim.phase == MatchSim.Phase.PLAY)
	_say("play is on, waiting for: '%s'" % _main.hud.waiting_for)
	_leave()


## Somebody is hurt, and two men come for him.
func _carry_off(starts: bool) -> void:
	var sim: MatchSim = _main.sim
	if starts:
		sim.tuning.injury_stretcher = 1.0
		var man: SkaterState = sim.skaters[4]
		man.hurt = true
		man.down = true
		man.stun_left = 5.0
		sim.hurt_team = man.team
		sim.hurt_wait = 0.05
		sim._give_puck(sim.skaters[3])
	var men: Stretcher = _main._stretcher
	await _until(func() -> bool: return men.busy)
	_say("they come for %d at %s and go %s, drop him: %s, thumb: %s" % [men.patient, men.from.snappedf(0.1), men.way.snappedf(0.1), men._drops, men._thumbs])
	await get_tree().create_timer(1.0).timeout
	_say("camera on them: %s, officials there: %s" % [_main.shots.showing == CameraShots.Show.CARRY, _main.officials.visible])
	if _args[3] == "both" or (_args[3] == "one" and _args[0] != "friend"):
		_main._skip_shot()
	await _until(func() -> bool: return not men.busy)
	_say("he is off")
	await _until(func() -> bool: return sim.phase == MatchSim.Phase.PLAY)
	await get_tree().create_timer(0.5).timeout
	_say("play is on. officials there: %s, everybody drawn: %s, camera back: %s" % [_main.officials.visible,
		sim.active.all(func(s: SkaterState) -> bool: return _main._skater_views[s.id].visible), _main.shots.showing == CameraShots.Show.NONE])
	_leave()


func _leave() -> void:
	if _args[0] == "alone":
		get_tree().quit()
	else:
		get_tree().create_timer(2.0).timeout.connect(get_tree().quit)
