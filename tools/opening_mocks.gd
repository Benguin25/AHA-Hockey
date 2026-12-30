class_name OpeningMock
extends Opening
## Three ideas for another opening, to choose from. Each is a list of beats: one hit, one camera.


class Beat:
	## Drawn seconds: when it begins and when they meet.
	var from: float = 0.0
	var hit_at: float = 1.0
	var spot := Vector2.ZERO
	var skates := Vector2.ZERO
	var comes := Vector2.ZERO
	var force: float = 14.0
	var victim: int = 3
	var hitter: int = 0
	## "ice", "bench", "glass" (through it) or "over" (clear over the top).
	var kind: String = "ice"
	## Drawn time, how fast the game runs from then on.
	var speeds: Array[Vector2] = []
	## Drawn time, the camera and what it looks at, both from the spot.
	var eyes: Array = []
	var lens: float = 42.0
	var hit: bool = false
	var thrown: bool = false


var main: Main
var which: int = 1
var beats: Array[Beat] = []
var now: Beat
var name_at: float = 2.9
var end_at: float = 5.0
var ended: bool = false


func _make(sim: MatchSim) -> void:
	var wide: float = sim.rink.half_width()
	match which:
		1:
			var b := _over(wide, 0.0, 1.15)
			b.eyes = [[0.0, Vector3(3.9, 1.6, -4.6), Vector3(0.6, 0.9, 1.5)], [1.15, Vector3(3.9, 1.5, -4.2), Vector3(0.0, 1.1, 0.0)],
				[1.6, Vector3(3.9, 1.45, -4.1), Vector3(0.3, 1.8, -0.3)], [2.2, Vector3(3.9, 1.4, -4.0), Vector3(1.8, 2.9, -1.4)], [2.8, Vector3(3.9, 1.35, -4.0), Vector3(3.0, 3.1, -2.2)], [5.0, Vector3(3.9, 1.35, -4.0), Vector3(3.1, 3.1, -2.3)]]
			b.lens = 66.0
			name_at = 2.8
			end_at = 4.8
			beats = [b]
		2:
			var b := Beat.new()
			b.kind = "bench"
			b.hit_at = 1.5
			b.spot = Vector2(-wide + 1.6, 1.5)
			b.skates = Vector2(0.0, -7.5)
			b.comes = Vector2(-8.0, -2.4)
			b.speeds = [Vector2(0.0, 0.9), Vector2(1.25, 0.9), Vector2(1.5, 0.13), Vector2(1.85, 0.20), Vector2(2.2, 0.42), Vector2(5.0, 0.42)]
			# In front of him all the way, looking back, until he leaves the ice.
			b.eyes = [[0.0, Vector3(1.9, 0.55, 6.0), Vector3(-0.1, 1.0, 9.4)], [1.25, Vector3(2.4, 0.6, -2.6), Vector3(-0.1, 1.0, 1.2)], [1.5, Vector3(2.6, 0.7, -3.4), Vector3(-0.3, 1.1, 0.0)],
				[2.2, Vector3(2.2, 1.3, -3.2), Vector3(-1.2, 1.3, -0.3)], [3.1, Vector3(1.2, 2.3, -2.4), Vector3(-2.4, 0.9, -0.6)], [5.0, Vector3(1.0, 2.5, -2.2), Vector3(-2.4, 0.8, -0.6)]]
			b.lens = 50.0
			name_at = 3.15
			end_at = 5.1
			beats = [b]
		3:
			var a := Beat.new()
			a.hit_at = 0.55
			a.spot = Vector2(0.0, 0.0)
			a.skates = Vector2(0.0, -7.0)
			a.comes = Vector2(2.4, 7.5)
			a.speeds = [Vector2(0.0, 0.85), Vector2(0.45, 0.85), Vector2(0.55, 0.2), Vector2(0.8, 0.5)]
			a.eyes = [[0.0, Vector3(3.6, 0.5, 2.6), Vector3(0.0, 1.0, 0.4)], [1.15, Vector3(3.0, 0.5, 2.2), Vector3(0.0, 1.0, 0.6)]]
			var g := Beat.new()
			g.kind = "glass"
			g.from = 1.15
			g.hit_at = 1.65
			g.victim = 4
			g.hitter = 1
			g.spot = Vector2(wide - 1.7, 9.0)
			g.skates = Vector2(0.0, 7.5)
			g.comes = Vector2(8.0, 2.4)
			g.speeds = [Vector2(1.15, 0.85), Vector2(1.55, 0.85), Vector2(1.65, 0.25), Vector2(1.9, 0.55)]
			g.eyes = [[1.15, Vector3(-3.4, 0.5, 4.6), Vector3(0.6, 1.1, 0.0)], [2.35, Vector3(-2.6, 0.7, 3.4), Vector3(0.9, 1.2, 0.0)]]
			var o := _over(wide, 2.35, 2.95)
			o.victim = 5
			o.hitter = 2
			o.eyes = [[2.35, Vector3(-2.6, 0.35, -3.6), Vector3(0.0, 1.0, 0.8)], [2.95, Vector3(-2.4, 0.35, -3.2), Vector3(0.2, 1.1, 0.0)],
				[3.6, Vector3(-2.2, 0.4, -2.8), Vector3(1.2, 2.2, 0.0)], [4.3, Vector3(-2.0, 0.5, -2.4), Vector3(3.2, 2.7, 0.0)], [6.0, Vector3(-1.9, 0.5, -2.2), Vector3(3.4, 2.5, 0.0)]]
			o.lens = 58.0
			beats = [a, g, o]
			name_at = 4.1
			end_at = 5.7


