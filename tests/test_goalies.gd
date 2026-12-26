extends TestCase
## Fires thousands of aimed shots at the Pro goalie.

const AIMS: Array[Vector2] = [
	Vector2(-0.72, 0.95), Vector2(0.72, 0.95), Vector2(-0.75, 0.05), Vector2(0.75, 0.05),
	Vector2(-0.72, 0.5), Vector2(0.72, 0.5), Vector2(0.0, 0.05), Vector2(0.0, 1.0)]


## Skater 0 waits with the puck until the goalie is set, then shoots.
func _set_shot(from: Vector2, aim: Vector2, kind: String, tries: int, first_seed: int) -> float:
	var goals: int = 0
	for i: int in tries:
		var sim: MatchSim = practice_sim(first_seed + i)
		_park(sim, from)
		var inputs: Array[SkaterInput] = _aimed(sim, aim)
		inputs[0].call_puck = true
		sim.tick(inputs)
		inputs[0].call_puck = false
		for k: int in 45:
			sim.tick(inputs)
		inputs[0].shoot = true
		for k: int in 45 if kind == "slap" else 4:
			sim.tick(inputs)
		inputs[0].shoot = false
		goals += _result(sim, inputs)
	return float(goals) / tries


func _park(sim: MatchSim, from: Vector2) -> void:
	sim.skaters[1].pos = Vector2(-9, 15)
	sim.skaters[2].pos = Vector2(9, 15)
	sim.skaters[0].pos = from
	sim.skaters[0].facing = (Vector2(0, -sim.rink.goal_line_z()) - from).angle()


func _aimed(sim: MatchSim, aim: Vector2) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = []
	for i: int in 3:
		inputs.append(SkaterInput.new())
		inputs[i].aim = Vector3(aim.x, aim.y, -sim.rink.goal_line_z())
	return inputs


func _result(sim: MatchSim, inputs: Array[SkaterInput]) -> int:
	for k: int in 75:
		sim.tick(inputs)
		if sim.score[0] > 0:
			return 1
	return 0


## Pass from the other side of the crease, hit first time.
func _one_timer(from: Vector2, aim: Vector2, tries: int) -> float:
	var goals: int = 0
	for i: int in tries:
		var sim: MatchSim = practice_sim(i)
		_park(sim, Vector2(-from.x, from.y))
		sim.skaters[1].pos = from
		sim.skaters[1].facing = (Vector2(0, -sim.rink.goal_line_z()) - from).angle()
		var inputs: Array[SkaterInput] = _aimed(sim, aim)
		inputs[0].call_puck = true
		inputs[0].aim = Vector3(from.x, 0, from.y)
		sim.tick(inputs)
		inputs[0].call_puck = false
		for k: int in 45:
			sim.tick(inputs)
		inputs[1].shoot = true
		inputs[0].pass_puck = true
		for k: int in 8:
			sim.tick(inputs)
		inputs[0].pass_puck = false
		goals += _result(sim, inputs)
	return float(goals) / tries


func _average(from: Vector2, kind: String, tries: int) -> float:
	var total: float = 0.0
	for aim: Vector2 in AIMS:
		total += _set_shot(from, aim, kind, tries, 0)
	return total / AIMS.size()


func _rates(kind: String) -> Dictionary[int, float]:
	var rates: Dictionary[int, float] = {}
	var row: String = ""
	for distance: int in [4, 7, 11, 16, 22]:
		rates[distance] = _average(Vector2(0, -rink().goal_line_z() + distance), kind, 12)
		row += "  %dm %.2f" % [distance, rates[distance]]
	print("      %s goals per shot:%s" % [kind, row])
	return rates


func test_wrist_shots_score_more_from_close() -> void:
	var rates: Dictionary[int, float] = _rates("wrist")
	check(rates[4] > rates[16], "close shots are not better than far ones")
	check(rates[22] < 0.1, "far wrist shots score %f" % rates[22])
	check(rates[4] < 0.6, "close shots score %f" % rates[4])


func test_far_slap_shots_rarely_score() -> void:
	var rates: Dictionary[int, float] = _rates("slap")
	check(rates[22] < 0.15, "far slap shots score %f" % rates[22])


func test_cross_crease_one_timer_beats_a_straight_shot() -> void:
	var line: float = -rink().goal_line_z()
	var spot := Vector2(4, line + 5)
	var one_timer: float = 0.0
	for aim: Vector2 in AIMS:
		one_timer += _one_timer(spot, aim, 12) / AIMS.size()
	var straight: float = _average(spot, "wrist", 12)
	print("      one-timer %.2f, straight shot %.2f from the same spot" % [one_timer, straight])
	check(one_timer > straight * 1.5 and one_timer > straight + 0.12, "one-timer %f vs %f" % [one_timer, straight])


## Best aim from a line of spots at one distance from the middle of the ice.
func _check_column(x: float) -> void:
	var line: float = -rink().goal_line_z()
	var row: String = ""
	for distance: float in [1.5, 2.5, 4.0, 6.0, 9.0, 13.0]:
		var top: float = 0.0
		for aim: Vector2 in AIMS:
			var from := Vector2(x, line + distance)
			var rate: float = _set_shot(from, aim, "wrist", 10, 0)
			if rate > 0.5:
				# Looks high: measure it properly before believing it.
				rate = _set_shot(from, aim, "wrist", 60, 100)
			top = maxf(top, rate)
			check(rate <= 0.6, "%.1f m out, aim %s scores %.2f" % [distance, aim, rate])
		row += "  %.2f" % top
	print("      best aim from x %.1f, 1.5 to 13 m out:%s" % [x, row])


func test_no_spot_scores_over_60_percent_centre() -> void:
	_check_column(0.0)


func test_no_spot_scores_over_60_percent_near_centre() -> void:
	_check_column(1.5)


func test_no_spot_scores_over_60_percent_slot() -> void:
	_check_column(3.0)


func test_no_spot_scores_over_60_percent_circles() -> void:
	_check_column(5.0)


func test_no_spot_scores_over_60_percent_wide() -> void:
	_check_column(8.0)
