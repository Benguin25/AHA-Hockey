extends "res://tools/two_look.gd"
## The same for three and four people at one PC, with four made-up controllers: two against two,
## three against one, and four together. Plays each for a while and saves pictures.
## Run: godot --path . --windowed --resolution 1280x720 res://tools/four_look.tscn -- [2v2|1v3|coop|three]
## With a name it does only that one, so they can run next to each other.


func _wants(title: String) -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	return args.is_empty() or title in args


## The number of his controller, counted from our first.
func _pad(one: LocalPlayer) -> int:
	return one.keys.only - MADE_UP


## Everybody pushes to his side: -1 or 1 for each controller.
func _sit(sides: Array[int]) -> void:
	var teams: TeamSelect = _main.menu._teams
	_main.menu._open_teams()
	teams.hand = LocalInput.KEYS
	teams.gather()
	# Real ones stand in the order they are plugged in. These are put in front one by one.
	for i: int in 4:
		teams.picker.chip_of(MADE_UP + 3 - i)
	await _ticks(20)
	await _picture("4_middle")
	for i: int in sides.size():
		await _button(i, JOY_BUTTON_DPAD_LEFT if sides[i] < 0 else JOY_BUTTON_DPAD_RIGHT)


## From the match settings into the game, with the made-up controllers left in their hands.
func _begin() -> void:
	var s: GameSettings = _main.settings
	var holding: Array[int] = s.holding.duplicate()
	_main.start(false, false, s.sharing)
	var all: Array[LocalPlayer] = _main._everybody()
	for i: int in all.size():
		all[i].keys.only = holding[i]
		all[i].seat.gone = false
	_main._name_for_first()
	_main._tell_who = true
	await _ticks(20)


## Everybody skates around on his own for a while, like people do. Says how it went.
func _play_on(title: String, seconds: int) -> void:
	var sim: MatchSim = _main.sim
	var all: Array[LocalPlayer] = _main._everybody()
	var clash: int = 0
	var bad: int = 0
	var wrong_side: int = 0
	var out_of_view: int = 0
	var looks: int = 0
	var behind_net: int = 0
	var where: String = ""
	var shots: int = 0
	var furthest: float = 0.0
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i: int in seconds * 4:
		for p: int in all.size():
			var to_puck: Vector2 = sim.puck.flat_pos() - all[p].me().pos
			var stick: Vector2 = (to_puck.normalized() * -_main._attack_dir() + Vector2(dice.randf_range(-0.6, 0.6), dice.randf_range(-0.6, 0.6))).limit_length(1.0)
			_axis(_pad(all[p]), JOY_AXIS_LEFT_X, stick.x)
			_axis(_pad(all[p]), JOY_AXIS_LEFT_Y, stick.y)
			_axis(_pad(all[p]), JOY_AXIS_TRIGGER_RIGHT, float(dice.randf() < 0.3))
		for t: int in 15:
			await _ticks(1)
			var taken: Dictionary[int, bool] = {}
			for one: LocalPlayer in all:
				clash += int(taken.has(one.seat.skater))
				taken[one.seat.skater] = true
				bad += int(not one.me().pos.is_finite())
				wrong_side += int(one.me().team != one.seat.team)
			for e: SimEvent in sim.events:
				shots += int(e.type == SimEvent.SHOT)
		if sim.phase == MatchSim.Phase.PLAY and _main.shots.showing == CameraShots.Show.NONE:
			furthest = maxf(furthest, _main.camera._back)
			for one: LocalPlayer in all:
				looks += 1
				var at := Vector3(one.me().pos.x, 1.0, one.me().pos.y)
				if not _main.camera.is_position_in_frustum(at):
					out_of_view += 1
					behind_net += int(absf(at.z) > 25.0)
					var from: float = _main.camera._behind
					where += "%.0f/%.0f " % [at.z * from, sim.puck.pos.z * from]
		if _main.hud.asks_celly():
			await _button(_pad(all[_main.hud._celly_who]), JOY_BUTTON_DPAD_UP)
		if i % 24 == 20:
			await _picture("4_%s_%d" % [title, i / 24])
	print("      him/puck, bigger is nearer: ", where.left(700))
	_check(clash == 0, "%s: never two people on one man (%d)" % [title, clash])
	_check(bad == 0 and wrong_side == 0, "%s: everybody on his own team" % title)
	print("      %s: out of the picture %.1f%% of the time, (%.1f%% near the ends), furthest back %.2f, %d shots" % [title, 100.0 * out_of_view / maxi(looks, 1), 100.0 * behind_net / maxi(looks, 1), furthest, shots])
	for p: int in all.size():
		for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_TRIGGER_RIGHT]:
			_axis(_pad(all[p]), axis, 0.0)


