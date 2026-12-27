extends TestCase
## Snow only reaches the wall from near it, and lands where it was thrown.


func _snow(rink: RinkSpec) -> BoardSnow:
	var snow := BoardSnow.new()
	snow.build(rink, 24)
	return snow


func test_lands_ahead_of_him() -> void:
	var spec: RinkSpec = rink()
	var snow: BoardSnow = _snow(spec)
	var wall: float = -spec.half_length()
	for i: int in 30:
		snow.throw(Vector2(2.0, wall + 1.2), Vector2(0, -1), 1.0)
	var middle: float = snow.along(Vector2(2.0, wall))
	var sum: float = 0.0
	var widest: float = 0.0
	for s: Vector4 in snow._pen.specks:
		sum += s.x - middle
		widest = maxf(widest, absf(s.x - middle))
		check(s.y >= 0.0 and s.y <= BoardSnow.HEIGHT, "a speck %.2f up" % s.y)
	check(snow._pen.specks.size() > 100, "only %d specks" % snow._pen.specks.size())
	check(absf(sum / snow._pen.specks.size()) < 0.12, "they landed %.2f to one side" % (sum / snow._pen.specks.size()))
	check(widest > 0.4, "they all landed in one spot")
	snow.free()


func test_none_from_far_out_or_away_from_it() -> void:
	var spec: RinkSpec = rink()
	var snow: BoardSnow = _snow(spec)
	for i: int in 30:
		snow.throw(Vector2.ZERO, Vector2(0, -1), 1.0)
		snow.throw(Vector2(0.0, -spec.half_length() + 1.0), Vector2(0, 1), 1.0)
		snow.burst(Vector2(3, 3), 1.0)
	check(snow._pen.specks.is_empty(), "%d specks came from nowhere" % snow._pen.specks.size())
	snow.free()
