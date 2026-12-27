extends TestCase
## Shots go on net wherever the cursor is, to the corner of the net it points at.


func _camera() -> CameraTuning:
	return load("res://tuning/camera.tres") as CameraTuning


const SCREEN := Vector2(1920, 1080)
## Where the net is on the screen: small, near the top and not in the middle.
const NET := Rect2(750, 160, 95, 58)


## A spot on the screen, seen from the middle of the net. 1 is a post, the bar or the ice.
func _by(x: float, y: float) -> Vector2:
	return NET.get_center() + NET.size * 0.5 * Vector2(x, y)


func test_a_shot_goes_where_the_net_is_pointed_at() -> void:
	var r: RinkSpec = rink()
	var t: CameraTuning = _camera()
	for dir: float in [-1.0, 1.0]:
		for x: float in [0.0, 0.1, 0.35, 0.41, 0.45, 0.9, 1.0]:
			for y: float in [0.0, 0.5, 1.0]:
				var cursor: Vector2 = SCREEN * Vector2(x, y)
				var spot: Vector3 = Aiming.net_point(cursor, NET, dir, r, t)
				check(r.in_net_mouth(spot) and spot.y >= 0.0, "screen %.1f, %.1f aims at %s" % [x, y, spot])
				# Attacking the other way the camera looks the other way too.
				check(signf(spot.x * -dir) == signf(cursor.x - NET.get_center().x), "screen %.2f picked %.2f" % [x, spot.x])
		var widest: float = r.net_width * 0.5 - t.shot_inset
		var top: Vector3 = Aiming.net_point(_by(t.shot_reach, -t.shot_reach), NET, dir, r, t)
		check(is_equal_approx(absf(top.x), widest) and top.y > r.net_height * 0.7, "the top corner is at %s" % top)
		check(top.is_equal_approx(Aiming.net_point(Vector2(1900, 5), NET, dir, r, t)), "further out is another corner")
		var post: Vector3 = Aiming.net_point(_by(1.0, -1.0), NET, dir, r, t)
		check(absf(post.x) > widest * 0.65 and post.y > r.net_height * 0.55, "the corner itself gives only %s" % post)
		check(absf(Aiming.net_point(_by(0.0, 0.0), NET, dir, r, t).x) < 0.01, "the middle is not the middle")
		check(Aiming.net_point(_by(0.0, 2.0), NET, dir, r, t).y < 0.05, "low is not low")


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
			var aim: Vector3 = Aiming.net_point(cursor, NET, -1.0, rink(), _camera())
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
				var aim: Vector3 = Aiming.net_point(SCREEN * Vector2(0.05 if i % 8 < 4 else 0.95, 0.1 if i % 3 == 0 else 0.9), NET, -1.0, net, camera)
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
		input.aim = Aiming.net_point(SCREEN * Vector2(across, 0.5), NET, -1.0, rink(), _camera())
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
		check(rink().in_net_mouth(seen) and signf(seen.x) == signf(SCREEN.x * across - NET.get_center().x), "aimed at %.1f of the screen, crossed at %s" % [across, seen])
