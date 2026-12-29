extends "res://tools/creator_look.gd"
## The three stars on the ice, the stick into the crowd and the cup, one picture every so often.
## Run: tools/draw.sh res://tools/stars_look.tscn, with "goalie" for a goalie as first star, or "cup".

const STEP: float = 1.0 / 30.0


func _play() -> void:
	RenderingServer.render_loop_enabled = false
	AudioServer.set_bus_mute(0, true)
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.light.set_quality(0)
	_main.hud.visible = false
	_main._show_rink_only(true)
	if "real" in OS.get_cmdline_user_args():
		await _real()
		return
	if "cup" in OS.get_cmdline_user_args():
		var cup := CupShow.new()
		_main.add_child(cup)
		cup.build(_main.sim.rink, _main._sim_tuning)
		cup.begin(0, 0, PackedStringArray(["Seaddle Krackers, champions 2027", "MVP: #62 Somebody, 41 points"]))
		cup._confetti.preprocess = 4.0
		if "late" in OS.get_cmdline_user_args():
			cup.push()
			await _film(cup, "cup_late", [0.1, 1.2])
			return
		await _film(cup, "cup", [1.0, 3.6, 7.5, 9.5, 13.6, 15.0, 19.0, 21.5])
		return
	var show := StarsShow.new()
	_main.add_child(show)
	show.build(_main.sim.rink, _main._sim_tuning)
	var first: int = MatchStats.GOALIE if "goalie" in OS.get_cmdline_user_args() else 0
	show.begin([Vector2i(0, first), Vector2i(1, MatchStats.GOALIE if first == 0 else 2), Vector2i(0, 4)] as Array[Vector2i])
	await _film(show, "stars", [2.8, 7.4, 12.0, 14.6, 15.45, 15.7, 16.1, 18.4])


func _film(show: IceShow, title: String, usual: Array[float]) -> void:
	show.eye.current = true
	var time: float = 0.0
	var times: Array[float] = []
	for word: String in OS.get_cmdline_user_args():
		if word.is_valid_float():
			times.append(word.to_float())
	if times.is_empty():
		times = usual
	_main.arena.roar(60.0)
	while not times.is_empty():
		show.advance(STEP)
		_main.arena.follow_play(_main.sim, STEP)
		time += STEP
		if time >= times[0]:
			times.pop_front()
			await _shoot("%s_%04.1f" % [title, time])
	get_tree().quit()


## The way the game does it, with the names, outdoors.
func _real() -> void:
	_main.settings.kind = GameSettings.Kind.POND
	_main.start(false)
	_main.light.set_quality(0)
	_main.sim.score = [5, 3]
	_main.stats.men[Vector2i(0, 1)] = {"goal": 3, "hit": 2}
	_main.stats.men[Vector2i(1, 0)] = {"goal": 2}
	_main.stats.men[Vector2i(0, 2)] = {"assist": 3}
	_main.sim.phase = MatchSim.Phase.OVER
	_main._end_game()
	_main._go_to_result()
	for shot: int in [1, 2, 3, 4]:
		for i: int in roundi(4.4 / STEP):
			_main._process(STEP)
		if shot > 2:
			await _shoot("stars_real_%d" % shot)
	get_tree().quit()