## Hit so hard that he clears the glass.
func _over(wide: float, from: float, at: float) -> Beat:
	var b := Beat.new()
	b.kind = "over"
	b.from = from
	b.hit_at = at
	b.spot = Vector2(wide - 3.0, -9.0)
	b.skates = Vector2(0.0, -7.5)
	b.comes = Vector2(8.0, -2.0)
	b.force = 16.0
	b.speeds = [Vector2(from, 0.85), Vector2(at - 0.25, 0.85), Vector2(at, 0.12), Vector2(at + 0.3, 0.2), Vector2(at + 0.55, 0.72), Vector2(at + 1.4, 0.6), Vector2(at + 4.0, 0.5)]
	return b


func _place(sim: MatchSim) -> void:
	_make(sim)
	var places := PackedVector2Array()
	for s: SkaterState in sim.skaters:
		places.append(Vector2(-9.0 + s.id * 2.2, 22.0))
	sim.arrange(places, PuckState.NOBODY)
	sim.tuning = sim.tuning.duplicate() as SimTuning
	sim.tuning.injury_chance = 0.0
	_start(sim, beats[0])
	_look()


func _start(sim: MatchSim, b: Beat) -> void:
	now = b
	var t: SimTuning = sim.tuning
	t.over_chance = 1.0 if b.kind == "bench" else 0.0
	t.over_glass_chance = 0.0
	t.glass_break_chance = 1.0 if b.kind == "glass" else 0.0
	_spot = b.spot
	_lead(sim, _until_hit())


func _lead(sim: MatchSim, before: float) -> void:
	var man: SkaterState = sim.skaters[now.victim]
	var other: SkaterState = sim.skaters[now.hitter]
	man.pos = now.spot - now.skates * before
	man.vel = now.skates
	man.facing = now.skates.angle()
	other.pos = now.spot - now.comes.normalized() * TOUCH - now.comes * before
	other.vel = now.comes
	other.facing = now.comes.angle()
	var ahead: Vector2 = man.pos + now.skates.normalized() * 1.3
	sim.puck.pos = Vector3(ahead.x - 0.4, sim.tuning.puck_half_height, ahead.y)
	sim.puck.vel = Vector3(now.skates.x, 0, now.skates.y)


