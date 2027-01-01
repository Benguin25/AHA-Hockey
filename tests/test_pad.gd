extends TestCase
## A controller: the skill stick, buttons, names on the screen, and switching between it and the keyboard.

const TICK: float = 1.0 / 60.0


func _stick() -> SkillStick:
	return SkillStick.new(load(LocalInput.PAD_FILE) as PadTuning)


## Plays a row of stick positions, a tick each, and writes down what came of it.
func _play(s: SkillStick, places: Array[Vector2], play: SkillStick.Play = SkillStick.Play.PUCK) -> String:
	var seen: String = ""
	for at: Vector2 in places:
		s.read(at, play, TICK)
		seen += "k" if s.keep else "S" if s.shoot else "l" if s.across < 0.0 else "r" if s.across > 0.0 else "."
	return seen


func _hold(at: Vector2, ticks: int) -> Array[Vector2]:
	var row: Array[Vector2] = []
	row.resize(ticks)
	row.fill(at)
	return row


func test_pull_back_and_push_forward_shoots() -> void:
	var s: SkillStick = _stick()
	check(_play(s, _hold(Vector2.DOWN, 20)) == "S".repeat(20), "pulling back should wind up")
	# On its way through the middle, or round the edge.
	check(_play(s, [Vector2(0, 0.4), Vector2.ZERO, Vector2(0, -0.2)]) == "SSS", "it let go too early")
	check(_play(s, [Vector2(0, -0.9), Vector2.UP, Vector2.ZERO, Vector2.ZERO]) == "....", "pushing forward should shoot, once")
	_play(s, _hold(Vector2.DOWN, 5))
	check(_play(s, [Vector2(0.9, 0.3), Vector2(0.95, -0.1), Vector2(0.7, -0.7)]) == "SSr", "round the edge should shoot too")


func test_letting_go_keeps_the_puck() -> void:
	var s: SkillStick = _stick()
	_play(s, _hold(Vector2.DOWN, 20))
	var seen: String = _play(s, _hold(Vector2.ZERO, 30))
	check(seen.count("k") == 1 and seen.ends_with("."), "he should think better of it: %s" % seen)


func test_flicks() -> void:
	var s: SkillStick = _stick()
	check(_play(s, _hold(Vector2.UP, 10)).begins_with("S.") , "straight up is a quick wrist shot")
	_play(s, [Vector2.ZERO])
	check(_play(s, _hold(Vector2.LEFT, 10))== "l".repeat(10), "left holds the puck on the left")
	check(_play(s, _hold(Vector2.RIGHT, 10))== "r".repeat(10), "right holds it on the right")
	s.read(Vector2(0.5, 0.0), SkillStick.Play.PUCK, TICK)
	check(s.across > 0.2 and s.across < 0.8 and not s.shoot, "half way is half way: %.2f" % s.across)
	_play(s, [Vector2.ZERO])
	check(_play(s, _hold(Vector2.UP, 60), SkillStick.Play.LOOSE) == "S".repeat(60), "without the puck up is a check, for as long as he holds it")
	check("." in _play(s, _hold(Vector2.UP, 6)), "got the puck while holding it: no shot")
	check(not "S" in _play(s, _hold(Vector2.UP, 6), SkillStick.Play.LOOSE), "lost it again without moving the stick: no hit")
	_play(s, [Vector2.ZERO], SkillStick.Play.LOOSE)
	check(not "S" in _play(s, _hold(Vector2.DOWN, 6), SkillStick.Play.LOOSE), "back alone is nothing without the puck")
	check(_play(s, _hold(Vector2.DOWN, 6), SkillStick.Play.PASS_COMING) == "SSSSSS", "with a pass on its way it is a one-timer")
	s.forget()
	check(_play(s, _hold(Vector2.DOWN, 6)) == "......", "held since the menu it should do nothing")


