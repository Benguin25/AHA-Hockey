class_name Aiming
extends RefCounted
## Turns the cursor into a point in the world: a spot on the ice, or a spot on
## the net when you are in the attacking zone.

## Closer to the net than this, the aim assist fades in for spots on the ice.
const ICE_BLEND: float = 6.0


static func world_point(camera: Camera3D, cursor: Vector2, from: Vector2, attack_dir: float,
		rink: RinkSpec, t: CameraTuning) -> Vector3:
	var origin: Vector3 = camera.project_ray_origin(cursor)
	var ray: Vector3 = camera.project_ray_normal(cursor)
	var line: float = rink.goal_line_z() * attack_dir
	var ice: Vector3 = _on_ice(origin, ray, rink)

	if not near_net(from, attack_dir, rink):
		return ice
	var short_of_line: float = (line - ice.z) * attack_dir
	if short_of_line > 0.0:
		# Cursor is on the ice in front of the goal line: a shot along the ice.
		var near: float = 1.0 - clampf(short_of_line / ICE_BLEND, 0.0, 1.0)
		ice.x = lerpf(ice.x, _assist(ice.x, rink.net_width * 0.5, t.net_aim_assist), near)
		return ice
	# Cursor is above the goal line: pick a spot on the net itself.
	var hit: Vector3 = _at_line(origin, ray, line)
	return Vector3(
		_assist(hit.x, rink.net_width * 0.5, t.net_aim_assist),
		_assist(maxf(hit.y, 0.0), rink.net_height, t.net_aim_assist),
		line)


## In the attacking zone and in front of the goal line.
static func near_net(from: Vector2, attack_dir: float, rink: RinkSpec) -> bool:
	var up_ice: float = from.y * attack_dir
	return up_ice >= rink.blue_line_z() and up_ice <= rink.goal_line_z() - 0.3


## Where a one-timer goes: always on net, on whichever side of it the cursor is
## on screen. Point above the net to go high.
static func one_timer_point(camera: Camera3D, cursor: Vector2, attack_dir: float,
		rink: RinkSpec, t: CameraTuning) -> Vector3:
	var line: float = rink.goal_line_z() * attack_dir
	return one_timer_spot(_at_line(camera.project_ray_origin(cursor), camera.project_ray_normal(cursor), line), rink, t)


## Brings a point level with the goal line inside the posts and under the bar.
static func one_timer_spot(hit: Vector3, rink: RinkSpec, t: CameraTuning) -> Vector3:
	var side: float = rink.net_width * 0.5 - t.one_timer_inset
	return Vector3(clampf(hit.x, -side, side),
		clampf(hit.y / t.net_aim_assist, 0.0, rink.net_height - t.one_timer_inset), hit.z)


static func _at_line(origin: Vector3, ray: Vector3, line: float) -> Vector3:
	return origin + ray * ((line - origin.z) / ray.z)


## Makes the net feel bigger than it is without a jump at its edge.
static func _assist(offset: float, edge: float, strength: float) -> float:
	var size: float = absf(offset)
	if size < edge * strength:
		return offset / strength
	return signf(offset) * (edge + size - edge * strength)


static func _on_ice(origin: Vector3, ray: Vector3, rink: RinkSpec) -> Vector3:
	var reach: float = rink.length * 2.0
	if ray.y < -0.001:
		reach = minf(reach, -origin.y / ray.y)
	var p: Vector3 = origin + ray * reach
	p.x = clampf(p.x, -rink.half_width(), rink.half_width())
	p.z = clampf(p.z, -rink.half_length(), rink.half_length())
	p.y = 0.0
	return p
