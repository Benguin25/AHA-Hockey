extends TestCase
## Two people at one PC: each hears only his own controller, and the picture is fair to both.


func _button(device: int, code: JoyButton, down: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = code
	e.pressed = down
	return e


func _axis(device: int, axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = axis
	e.axis_value = value
	return e


func _key(code: Key, down: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	return e


func _send(all: Array[LocalInput], e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	for one: LocalInput in all:
		one._input(e)
		one._unhandled_input(e)


func test_everybody_pushes_himself_to_a_side() -> void:
	var picker := SidePicker.new()
	picker.list_devices()
	check(picker.chip_of(LocalInput.KEYS) != null and picker.who_plays().is_empty(), "they start in the middle")
	picker.put(4, 1)
	check(picker.who_plays().size() == 1 and picker.number_of(4) == 0 and not picker.is_versus(), "one alone")
	picker.put(5, -1)
	check(picker.is_versus() and picker.number_of(5) == 0 and picker.number_of(4) == 1, "the left one is player 1")
	check(picker.put(6, 1) and picker.put(7, 1) and picker.is_versus() and picker.who_plays().size() == 4, "one against three")
	check(not picker.put(LocalInput.KEYS, 1) and picker.who_plays().size() == 4, "a fifth one has no room")
	check(picker.put(5, 0) and not picker.is_versus() and picker.who_plays().size() == 3, "three together")
	check(picker.put(5, -1) and picker.put(6, 0) and picker.put(7, 0) and picker.is_versus(), "two again")
	picker.put(5, 1)
	check(picker.who_plays().size() == 2 and not picker.is_versus(), "together on the right")
	check(not picker.put(5, 1), "no further than that")
	picker.put(4, 0)
	check(picker.who_plays().size() == 1 and picker.number_of(4) == -1, "one leaves again")
	picker.free()


## His colour is there before he picks a side, and stays his wherever he goes.
func test_everybody_has_his_colour_in_the_middle() -> void:
	var picker := SidePicker.new()
	for device: int in [4, 5, 6, LocalInput.KEYS]:
		picker.chips.append(SidePicker.Chip.new(device))
	picker._give_colours()
	var had: Array[int] = []
	for chip: SidePicker.Chip in picker.chips:
		had.append(chip.colour)
	check(had == ([0, 1, 2, 3] as Array[int]), "a colour each in the middle: %s" % [had])
	picker.put(6, -1)
	picker.put(4, 1)
	picker.put(6, 0)
	check(picker.chip_of(4).colour == 0 and picker.chip_of(6).colour == 2, "nobody's changes when they move")
	picker.chip_of(7)
	check(picker.chip_of(7).colour == 3 and picker.chip_of(LocalInput.KEYS).colour == -1, "a fourth controller goes before the keyboard")
	picker.put(LocalInput.KEYS, 1)
	picker.put(5, 1)
	picker.put(7, -1)
	var seen: Dictionary[int, bool] = {}
	for chip: SidePicker.Chip in picker.who_plays():
		seen[chip.colour] = true
	check(seen.size() == 4 and -1 not in seen, "four who play have four colours: %s" % [seen.keys()])
	picker.forget(5)
	check(picker.chips.all(func(chip: SidePicker.Chip) -> bool: return chip.colour >= 0), "one goes, and his colour is free")
	picker.free()


## However many there are, nobody is drawn over anybody else, or outside the space between the teams.
func test_everybody_has_a_row_of_his_own() -> void:
	for count: int in range(1, 10):
		var picker := SidePicker.new()
		for i: int in count:
			picker.chips.append(SidePicker.Chip.new(20 + i))
		picker.put(20, -1)
		picker.put(20 + count - 1, 1)
		for i: int in count:
			var at: Vector2 = picker.spot_of(picker.chips[i])
			check(absf(at.y - SidePicker.MIDDLE.y) <= SidePicker.ROOM * 0.5, "%d of %d is inside" % [i, count])
			if i > 0:
				var high: float = 28.0 * (picker.size_of(picker.chips[i]) + picker.size_of(picker.chips[i - 1]))
				check(at.y - picker.spot_of(picker.chips[i - 1]).y >= high, "%d of %d touches nobody" % [i, count])
		picker.free()


func test_the_teams_stay_where_they_are() -> void:
	var s := GameSettings.new()
	s.team = 3
	s.foe = 5
	s.wear = Vector2i(League.Wear.HOME, League.Wear.SPECIAL)
	s.take_side(false)
	check(s.team == 3 and not s.away, "already there")
	s.take_side(true)
	check(s.away and s.team == 5 and s.foe == 3 and s.wear == Vector2i(League.Wear.SPECIAL, League.Wear.HOME), "now he has the right one")


func test_a_random_team_is_another_one_in_the_same_jersey() -> void:
	var s := GameSettings.new()
	s.wear = Vector2i(League.Wear.SPECIAL, League.Wear.AWAY)
	var seen: Dictionary[int, bool] = {}
	for i: int in 400:
		var was := Vector2i(s.team, s.foe)
		var side: int = i % 2
		s.random_team(side)
		var now := Vector2i(s.team, s.foe)
		check(now[side] != was[side] and now[1 - side] == was[1 - side] and now.x != now.y, "a new one, and not the other side's")
		seen[now[side]] = true
	check(seen.size() == League.SIZES[League.Group.AHA], "all of the league turn up, and nobody else: %d" % seen.size())
	s.take(0, League.teams_of(League.Group.INTERNATIONAL)[2], League.Wear.SPECIAL)
	s.random_team(0)
	check(League.group_of(s.team) == League.Group.INTERNATIONAL, "a country turned into a club")
	check(s.wear == Vector2i(League.Wear.SPECIAL, League.Wear.AWAY), "the jerseys stay")


## Forward is where he attacks: down the screen it is up first, then down.
func test_a_shot_down_the_screen_is_up_then_down() -> void:
	for down_ice: bool in [false, true]:
		var stick := SkillStick.new(load(LocalInput.PAD_FILE) as PadTuning)
		var back: float = -1.0 if down_ice else 1.0
		stick.read(Vector2.ZERO, SkillStick.Play.PUCK, 1.0 / 60.0, down_ice)
		for i: int in 20:
			stick.read(Vector2(0, back), SkillStick.Play.PUCK, 1.0 / 60.0, down_ice)
		check(stick.shoot, "he winds up, down the screen: %s" % down_ice)
		stick.read(Vector2(0, -back), SkillStick.Play.PUCK, 1.0 / 60.0, down_ice)
		check(not stick.shoot and not stick.keep, "he lets it go, down the screen: %s" % down_ice)


## Hitting is up on the screen whichever way he attacks. Only shots turn round.
func test_a_hit_is_always_up() -> void:
	const DT: float = 1.0 / 60.0
	for down_ice: bool in [false, true]:
		var stick := SkillStick.new(load(LocalInput.PAD_FILE) as PadTuning)
		stick.read(Vector2.ZERO, SkillStick.Play.LOOSE, DT, down_ice)
		stick.read(Vector2.DOWN, SkillStick.Play.LOOSE, DT, down_ice)
		check(not stick.shoot, "down is no hit, down the screen: %s" % down_ice)
		stick.read(Vector2.ZERO, SkillStick.Play.LOOSE, DT, down_ice)
		stick.read(Vector2.UP, SkillStick.Play.LOOSE, DT, down_ice)
		check(stick.shoot, "up is a hit, down the screen: %s" % down_ice)
		# He wins the puck with the stick still up.
		for i: int in 20:
			stick.read(Vector2.UP, SkillStick.Play.PUCK, DT, down_ice)
		check(not stick.shoot and stick.across == 0.0, "the hit does not become a shot, down the screen: %s" % down_ice)
		var back: Vector2 = Vector2.UP if down_ice else Vector2.DOWN
		stick.read(Vector2.ZERO, SkillStick.Play.PUCK, DT, down_ice)
		stick.read(back, SkillStick.Play.PUCK, DT, down_ice)
		check(stick.shoot, "then he winds up, down the screen: %s" % down_ice)
		# He loses it with the stick still there.
		for i: int in 20:
			stick.read(back, SkillStick.Play.LOOSE, DT, down_ice)
		check(not stick.shoot, "losing it is no hit, down the screen: %s" % down_ice)


func test_nobody_hears_the_other() -> void:
	Keys.use()
	for first_only: int in [0, LocalInput.KEYS]:
		var a := LocalInput.new()
		var b := LocalInput.new()
		var both: Array[LocalInput] = [a, b]
		a.only = first_only
		b.only = 1
		for one: LocalInput in both:
			one.tells = false
			one.play = SkillStick.Play.LOOSE
		_send(both, _axis(1, JOY_AXIS_LEFT_X, 1.0))
		_send(both, _button(1, JOY_BUTTON_Y, true))
		_send(both, _button(1, JOY_BUTTON_LEFT_SHOULDER, true))
		_send(both, _axis(1, JOY_AXIS_TRIGGER_RIGHT, 1.0))
		var mine: SkaterInput = a.read(Vector3.ZERO, -1.0)
		var his: SkaterInput = b.read(Vector3.ZERO, -1.0)
		check(mine.move == Vector2.ZERO and not mine.protect and not mine.toe_drag and not mine.pass_puck and not a.take_switch(), "the first heard the second's")
		check(his.move.x > 0.9 and his.protect and his.toe_drag and his.pass_puck and b.take_switch(), "the second was not heard")
		_send(both, _axis(1, JOY_AXIS_LEFT_X, 0.0))
		_send(both, _button(1, JOY_BUTTON_Y, false))
		_send(both, _button(1, JOY_BUTTON_LEFT_SHOULDER, false))
		_send(both, _axis(1, JOY_AXIS_TRIGGER_RIGHT, 0.0))
		his = b.read(Vector3.ZERO, -1.0)
		check(his.move == Vector2.ZERO and not his.protect and not his.toe_drag and not his.pass_puck, "it did not let go")
		if first_only == LocalInput.KEYS:
			_send(both, _key(KEY_W, true))
			_send(both, _key(KEY_SPACE, true))
			mine = a.read(Vector3.ZERO, -1.0)
			his = b.read(Vector3.ZERO, -1.0)
			check(mine.move.y < -0.9 and mine.deke and his.move == Vector2.ZERO and not his.deke, "keys went to the wrong one")
			_send(both, _key(KEY_W, false))
			_send(both, _key(KEY_SPACE, false))
		else:
			_send(both, _key(KEY_W, true))
			check(a.read(Vector3.ZERO, -1.0).move == Vector2.ZERO, "the keyboard is nobody's")
			_send(both, _key(KEY_W, false))
		a.free()
		b.free()


## Pushed right is right on the screen for both, whichever net it is.
func test_both_aim_as_the_screen_shows_it() -> void:
	var view := load("res://tuning/camera.tres") as CameraTuning
	for up: float in [-1.0, 1.0]:
		for attack: float in [-1.0, 1.0]:
			var at: Vector3 = Aiming.net_spot(Vector2(1, -1), attack, rink(), view, up)
			check(signf(at.x) == -up and signf(at.z) == attack and at.y > 0.6, "up %d, attacks %d: %s" % [up, attack, at])


## Two seats against each other, and both get their own man to play.
func test_two_seats_play_a_game() -> void:
	for team: int in 2:
		var sim: MatchSim = match_sim(4)
		var seats: Array[HumanSeat] = [HumanSeat.new(0, sim.centre_of(0).id), HumanSeat.new(team, sim.centre_of(team).id)]
		HumanSeat.share(seats, sim)
		check(seats[0].skater != seats[1].skater, "both have the same man")
		for i: int in 1200:
			var inputs: Array[SkaterInput] = []
			inputs.resize(sim.skaters.size())
			for seat: HumanSeat in seats:
				inputs[seat.skater] = SkaterInput.new()
				seat.assist(inputs[seat.skater], sim)
			sim.tick(inputs)
			for seat: HumanSeat in seats:
				seat.follow_play(sim)
			if seats[0].skater == seats[1].skater or sim.skaters[seats[1].skater].team != team:
				check(false, "tick %d: %d and %d" % [i, seats[0].skater, seats[1].skater])
				break
		HumanSeat.part(seats)


## Four on one team need five a side. What was picked stays picked.
func test_four_together_play_five_a_side() -> void:
	var s := GameSettings.new()
	s.players = 0
	for sitting: Array in [[0, 0, 0, 0], [0, 0, 0], [0, 1, 1, 1], [0, 0, 1, 1], [0, 1]]:
		s.sitting.assign(sitting)
		s.sharing = GameSettings.Sharing.VERSUS if 1 in sitting else GameSettings.Sharing.COOP
		check(s.config_here().skaters_team_0 == (5 if sitting == [0, 0, 0, 0] else 3), "%s" % [sitting])
		check(s.players == 0, "changed what was picked")
	s.sharing = GameSettings.Sharing.OFF
	s.sitting.assign([0, 0, 0, 0])
	check(not s.is_crowded(), "somebody alone is not a crowd")


## However four sit down, each has a man of his own on his own team, all game long.
func test_four_seats_play_a_game() -> void:
	for teams: Array in [[0, 0, 1, 1], [0, 1, 1, 1], [0, 0, 0, 0]]:
		var config := load("res://tuning/match.tres" if 1 in teams else "res://tuning/match_5.tres") as MatchConfig
		var sim: MatchSim = match_sim(4, config, load(config.rink_file) as RinkSpec)
		var seats: Array[HumanSeat] = []
		for team: int in teams:
			seats.append(HumanSeat.new(team, sim.centre_of(team).id))
		HumanSeat.share(seats, sim)
		for i: int in 1200:
			var inputs: Array[SkaterInput] = []
			inputs.resize(sim.skaters.size())
			for seat: HumanSeat in seats:
				inputs[seat.skater] = SkaterInput.new()
				seat.assist(inputs[seat.skater], sim)
				if i % 97 == 40:
					seat.switch_player(sim)
			sim.tick(inputs)
			var men: Dictionary[int, bool] = {}
			for seat: HumanSeat in seats:
				seat.follow_play(sim)
			for seat: HumanSeat in seats:
				men[seat.skater] = sim.skaters[seat.skater].team == seat.team
			if men.size() < 4 or false in men.values():
				check(false, "%s, tick %d: %s" % [teams, i, men])
				break
		HumanSeat.part(seats)
