class_name Aiming
extends RefCounted
## Turns the cursor into a point in the world: the spot on the ice it is over, for
## passes, or a spot on the net, for shots.


## The ice under the cursor, or the nearest ice to it.
static func ice_point(camera: Camera3D, cursor: Vector2, rink: RinkSpec) -> Vector3:
	return _on_ice(camera.project_ray_origin(cursor), camera.project_ray_normal(cursor), rink)


## In the attacking zone and in front of the goal line.
static func near_net(from: Vector2, attack_dir: float, rink: RinkSpec) -> bool:
	var up_ice: float = from.y * attack_dir
	return up_ice >= rink.blue_line_z() and up_ice <= rink.goal_line_z() - 0.3


## Where a shot goes: the whole screen is the net. Cursor in the top right of the
## screen, puck to the top right corner, always inside the posts and the bar.
static func net_point(cursor: Vector2, screen: Vector2, attack_dir: float, rink: RinkSpec, t: CameraTuning) -> Vector3:
	# -1 to 1 across and 0 to 1 up, full a little before the edge of the screen.
	var across: float = clampf((cursor.x / screen.x * 2.0 - 1.0) / t.shot_screen, -1.0, 1.0)
	var up: float = clampf((1.0 - cursor.y / screen.y * 2.0) / t.shot_screen, -1.0, 1.0) * 0.5 + 0.5
	return Vector3(-attack_dir * across * (rink.net_width * 0.5 - t.shot_inset), up * (rink.net_height - t.shot_inset),
		rink.goal_line_z() * attack_dir)


static func _on_ice(origin: Vector3, ray: Vector3, rink: RinkSpec) -> Vector3:
	var reach: float = rink.length * 2.0
	if ray.y < -0.001:
		reach = minf(reach, -origin.y / ray.y)
	var p: Vector3 = origin + ray * reach
	p.x = clampf(p.x, -rink.half_width(), rink.half_width())
	p.z = clampf(p.z, -rink.half_length(), rink.half_length())
	p.y = 0.0
	var flat := Vector2(p.x, p.z)
	var past: float = rink.boards_distance(flat)
	if past > 0.0:
		flat -= rink.boards_normal(flat) * past
	return Vector3(flat.x, 0.0, flat.y)