func _push(hands: LocalInput, axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	hands._input(e)
	hands._unhandled_input(e)


func _press(hands: LocalInput, button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	hands._input(e)
	hands._unhandled_input(e)


func test_sticks_and_buttons_become_the_same_input() -> void:
	Keys.reset()
	var hands := LocalInput.new()
	_push(hands, JOY_AXIS_LEFT_Y, -1.0)
	check(Pad.on, "touching it should be noticed")
	var i: SkaterInput = hands.read(Vector3.ZERO, -1.0)
	check(i.move.distance_to(Vector2.UP) < 0.01 and not i.sprint, "up the screen, not %s" % i.move)
	_press(hands, JOY_BUTTON_LEFT_STICK, true)
	check(hands.read(Vector3.ZERO, -1.0).sprint and hands.read(Vector3.ZERO, -1.0).sprint, "held in he should sprint")
	_press(hands, JOY_BUTTON_LEFT_STICK, false)
	i = hands.read(Vector3.ZERO, -1.0)
	check(not i.sprint and i.move != Vector2.ZERO, "and stop when he lets go, still skating")
	_push(hands, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_push(hands, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	check(hands.take_switch() and not hands.read(Vector3.ZERO, -1.0).sprint, "the next man does not sprint by himself")
	_push(hands, JOY_AXIS_LEFT_Y, 0.05)
	hands.read(Vector3.ZERO, -1.0)
	# A trigger tells about every bit it moves, but it is one press.
	for part: float in [0.2, 0.5, 0.8, 1.0, 0.9]:
		_push(hands, JOY_AXIS_TRIGGER_RIGHT, part)
	check(hands.take_switch() and hands.read(Vector3.ZERO, -1.0).pass_puck and hands.read(Vector3.ZERO, -1.0).pass_puck, "the trigger should pass")
	_push(hands, JOY_AXIS_TRIGGER_RIGHT, 0.7)
	check(not hands.take_switch(), "one pull is one switch")
	_push(hands, JOY_AXIS_TRIGGER_RIGHT, 0.1)
	check(not hands.read(Vector3.ZERO, -1.0).pass_puck, "and letting go ends it")
	_press(hands, JOY_BUTTON_RIGHT_SHOULDER, true)
	i = hands.read(Vector3.ZERO, -1.0)
	check(i.saucer and not i.deke, "with the puck it is a saucer pass")
	_press(hands, JOY_BUTTON_RIGHT_SHOULDER, false)
	hands.play = SkillStick.Play.LOOSE
	_press(hands, JOY_BUTTON_RIGHT_SHOULDER, true)
	check(hands.read(Vector3.ZERO, -1.0).deke, "without it a poke check")
	_press(hands, JOY_BUTTON_RIGHT_SHOULDER, false)
	_push(hands, JOY_AXIS_RIGHT_X, 1.0)
	hands.play = SkillStick.Play.PUCK
	hands.read(Vector3.ZERO, -1.0)
	_push(hands, JOY_AXIS_RIGHT_X, -1.0)
	i = hands.read(Vector3.ZERO, -1.0)
	check(not i.deke and i.hands == -1.0 and i.move == Vector2.ZERO, "to the left only carries the puck to the left: %.2f" % i.hands)
	_push(hands, JOY_AXIS_RIGHT_X, 0.0)
	# A tap on backwards is a spin, and a long hold is not.
	for held: int in [5, 40]:
		_push(hands, JOY_AXIS_TRIGGER_LEFT, 1.0)
		Input.action_press(&"backwards")
		for k: int in held:
			i = hands.read(Vector3.ZERO, -1.0)
			check(i.backward and not i.spin, "held it is backwards")
		_push(hands, JOY_AXIS_TRIGGER_LEFT, 0.0)
		Input.action_release(&"backwards")
		i = hands.read(Vector3.ZERO, -1.0)
		check(i.spin == (held == 5) and not i.backward, "after %d ticks: spin %s" % [held, i.spin])
		for k: int in 5:
			i = hands.read(Vector3.ZERO, -1.0)
		check(not i.spin, "it spins on and on")
	_press(hands, JOY_BUTTON_B, true)
	check(hands.read(Vector3.ZERO, -1.0).one_hand, "the reach is on Circle")
	_press(hands, JOY_BUTTON_B, false)
	_press(hands, JOY_BUTTON_DPAD_UP, true)
	check(hands.read(Vector3.ZERO, -1.0).celly == 2, "up on the arrows is the second celly")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	hands._input(key)
	check(not Pad.on, "a key should bring the keyboard back")
	hands.free()


func test_names_on_the_screen() -> void:
	Keys.reset()
	check(Keys.fill("{shoot} or {pass_puck}, {skip}") == "Left click or right click, Click", "the keyboard: %s" % Keys.fill("{shoot} or {pass_puck}, {skip}"))
	Pad.on = true
	for make: Pad.Make in [Pad.Make.XBOX, Pad.Make.PLAYSTATION]:
		Pad.make = make
		var words: String = Pad.in_words(Keys.fill("Hold {pass_puck}, {stick_lift}, {shoot}"))
		check(words == ("Hold RT, A, right stick" if make == Pad.Make.XBOX else "Hold R2, X, right stick"), words)
		for action: StringName in Keys.USUAL:
			check(Pad.named(action) != "", "%s has no button" % action)
		for l: Lesson in (load("res://data/tutorial.tres") as LessonPlan).lessons:
			check(l.pad_words.is_empty() or l.pad_words.size() == l.words.size(), l.title)
			for word: String in l.keys + l.words + l.pad_words:
				check(not "{" in Keys.fill(word), "%s: nobody knows %s" % [l.title, word])
		for code: int in Pad.NAMES:
			for face: String in [UiKit.BOLD, UiKit.HEAVY, UiKit.LIGHT, UiKit.NUMBERS]:
				var font := load(face) as Font
				check(Pad.is_picture(Pad.name_of(code)) and font.fallbacks.any(func(f: Font) -> bool: return f.has_char(Pad.name_of(code).unicode_at(0))), "no picture of %s in %s" % [Pad.NAMES[code][make], face])
	UiKit.panel(Color.WHITE)
	Pad.on = false
	Pad.make = Pad.Make.XBOX
	check(Pad.make_from("DualSense Wireless Controller", 0) == Pad.Make.PLAYSTATION and Pad.make_from("Whatever", 0x054c) == Pad.Make.PLAYSTATION, "that is a PlayStation one")
	check(Pad.make_from("Xbox Series Controller", 0x045e) == Pad.Make.XBOX, "that is an Xbox one")


## The whole way: a stick in the hand to a puck in the air.
func test_a_slap_shot_and_a_change_of_mind_in_a_game() -> void:
	for lets_go: bool in [false, true]:
		var sim: MatchSim = match_sim(3)
		sim.phase = MatchSim.Phase.PLAY
		sim.arrange(PackedVector2Array([Vector2(0, 0), Vector2(-9, 10), Vector2(9, 10), Vector2(-9, 20), Vector2(9, 20), Vector2(0, 20)]), 0)
		Pad.on = true
		var hands := LocalInput.new()
		var shot: SimEvent = null
		for i: int in 90:
			_push(hands, JOY_AXIS_RIGHT_Y, 1.0 if i < 50 else 0.0 if lets_go else -1.0)
			var inputs: Array[SkaterInput] = []
			for s: SkaterState in sim.skaters:
				inputs.append(SkaterInput.new())
			hands.play = SkillStick.Play.PUCK if sim.puck.carrier == 0 else SkillStick.Play.LOOSE
			inputs[0] = hands.read(Vector3(0, 0, MatchSim.attack_dir(0) * 25.0), MatchSim.attack_dir(0))
			sim.tick(inputs)
			for e: SimEvent in sim.events:
				if e.type == SimEvent.SHOT and e.skater == 0:
					shot = e
		if lets_go:
			check(shot == null and sim.puck.carrier == 0, "he should still have it")
		else:
			check(shot != null and shot.detail == "slap", "that should be a slap shot")
		hands.free()
	Pad.on = false


## The puck goes to that side of the screen and back, whichever way he skates, and nobody loses it.
func test_the_right_stick_carries_the_puck() -> void:
	for up: float in [-1.0, 1.0]:
		for down: bool in [false, true]:
			var sim: MatchSim = match_sim(3)
			sim.phase = MatchSim.Phase.PLAY
			sim.arrange(PackedVector2Array([Vector2(0, 0), Vector2(-9, 10), Vector2(9, 10), Vector2(-9, 20), Vector2(9, 20), Vector2(0, 20)]), 0)
			Pad.on = true
			var hands := LocalInput.new()
			var man := LocalPlayer.new(0, hands, null)
			man.seat = HumanSeat.new(0, 0)
			man.use(sim, null, null)
			var me: SkaterState = sim.skaters[0]
			me.facing = Vector2(0.0, -up if down else up).angle()
			# First nothing: he was turned round, and the puck has to get in front of him.
			for side: float in [0.0, 1.0, -1.0, 1.0]:
				_push(hands, JOY_AXIS_RIGHT_X, side)
				for i: int in 60 if side == 0.0 else 24:
					var inputs: Array[SkaterInput] = []
					for s: SkaterState in sim.skaters:
						inputs.append(SkaterInput.new())
					inputs[0] = man.read(up)
					sim.tick(inputs)
					for e: SimEvent in sim.events:
						check(e.type != SimEvent.DEKE and e.type != SimEvent.SHOT, "that is no %s" % e.type)
				# Right on the screen is +x when up is -z, and the other way round.
				var out: float = (sim.puck.pos.x - me.pos.x) * -up * side
				check((side == 0.0 or out > 0.5) and sim.puck.carrier == 0, "up %.0f, skating down %s, stick %.0f: the puck is %.2f m out" % [up, down, side, out])
			hands.free()
	Pad.on = false


func test_the_left_stick_points() -> void:
	var sim: MatchSim = match_sim(3)
	sim.arrange(PackedVector2Array([Vector2(0, 0), Vector2(-9, 8), Vector2(9, 8), Vector2(-9, 20), Vector2(9, 20), Vector2(0, 20)]), 0)
	var t := load(LocalInput.PAD_FILE) as PadTuning
	var at: Vector3 = Aiming.stick_point(sim, Vector2.ZERO, 0, 0, Vector2(-1, 0.2).normalized(), t, true)
	check(at.distance_to(Vector3(-9, 0, 8)) < 0.1, "roughly at him is at him, not %s" % at)
	at = Aiming.stick_point(sim, Vector2(10, 0), 0, 0, Vector2.RIGHT, t, false)
	check(sim.rink.boards_distance(Vector2(at.x, at.z)) < 0.0 and at.z == 0.0, "it should stay on the ice and keep its direction: %s" % at)
	var view := load("res://tuning/camera.tres") as CameraTuning
	var high: Vector3 = Aiming.net_spot(Vector2(1, -1), -1.0, sim.rink, view)
	var low: Vector3 = Aiming.net_spot(Vector2(-1, 1), -1.0, sim.rink, view)
	check(high.y > low.y + 0.5 and high.x > low.x + 0.8, "corners: %s and %s" % [high, low])
