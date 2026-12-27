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


## The hard ones: skating across or away from the net, or with a man on him.
func test_help_keeps_hard_shots_on_net() -> void:
	var t: SimTuning = tuning()
	var line: float = -rink().goal_line_z()
	var random := RandomNumberGenerator.new()
	random.seed = 6
	var camera: CameraTuning = _camera()
	var net: RinkSpec = rink()
	var missed: int = 0
	for kind: String in ["wrist", "slap", "one_timer"]:
		for how: Array in [["a man on him", 0.0, 0.8], ["skating across", 110.0, 0.3], ["skating away", 150.0, 0.3]]:
			var on_net: Array[int] = [0, 0]
			for i: int in 1200:
				var skater := SkaterState.new()
				skater.pos = Vector2(random.randf_range(-7.0, 7.0), line + random.randf_range(4.0, 16.0))
				skater.facing = (Vector2(0, line) - skater.pos).angle() + deg_to_rad(how[1]) * (1.0 if i % 4 < 2 else -1.0)
				skater.vel = skater.facing_dir() * 9.0
				skater.windup = 0.6
				var from := Vector3(skater.pos.x, t.puck_half_height, skater.pos.y)
				var aim: Vector3 = Aiming.net_point(SCREEN * Vector2(0.05 if i % 8 < 4 else 0.95, 0.1 if i % 3 == 0 else 0.9), SCREEN, -1.0, net, camera)
				var vel: Vector3 = Shooting.release(skater, from, aim, kind, how[2], t, random, i % 2 == 1)
				on_net[i % 2] += int(net.in_net_mouth(net.crossing(from, vel, -1.0, t.gravity)))
			print("      %s, %s: on net %.2f, was %.2f without help" % [kind, how[0], on_net[1] / 600.0, on_net[0] / 600.0])
			check(on_net[1] > 600 * 0.85, "only %.2f of %s, %s" % [on_net[1] / 600.0, kind, how[0]])
			missed += 600 - on_net[1]
	check(missed > 0, "nobody ever misses")


## A friend on the other team sees the rink turned round and shoots at the other
## net. Right on his screen has to stay right on its way through the host.
func test_a_friends_right_is_his_right_at_the_other_net() -> void:
	var sizes: Array[int] = [3, 3]
	var side := Side.new(true, sizes)
	var t: SimTuning = tuning()
	var random := RandomNumberGenerator.new()
	random.seed = 4
	for across: float in [0.2, 0.8]:
		var input := SkaterInput.new()
		input.aim = Aiming.net_point(SCREEN * Vector2(across, 0.5), SCREEN, -1.0, rink(), _camera())
		input.assist = true
		var out := Packet.new()
		InputFrame.take(input, false, InputFrame.new()).write(out, side)
		var there: InputFrame = InputFrame.read(Packet.from(out.bytes), 1)
		check(there.assist, "the help got lost on the way")
		var skater := SkaterState.new()
		skater.pos = Vector2(2, 14)
		skater.facing = PI * 0.5
		var from := Vector3(2, t.puck_half_height, 14)
		var vel: Vector3 = Shooting.release(skater, from, there.aim, "wrist", 0.0, t, random, there.assist)
		var seen: Vector3 = side.place(rink().crossing(from, vel, 1.0, t.gravity))
		check(rink().in_net_mouth(seen) and signf(seen.x) == signf(across - 0.5), "aimed at %.1f of the screen, crossed at %s" % [across, seen])
