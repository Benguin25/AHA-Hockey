extends TestCase
## A puck in the net is drawn inside the netting, also when a high one stops at the back.


func _hold(at: Vector3) -> Vector3:
	return NetView.hold(at, at, at, rink(), PuckView.size_of(tuning()))


func test_a_puck_in_the_net_is_drawn_inside_the_netting() -> void:
	var r: RinkSpec = rink()
	var wide: float = PuckView.size_of(tuning()).x
	for end: float in [-1.0, 1.0]:
		for i: int in 11:
			for j: int in 12:
				for k: int in 10:
					var deep: float = (j + 0.5) / 12.0 * r.net_depth
					var at := Vector3((i / 5.0 - 1.0) * r.net_width * 0.5, k / 10.0 * r.net_height, (r.goal_line_z() + deep) * end)
					var drawn: Vector3 = _hold(at)
					var back: float = r.net_depth * lerpf(1.0, NetView.SHELF, drawn.y / r.net_height)
					var in_deep: float = drawn.z * end - r.goal_line_z()
					check(in_deep >= 0.0 and in_deep + wide <= back, "%s is drawn at %s" % [at, drawn])
					check(absf(drawn.x) + wide <= r.net_width * 0.5 + r.post_radius, "%s sticks out of the side" % at)


func test_a_puck_anywhere_else_stays_where_it_is() -> void:
	var r: RinkSpec = rink()
	for at: Vector3 in [Vector3(0, 0.5, 20), Vector3(0, 0.5, r.goal_line_z() - 0.1), Vector3(1.3, 0.1, r.goal_line_z() + 0.4),
			Vector3(0.4, 0.1, -r.goal_line_z() - r.net_depth - 0.1), Vector3(0, r.net_height + 0.1, r.goal_line_z() + 0.3)]:
		check(_hold(at) == at, "%s was moved" % at)
