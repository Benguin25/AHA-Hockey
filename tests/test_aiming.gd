extends TestCase
## Shots go on net wherever the cursor is, to the corner it is in on the screen.


func _camera() -> CameraTuning:
	return load("res://tuning/camera.tres") as CameraTuning


const SCREEN := Vector2(1920, 1080)


func test_the_screen_is_the_net() -> void:
	var r: RinkSpec = rink()
	for dir: float in [-1.0, 1.0]:
		for x: float in [0.0, 0.1, 0.5, 0.9, 1.0]:
			for y: float in [0.0, 0.5, 1.0]:
				var spot: Vector3 = Aiming.net_point(SCREEN * Vector2(x, y), SCREEN, dir, r, _camera())
				check(r.in_net_mouth(spot) and spot.y >= 0.0, "screen %.1f, %.1f aims at %s" % [x, y, spot])
				# Attacking the other way the camera looks the other way too.
				check(signf(spot.x * -dir) == signf(x - 0.5), "screen %.1f picked %.2f" % [x, spot.x])
		var top: Vector3 = Aiming.net_point(SCREEN * Vector2(0.95, 0.05), SCREEN, dir, r, _camera())
		check(top.y > r.net_height * 0.7 and absf(top.x) > r.net_width * 0.3, "the top corner is at %s" % top)
		check(Aiming.net_point(SCREEN * Vector2(0.5, 0.95), SCREEN, dir, r, _camera()).y < 0.05, "low is not low")


## Real shots, with their usual error, from all over the zone.
func test_shots_hit_the_net() -> void:
	var line: float = -rink().goal_line_z()
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var t: SimTuning = tuning()
	var skater := SkaterState.new()
	for kind: String in ["one_timer", "wrist"]:
		var on_net: int = 0
		for i: int in 600:
			skater.pos = Vector2(random.randf_range(-7.0, 7.0), line + random.randf_range(3.0, 13.0))
			skater.facing = (Vector2(0, line) - skater.pos).angle()
			skater.vel = Vector2.from_angle(random.randf() * TAU) * 5.0
			var from := Vector3(skater.pos.x, t.puck_half_height, skater.pos.y)
			var cursor: Vector2 = SCREEN * Vector2(0.02 if i % 2 == 0 else 0.98, 0.02 if i % 4 < 2 else 0.98)
			var aim: Vector3 = Aiming.net_point(cursor, SCREEN, -1.0, rink(), _camera())
			var vel: Vector3 = Shooting.release(skater, from, aim, kind, 0.0, t, random)
			on_net += int(rink().in_net_mouth(rink().crossing(from, vel, -1.0, t.gravity)))
		var share: float = on_net / 600.0
		print("      %s to a corner, on net: %.2f" % [kind, share])
		check(share > 0.85, "only %.2f of %s on net" % [share, kind])
