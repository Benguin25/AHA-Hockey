extends TestCase
## Plays every lesson the way its card says, and some of them wrong.

var _sim: MatchSim
var _seat: HumanSeat
var _t: Tutorial
var _over: bool = false


func _start(goal: StringName, seed_value: int = 1) -> void:
	var levels: Array[AiLevel] = [load("res://tuning/ai_pro.tres") as AiLevel, load("res://tuning/ai_rookie.tres") as AiLevel]
	_sim = MatchSim.new(rink(), tuning(), load("res://tuning/tutorial.tres") as MatchConfig, seed_value, levels,
		load("res://tuning/ai.tres") as AiTuning)
	_seat = HumanSeat.new(0, 0)
	_t = Tutorial.new(load("res://data/tutorial.tres") as LessonPlan, _sim, _seat)
	_over = false
	_t.finished.connect(func() -> void: _over = true)
	_t.begin()
	while goal != &"" and _t.lesson().goal != goal:
		_t.skip()


func _tick(input: SkaterInput, switched: bool = false) -> void:
	if switched:
		_seat.switch_player(_sim)
	var inputs: Array[SkaterInput] = []
	inputs.resize(_sim.skaters.size())
	inputs[_seat.skater] = input
	_seat.assist(input, _sim)
	_t.fill(inputs)
	_sim.tick(inputs)
	_seat.follow_play(_sim)
	_t.watch()


## What a player who follows the card does at this moment.
func _good_input(goal: StringName, tick: int) -> SkaterInput:
	var input := SkaterInput.new()
	var me: SkaterState = _sim.skaters[_seat.skater]
	var foe: SkaterState = _sim.centre_of(1)
	var mine: bool = _sim.puck.carrier == me.id
	var mate: SkaterState = _sim.skaters[1 if me.id == 0 else 0]
	var to_foe: Vector2 = foe.pos - me.pos
	input.aim = Vector3(mate.pos.x, 0, mate.pos.y)
	var tap: bool = tick % 60 in [20, 21, 22]
	match goal:
		&"skate":
			input.move = Vector2(0, -1)
			input.sprint = true
		&"pass":
			input.pass_puck = tap
		&"shot", &"slap":
			input.aim = Vector3(0.6, 0.6, -_sim.rink.goal_line_z())
			input.shoot = tap if goal == &"shot" else tick % 120 > 20 and tick % 120 < 70
		&"one_timer":
			input.pass_puck = mine and tap
			input.shoot = not mine and _sim.pass_coming_to(me)
			if not mine:
				input.aim = Vector3(0.6, 0.6, -_sim.rink.goal_line_z())
		&"one_touch":
			input.pass_puck = tap if mine else _sim.pass_coming_to(me) and me.early_pass == 0.0 and not me.pass_was_down
		&"saucer":
			input.saucer = tap
		&"deke":
			input.move = Vector2(0, -1)
			input.deke = to_foe.length() < 4.0
		&"toe_drag", &"spin":
			input.move = Vector2(0, -1)
			input.toe_drag = goal == &"toe_drag" and to_foe.length() < 4.0
			input.spin = goal == &"spin" and to_foe.length() < 4.0
		&"backwards":
			input.move = Vector2(0, 1)
			input.backward = true
		&"protect":
			input.protect = true
		&"faceoff":
			input.shoot = _sim.faceoff_timer < -0.25
		&"check", &"poke", &"lift":
			input.move = to_foe.limit_length(1.0)
			input.aim = Vector3(foe.pos.x, 0, foe.pos.y)
			var near: bool = to_foe.length() < (2.2 if goal == &"check" else 1.6)
			input.shoot = goal == &"check" and near and tick % 4 == 0
			input.deke = goal == &"poke" and near and tick % 4 == 0
			input.saucer = goal == &"lift" and near and tick % 4 == 0
	return input


