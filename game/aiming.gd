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


## Where the net they attack is on the screen. When the camera leaves it at the very
## top or above it, it counts as a little lower, so there is room to point over it.
static func net_on_screen(camera: Camera3D, screen: Vector2, attack_dir: float, rink: RinkSpec, t: CameraTuning) -> Rect2:
	var line: float = rink.goal_line_z() * attack_dir
	var half: float = rink.net_width * 0.5
	var low: Vector2 = camera.unproject_position(Vector3(attack_dir * half, 0.0, line))
	var high: Vector2 = camera.unproject_position(Vector3(-attack_dir * half, rink.net_height, line))
	var frame := Rect2(Vector2(minf(low.x, high.x), high.y), Vector2(absf(high.x - low.x), absf(low.y - high.y)))
	frame.position.y = maxf(frame.position.y, screen.y * t.shot_headroom)
	return frame


## Where a shot goes: to the part of the net the cursor points at. Point at a corner,
## or anywhere past it, and the puck goes to that corner, always inside the posts and
## the bar. Net is where it is on the screen. Up is the attack direction that goes up the
## screen, if it is not this one.
static func net_point(cursor: Vector2, net: Rect2, attack_dir: float, rink: RinkSpec, t: CameraTuning, up: float = attack_dir) -> Vector3:
	# -1 to 1 from the middle of the net. Corners are what people aim for, so they take up most of it.
	return net_spot((cursor - net.get_center()) / (net.size * 0.5 * t.shot_reach).max(Vector2.ONE), attack_dir, rink, t, up)


## The same for a stick: off is how far it is pushed, 1 for the very corner, down is positive.
static func net_spot(off: Vector2, attack_dir: float, rink: RinkSpec, t: CameraTuning, up: float = attack_dir) -> Vector3:
	var across: float = signf(off.x) * pow(minf(absf(off.x), 1.0), t.shot_corners)
	var high: float = -signf(off.y) * pow(minf(absf(off.y), 1.0), t.shot_corners) * 0.5 + 0.5
	return Vector3(-up * across * (rink.net_width * 0.5 - t.shot_inset), high * (rink.net_height - t.shot_inset),
		rink.goal_line_z() * attack_dir)


## Where a stick points for a pass: the teammate nearest that way, or a spot on the ice.
static func stick_point(sim: MatchSim, from: Vector2, team: int, but: int, way: Vector2, t: PadTuning, to_men: bool) -> Vector3:
	var best: float = deg_to_rad(t.pass_angle)
	var at: Vector2 = from
	if to_men:
		for mate: SkaterState in sim.active:
			var off: float = absf(way.angle_to(mate.pos - from))
			if mate.team == team and mate.id != but and off < best:
				best = off
				at = mate.pos
	if at == from:
		# Shorter if the boards are in the way, so it still points the same way.
		var far: float = t.pass_reach
		while far > 1.0 and sim.rink.boards_distance(from + way * far) > -0.3:
			far -= 0.5
		at = from + way * far
	return Vector3(at.x, 0.0, at.y)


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
