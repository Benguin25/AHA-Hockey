extends TestCase
## One-timers go on net wherever the cursor is, on the side the cursor is.


func _camera() -> CameraTuning:
	return load("res://tuning/camera.tres") as CameraTuning


func test_one_timer_spot_is_in_the_net_on_the_cursor_side() -> void:
	var line: float = -rink().goal_line_z()
	for x: float in [-12.0, -3.0, -0.7, 0.7, 3.0, 12.0]:
		for y: float in [-14.0, 0.0, 1.0, 9.0]:
			var spot: Vector3 = Aiming.one_timer_spot(Vector3(x, y, line), rink(), _camera())
			check(rink().in_net_mouth(spot) and spot.y >= 0.0, "cursor %.1f, %.1f aims at %s" % [x, y, spot])
			check(signf(spot.x) == signf(x) and absf(spot.x) > 0.5, "cursor %.1f picked %.2f" % [x, spot.x])


## Real shots, with their usual error, from all over the zone.
func test_one_timers_hit_the_net() -> void:
	var line: float = -rink().goal_line_z()
	var on_net: int = 0
	var total: int = 0
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var t: SimTuning = tuning()
	var skater := SkaterState.new()
	for i: int in 600:
		skater.pos = Vector2(random.randf_range(-7.0, 7.0), line + random.randf_range(3.0, 13.0))
		skater.facing = (Vector2(0, line) - skater.pos).angle()
		skater.vel = Vector2.from_angle(random.randf() * TAU) * 5.0
		var from := Vector3(skater.pos.x, t.puck_half_height, skater.pos.y)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var aim: Vector3 = Aiming.one_timer_spot(Vector3(side * 6.0, -5.0, line), rink(), _camera())
		var vel: Vector3 = Shooting.release(skater, from, aim, "one_timer", 0.0, t, random)
		total += 1
		on_net += int(rink().in_net_mouth(rink().crossing(from, vel, -1.0, t.gravity)))
	var share: float = float(on_net) / total
	print("      assisted one-timers on net: %.2f" % share)
	check(share > 0.85, "only %.2f on net" % share)