func _speed_at(at: float) -> float:
	var list: Array[Vector2] = now.speeds
	for i: int in range(1, list.size()):
		if at < list[i].x:
			return lerpf(list[i - 1].y, list[i].y, inverse_lerp(list[i - 1].x, list[i].x, at))
	return list[-1].y


func ticks(delta: float) -> int:
	_clock += delta
	for b: Beat in beats:
		if b != now and not b.hit and _clock >= b.from and b.from > now.from:
			_start(main.sim, b)
			# A cut, so nobody slides there.
			main._remember()
			break
	speed = _speed_at(_clock)
	_owed += delta * speed * MatchSim.TICKS_PER_SECOND
	var whole: int = floori(_owed)
	_owed -= whole
	return whole


func _until_hit() -> float:
	var sum: float = 0.0
	var at: float = _clock
	while at < now.hit_at:
		sum += _speed_at(at) * 0.005
		at += 0.005
	return sum


func direct(sim: MatchSim) -> void:
	if now.hit:
		return
	if _clock < now.hit_at:
		_lead(sim, _until_hit())
		return
	now.hit = true
	_lead(sim, 0.0)
	var man: SkaterState = sim.skaters[now.victim]
	Contact._hit(sim, sim.skaters[now.hitter], man, now.force)
	_shakes = 1.0
	if now.kind == "over":
		sim.tuning.over_drag = 0.0
		sim.tuning.over_depth = 3.2
		sim.tuning.over_flight = 4.2
		Smash._send_over(sim, man, now.force)
		man.stun_left = 9.0


func _look() -> void:
	var list: Array = now.eyes
	var middle := Vector3(now.spot.x, 0.0, now.spot.y)
	var eye: Vector3 = list[-1][1]
	var at: Vector3 = list[-1][2]
	for i: int in range(1, list.size()):
		if _clock < float(list[i][0]):
			var share: float = clampf(inverse_lerp(float(list[i - 1][0]), float(list[i][0]), _clock), 0.0, 1.0)
			eye = (list[i - 1][1] as Vector3).lerp(list[i][1], share)
			at = (list[i - 1][2] as Vector3).lerp(list[i][2], share)
			break
	_eye.fov = now.lens
	_eye.look_at_from_position(middle + eye, middle + at)
	_eye.h_offset = sin(_clock * 71.0) * 0.05 * _shakes
	_eye.v_offset = sin(_clock * 93.0) * 0.05 * _shakes


func show_state(delta: float) -> bool:
	_throw()
	_shakes = maxf(_shakes - delta * 2.5, 0.0)
	var landed: bool = _clock >= name_at and not _name.visible
	if landed:
		_name.visible = true
		_shakes = 1.0
	_look()
	var since: float = _clock - name_at
	var struck: float = _clock - now.hit_at
	_flash.color.a = clampf(1.0 - since / 0.35, 0.0, 1.0) if since >= 0.0 else clampf(struck / 0.05, 0.0, 1.0) * clampf(1.0 - struck / 0.18, 0.0, 1.0) * 0.5
	if since >= 0.0:
		_name.pivot_offset = _name.size * 0.5
		_name.scale = Vector2.ONE * (1.0 + 1.6 * pow(1.0 - clampf(since / 0.16, 0.0, 1.0), 2.0) + since * 0.012)
		_name.position = Vector2(sin(_clock * 80.0), cos(_clock * 67.0)) * 9.0 * _shakes
	_black.color.a = maxf(1.0 - _clock / 0.3, clampf((_clock - end_at + LEAVE) / LEAVE, 0.0, 1.0))
	ended = _clock >= end_at
	return landed


## The rag doll only knows how to clear the boards. This one goes over the glass as well.
func _throw() -> void:
	if now.kind != "over" or not now.hit or now.thrown:
		return
	var view: SkaterView = main._skater_views[now.victim]
	if view._doll == null:
		return
	now.thrown = true
	view._over = true
	view._doll.throw_over(Vector3.RIGHT, 4.2, main.sim.rink.board_height + main.sim.rink.glass_height + 0.15, 5.0)
