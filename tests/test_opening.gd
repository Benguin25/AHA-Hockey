extends TestCase
## The fans who come to life for the opening, and their seats afterwards.


func test_fans_get_their_seats_back() -> void:
	var rink := load("res://tuning/rink.tres") as RinkSpec
	var arena := ArenaView.new()
	arena.build(rink, League.team(0), League.team(1))
	var spot := Vector3(rink.half_width() + 1.0, 0.3, -12.0)
	var fans: Array[MovingFan] = arena.bring_to_life(spot, 3.0)
	check(fans.size() > 5, "only %d fans came to life" % fans.size())
	check(arena._moved.size() >= fans.size(), "some frozen fans are still in their seats")
	for fan: MovingFan in fans:
		check(fan.position.distance_to(spot) <= 3.0, "a fan far away came to life")
		fan.move(0.5, 0.1)
		check(fan._man.get_bone_pose_rotation(fan._bones["head"]).is_finite(), "his head is nowhere")
	# Where they sit is only kept by a real graphics card: tools/opening_film.tscn looks at that.
	arena.settle()
	check(arena._moved.is_empty() and arena._alive.is_empty(), "somebody is not back in his seat")
	arena.free()
