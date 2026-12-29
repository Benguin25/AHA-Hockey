class_name StarsShow
extends IceShow
## The three stars skate out one by one, third first. The first star ends up at the glass
## and throws his stick into the crowd.

## The next one comes out: 2 is the third star.
signal turn(which: int)
signal threw
signal caught

const EACH: float = 4.6
const SPEED: float = 5.4
## They go round a camera that turns with them, and it is this far ahead of them.
const ROUND: float = 7.0
const EYE_ROUND: float = 5.7
const EYE_AHEAD: float = 0.62
const EYE_HIGH: float = 1.25
## At the glass: how far up the ice, how near he gets, and when he lets go.
const THROW_Z: float = 13.0
const FROM: float = 5.0
const NEAR: float = 2.3
const GLIDE: float = 1.3
const LET_GO: float = 1.95
const FLIGHT: float = 1.35
const THROW_TIME: float = 6.0
## The stick lands this far behind the glass and this high.
const LANDS := Vector2(4.6, 2.7)
const APEX: float = 1.9
const SPINS: float = 2.5

var _which: int = 2
var _skating: Array[Man] = []
## The first star again, with nothing in his hands but a loose stick.
var _thrower: Man
var _stick: Node3D
var _at_glass: bool = false
var _gone: bool = false
var _landed: bool = false
var _from := Vector3.ZERO


## Best first, as MatchStats.stars gives them. There can be fewer than three.
func begin(stars: Array[Vector2i]) -> void:
	for star: Vector2i in stars:
		_skating.append(add_goalie(star.x) if star.y == MatchStats.GOALIE else add_player(League.team(star.x), star.y, true))
	for man: Man in _skating:
		man.node().visible = false
	var first: Vector2i = stars[0]
	_thrower = add_goalie(first.x) if first.y == MatchStats.GOALIE else add_player(League.team(first.x), first.y, false)
	if _thrower.skater != null:
		(_thrower.skater as OfficialView).wear_helmet(true)
	_thrower.node().visible = false
	_stick = loose_stick(self)
	_stick.visible = false
	_which = stars.size()
	_next()


func _next() -> void:
	_clock = 0.0
	if _which < _skating.size():
		_skating[_which].node().visible = false
	_which -= 1
	if _which < 0:
		_at_glass = true
		_thrower.node().visible = true
		_stick.visible = true
		if _thrower.goalie != null:
			_thrower.goalie.drop_stick()
		_thrower.holds = 1.0
		_clock = 0.0
		return
	var man: Man = _skating[_which]
	man.node().visible = true
	if man.skater != null:
		man.skater.celebrate(true, _which)
	else:
		man.goalie.feel(1.0)
	turn.emit(_which)


func advance(dt: float) -> bool:
	_clock += dt
	if not _at_glass and _clock >= EACH:
		_next()
	if _at_glass:
		_throw()
		draw_men(dt)
		return _clock < THROW_TIME
	# Every one of them comes from another side.
	var angle: float = PI * (0.25 + _which * 0.75) + _clock * SPEED / ROUND
	var man: Man = _skating[_which]
	man.pos = Vector2.from_angle(angle) * ROUND
	man.facing = angle + PI * 0.5
	draw_men(dt)
	var from: Vector2 = Vector2.from_angle(angle + EYE_AHEAD) * EYE_ROUND
	eye.fov = 38.0
	eye.look_at_from_position(Vector3(from.x, EYE_HIGH, from.y), Vector3(man.pos.x, 0.85, man.pos.y))
	return true


## Away from the benches, where there are people right behind the glass.
func _side() -> float:
	return -_rink.bench_side


func _throw() -> void:
	var side: float = _side()
	var glide: float = 1.0 - pow(1.0 - clampf(_clock / GLIDE, 0.0, 1.0), 2.0)
	var wall: float = _rink.half_width()
	_thrower.pos = Vector2(side * (wall - lerpf(FROM, NEAR, glide)), THROW_Z)
	_thrower.facing = 0.0 if side > 0.0 else PI
	# Back over his shoulder, then through and up.
	var back: float = smoothstep(GLIDE * 0.7, LET_GO - 0.22, _clock)
	var through: float = smoothstep(LET_GO - 0.22, LET_GO + 0.08, _clock)
	var up: float = smoothstep(LET_GO + 0.25, LET_GO + 0.8, _clock)
	var hand: Vector3 = Vector3(0.34, 1.25, -0.34).lerp(Vector3(0.44, 1.72, 0.30), back).lerp(Vector3(0.22, 1.95, -0.52), through)
	var pump: float = sin(_clock * 9.0) * 0.07 * up
	_thrower.hands[1] = hand.lerp(Vector3(0.40, 2.02 + pump, -0.10), up)
	_thrower.hands[0] = Vector3(-0.34, 1.10, -0.32).lerp(Vector3(-0.40, 2.02 - pump, -0.10), up)
	_thrower.palms = [Vector3(0.0, 0.2, -1.0), Vector3(0.0, 0.2, -1.0)]
	var at: Transform3D = _thrower.place()
	if _clock < LET_GO:
		if _thrower.goalie != null:
			_thrower.goalie.reach(back - through * 1.6)
		var held: Vector3 = _thrower.goalie.stick_hand() if _thrower.goalie != null else (_thrower.skater as OfficialView).hand_at(1) if _clock > 0.05 else at * hand
		var lean: float = lerpf(lerpf(-0.35, 0.95, back), -0.9, through)
		_stick.global_transform = Transform3D(at.basis * Basis(Vector3.RIGHT, lean), held)
		_from = held
	else:
		if not _gone:
			_gone = true
			if _thrower.goalie != null:
				_thrower.goalie.feel(1.0)
			threw.emit()
		var t: float = clampf((_clock - LET_GO) / FLIGHT, 0.0, 1.0)
		var to := Vector3(side * (wall + LANDS.x), LANDS.y, THROW_Z + 0.8)
		var spot: Vector3 = _from.lerp(to, t) + Vector3.UP * APEX * 4.0 * t * (1.0 - t)
		_stick.global_transform = Transform3D(at.basis * Basis(Vector3.RIGHT, -0.9 - t * SPINS * TAU), spot)
		if t >= 1.0 and not _landed:
			_landed = true
			_stick.visible = false
			caught.emit()
	# From the ice beside and behind him, and up after the stick.
	var follow: float = smoothstep(LET_GO, LET_GO + 0.7, _clock) * smoothstep(LET_GO + FLIGHT + 1.0, LET_GO + FLIGHT + 0.2, _clock)
	var look := Vector3(_thrower.pos.x + side * 0.6, lerpf(0.75, 1.9, follow), THROW_Z)
	var drift: float = _clock * 0.10
	eye.fov = 46.0
	eye.look_at_from_position(Vector3(side * (wall - 6.4), 1.15, THROW_Z - 3.2 + drift), look)