## Each of them moves his own man, and nobody else's.
func _everybody_steers(title: String) -> void:
	var sim: MatchSim = _main.sim
	var all: Array[LocalPlayer] = _main._everybody()
	for p: int in all.size():
		sim._set_faceoff(Vector2.ZERO)
		await _ticks(2)
		sim.phase = MatchSim.Phase.PLAY
		var spots := PackedVector2Array()
		for s: int in sim.skaters.size():
			spots.append(Vector2(-10 + 2.2 * (s % 10), 6.0 if sim.skaters[s].team == 0 else -6.0))
		sim.arrange(spots, PuckState.NOBODY)
		sim.puck.pos = Vector3(0, 0.02, 20)
		_main._remember()
		var before: Array[Vector2] = []
		for one: LocalPlayer in all:
			before.append(one.me().pos)
		_axis(_pad(all[p]), JOY_AXIS_LEFT_X, 1.0)
		# A slow frame does the ticks before it hears the stick.
		Input.flush_buffered_events()
		await get_tree().process_frame
		var man: Array[int] = []
		for one: LocalPlayer in all:
			man.append(one.seat.skater)
		await _ticks(20)
		_axis(_pad(all[p]), JOY_AXIS_LEFT_X, 0.0)
		var moved: Array[bool] = []
		for i: int in all.size():
			moved.append((all[i].me().pos.x - before[i].x) * -_main._attack_dir() > 0.25)
		_check(moved.count(true) == 1 and moved[p], "%s: controller %d moves P%d alone %s" % [title, _pad(all[p]) + 1, p + 1, "" if moved[p] else "%s, men %s then %s, phase %d, stunned %.1f" % [moved, man, all.map(func(one: LocalPlayer) -> int: return one.seat.skater), sim.phase, all[p].me().stun_left]])


func _play() -> void:
	await _ticks(5)
	var s: GameSettings = _main.settings
	s.away = false
	s.team = 0
	s.foe = 1
	s.players = 0
	if _wants("2v2"):
		await _two_each()
	if _wants("1v3"):
		await _one_against_three()
	if _wants("coop"):
		await _all_together()
	if _wants("three"):
		await _three()
	print("%d wrong" % _failed)
	get_tree().quit()


func _two_each() -> void:
	var s: GameSettings = _main.settings
	var menu: Menu = _main.menu
	var teams: TeamSelect = menu._teams
	await _sit([-1, 1, -1, 1])
	_check(s.sharing == GameSettings.Sharing.VERSUS and s.holding == ([10, 12, 11, 13] as Array[int]) and s.sitting == ([0, 0, 1, 1] as Array[int]), "two against two: %s %s" % [s.holding, s.sitting])
	await _button(2, JOY_BUTTON_DPAD_DOWN)
	_check(s.team == League.next(0, 1) and s.foe == 1, "the second one on the left picks for his side")
	teams.hand = LocalInput.KEYS
	teams._push(-1)
	_check(teams.picker.chip_of(LocalInput.KEYS).place == 0, "a fifth one has no room")
	await _ticks(20)
	await _picture("4_teams")
	await _button(2, JOY_BUTTON_A)
	_check(teams._locked[0] and not teams._locked[1], "one of them locks it in for both")
	await _button(3, JOY_BUTTON_A)
	_check(menu._page == Menu.Page.MATCH and not s.is_crowded() and s.config_here().skaters_team_0 == 3, "on to the match settings, three a side")
	await _begin()
	_check(_main._others.size() == 3 and _main.camera.people == 4 and _main.camera.versus, "four of them play")
	await _everybody_steers("2v2")
	await _play_on("2v2", 40)
	_main.sim.period = 2
	_main._turn_view()
	await _everybody_steers("2v2 turned")
	# One controller goes: only his man is the computer's. Real ones would take its place.
	if Pad.plugged().is_empty():
		var held: Array[int] = _main._all_hold()
		_main._others[2].keys.only = LocalInput.NOTHING
		_main._others[2].seat.gone = true
		await _ticks(30)
		_check(_main._all_hold()[1] == held[1] and not _main._others[1].seat.gone, "the others keep theirs")


func _one_against_three() -> void:
	var s: GameSettings = _main.settings
	_main.menu.visible = true
	await _sit([-1, 1, 1, 1])
	_check(s.sitting == ([0, 1, 1, 1] as Array[int]), "one against three: %s" % [s.sitting])
	await _begin()
	await _everybody_steers("1v3")
	await _play_on("1v3", 20)


func _all_together() -> void:
	var s: GameSettings = _main.settings
	var menu: Menu = _main.menu
	menu.visible = true
	await _sit([1, 1, 1, 1])
	_check(s.sharing == GameSettings.Sharing.COOP and s.is_crowded() and s.config_here().skaters_team_0 == 5 and s.players == 0, "four together play five a side, and 3 on 3 is still picked")
	await _ticks(20)
	await _picture("4_together")
	await _button(1, JOY_BUTTON_A)
	await _button(1, JOY_BUTTON_A)
	await _ticks(20)
	await _picture("4_match")
	_check(menu._page == Menu.Page.MATCH and menu._match_list._sections[0].rows[1].value() == "5 on 5", "the match settings say 5 on 5")
	await _begin()
	await _everybody_steers("coop")
	await _play_on("coop", 30)


func _three() -> void:
	var s: GameSettings = _main.settings
	_main.menu.visible = true
	await _sit([-1, -1, 1])
	_check(s.sitting == ([0, 0, 1] as Array[int]), "three of them")
	await _begin()
	await _everybody_steers("three")
	await _play_on("three", 20)
	_main.start(false)
	_check(_main._others.is_empty() and _main.camera.people == 1 and _main.hud._plates.is_empty() and s.config().skaters_team_0 == 3, "a game alone is as before")