func test_every_lesson_can_be_done_as_its_card_says() -> void:
	_start(&"")
	for l: Lesson in _t.plan.lessons:
		check(l.keys.size() == l.words.size() and l.keys.size() > 0, "%s: keys and words do not match" % l.title)
		var slowest: int = 0
		for seed_value: int in range(1, 11):
			_start(l.goal, seed_value)
			var ticks: int = 0
			while not _t.praise and ticks < 1800:
				_tick(_good_input(l.goal, ticks), l.goal == &"switch" and ticks == 30)
				ticks += 1
			check(_t.praise, "%s, seed %d: never done" % [l.title, seed_value])
			slowest = maxi(slowest, ticks)
		print("      %s: slowest %.1f s" % [l.title, slowest / 60.0])


func test_standing_still_never_passes_a_lesson() -> void:
	_start(&"")
	for l: Lesson in _t.plan.lessons:
		_start(l.goal)
		for i: int in 900:
			_tick(SkaterInput.new())
			check(not _t.praise and _t.lesson() == l, "%s passed itself" % l.title)
			if _t.praise:
				break


func test_a_flat_pass_does_not_do_the_saucer_lesson() -> void:
	var stopped: Dictionary[int, bool] = {}
	for seed_value: int in range(1, 21):
		_start(&"saucer", seed_value)
		for i: int in 80:
			var input: SkaterInput = _good_input(&"pass", i)
			_tick(input)
			for e: SimEvent in _sim.events:
				if e.type in [SimEvent.PICKUP, SimEvent.TOUCH, SimEvent.BODY] and e.team == 1:
					stopped[seed_value] = true
		check(not _t.praise, "a flat pass counted")
	print("      flat passes he got in the way of: %d of 20" % stopped.size())
	check(stopped.size() >= 10, "the defender is not in the way: %d of 20" % stopped.size())


func test_the_wrong_shot_gets_a_tip_and_another_try() -> void:
	_start(&"slap")
	for i: int in 40:
		_tick(_good_input(&"shot", i))
	check(not _t.praise and _t.note != "", "no tip after a wrist shot")
	for i: int in 120:
		_tick(SkaterInput.new())
	check(_sim.puck.carrier == _seat.skater, "the puck did not come back")


func test_a_pass_to_nobody_gets_a_tip() -> void:
	_start(&"one_timer")
	for i: int in 30:
		var input: SkaterInput = _good_input(&"pass", i)
		input.aim = Vector3(-12, 0, -19)
		_tick(input)
	check(_t.note != "" and not _t.praise, "no tip after a pass to nobody")


func test_a_lost_puck_comes_back() -> void:
	_start(&"one_timer")
	_sim.lose_puck(_sim.skaters[0])
	_sim.puck.pos = Vector3(0, _sim.tuning.puck_half_height, 20)
	for i: int in 240:
		_tick(SkaterInput.new())
	check(_sim.puck.carrier == 0, "the puck did not come back")


func test_skipping_everything_ends_the_tutorial() -> void:
	_start(&"")
	for i: int in _t.plan.lessons.size():
		check(not _t.is_over(), "over too early")
		_tick(SkaterInput.new())
		_t.skip()
	check(_t.is_over() and not _over, "no goodbye card")
	for i: int in 300:
		if not _over:
			_tick(SkaterInput.new())
	check(_over, "never went back to the menu")


func test_a_done_lesson_moves_on_by_itself() -> void:
	_start(&"shot")
	var before: int = _t.at
	for i: int in 300:
		_tick(_good_input(&"shot", i) if _t.at == before else SkaterInput.new())
	check(_t.at == before + 1, "still on lesson %d" % _t.at)


## With a controller there is no deke to press: the puck goes across by hand, to both sides.
func test_the_deke_lesson_by_hand() -> void:
	Pad.on = true
	for both: bool in [false, true]:
		_start(&"deke")
		for i: int in 900:
			var input := SkaterInput.new()
			var me: SkaterState = _sim.skaters[_seat.skater]
			input.move = Vector2(0, -1)
			if _sim.centre_of(1).pos.distance_to(me.pos) < 5.0:
				input.hands = -1.0 if both and i % 40 < 20 else 1.0
			_tick(input)
			if _t.praise:
				break
		check(_t.praise == both, "to both sides %s, and the lesson is done: %s" % [both, _t.praise])
	Pad.on = false
