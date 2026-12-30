class_name Opening
extends CanvasLayer
## The few seconds before the menu, seen from the front row: a man is hit so hard that he clears
## the glass and flies over your head, the name of the game lands, and the fan beside you turns
## round with his hands on his head. Played in the real rink by the real match, with only the
## two men told what to do.

signal finished

## Seconds from the start: when he is hit, when the name lands, when the picture turns to the
## fan, when his hands go up, when he looks at you, when it all ends.
const HIT_AT: float = 1.15
const NAME_AT: float = 2.8
const FAN_AT: float = 3.45
const HANDS_AT: float = 3.7
const TURNS_AT: float = 4.05
const END_AT: float = 5.4
const LEAVE: float = 0.35
## How fast the game runs: from when, and how fast.
const SPEEDS: Array[Vector2] = [Vector2(0.0, 0.85), Vector2(0.9, 0.85), Vector2(1.15, 0.12), Vector2(1.45, 0.2), Vector2(1.7, 0.72), Vector2(2.55, 0.6), Vector2(5.15, 0.5)]
## Where he is hit, from the boards and along them, and how fast both of them come.
const FROM_BOARDS: float = 3.0
const ALONG: float = -9.0
const SKATES := Vector2(0.0, -7.5)
const COMES := Vector2(8.0, -2.0)
const FORCE: float = 16.0
const TOUCH: float = 0.95
## How he leaves: speed away from the ice, how far over the glass, and how fast he turns.
const FLIES: float = 4.2
const CLEARS: float = 0.15
const SPINS: float = 5.0
## The camera: from when, where it is and what it looks at, both from the spot of the hit.
const EYES: Array[Array] = [
	[0.0, Vector3(3.9, 1.6, -4.6), Vector3(0.6, 0.9, 1.5)],
	[1.15, Vector3(3.9, 1.5, -4.2), Vector3(0.0, 1.1, 0.0)],
	[1.6, Vector3(3.9, 1.45, -4.1), Vector3(0.3, 1.8, -0.3)],
	[2.2, Vector3(3.9, 1.4, -4.0), Vector3(1.8, 2.9, -1.4)],
	[2.8, Vector3(3.9, 1.35, -4.0), Vector3(3.0, 3.1, -2.2)],
	[5.0, Vector3(3.9, 1.35, -4.0), Vector3(3.1, 3.1, -2.3)]]
const LENS: float = 66.0
const FAN_LENS: float = 58.0
## Your seat from the spot of the hit, the one of the fan beside you, and how far round fans move.
const SEAT := Vector3(3.9, 0.0, -4.2)
const BESIDE := Vector3(0.7, 0.3, 1.15)
const AWAKE := Vector3(0.6, 0.3, 1.5)
const AWAKE_WITHIN: float = 4.2
## The name in the middle, and beside the fan.
const NAME_BOX := Rect2(510, 220, 900, 580)
const NAME_ASIDE := Vector2(960, 270)

var speed: float = SPEEDS[0].y
## The fans near the camera, and the one beside you. There are none on a pond.
var fans: Array[MovingFan] = []
var friend: MovingFan
var _main: Main
var _clock: float = 0.0
var _owed: float = 0.0
var _hit: bool = false
var _thrown: bool = false
var _eye: Camera3D
var _spot := Vector2.ZERO
var _black: ColorRect
var _flash: ColorRect
var _name: Control
var _night: Control
var _sign: Control
var _shakes: float = 0.0


func build(main: Main) -> void:
	_main = main
	layer = 20
	_eye = Camera3D.new()
	_eye.fov = LENS
	add_child(_eye)
	_eye.current = true
	_flash = _sheet(Color(1, 1, 1, 0))
	_name = Control.new()
	_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_name)
	var stage: Control = UiKit.stage(_name)
	_night = UiKit.fade(stage, Rect2(-400, 0, 2720, 1080), Vector2.DOWN, Vector2.ZERO, Color(UiKit.NIGHT, 0.35), Color(UiKit.NIGHT, 0.85))
	_sign = UiKit.picture(stage, load("res://assets/textures/league.png") as Texture2D, NAME_BOX)
	_name.visible = false
	_black = _sheet(Color.BLACK)
	_place(main.sim)
	_wake_fans()
	_look()
	if main.rink_view.outside != null:
		main.rink_view.outside.visible = true


## Leaves the rink as it was, for the game behind the menu.
func clear_up() -> void:
	_main.arena.settle()
	if _main.rink_view.outside != null:
		_main.rink_view.outside.visible = false


func _sheet(colour: Color) -> ColorRect:
	var made := ColorRect.new()
	made.color = colour
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(made)
	return made


func _victim(sim: MatchSim) -> SkaterState:
	return sim.skaters[sim.config.skaters_team_0]


## Everybody else waits far up the ice.
func _place(sim: MatchSim) -> void:
	var places := PackedVector2Array()
	for s: SkaterState in sim.skaters:
		places.append(Vector2(-9.0 + s.id * 2.2, 22.0))
	sim.arrange(places, PuckState.NOBODY)
	sim.tuning = sim.tuning.duplicate() as SimTuning
	sim.tuning.over_chance = 0.0
	sim.tuning.over_glass_chance = 0.0
	sim.tuning.glass_break_chance = 0.0
	sim.tuning.injury_chance = 0.0
	_spot = Vector2(sim.rink.half_width() - FROM_BOARDS, ALONG)
	_lead(sim, _until_hit())


## Where the two have to be this long before they meet.
func _lead(sim: MatchSim, before: float) -> void:
	var man: SkaterState = _victim(sim)
	var other: SkaterState = sim.skaters[0]
	man.pos = _spot - SKATES * before
	man.vel = SKATES
	man.facing = SKATES.angle()
	other.pos = _spot - COMES.normalized() * TOUCH - COMES * before
	other.vel = COMES
	other.facing = COMES.angle()
	sim.puck.pos = Vector3(man.pos.x - 0.4, sim.tuning.puck_half_height, man.pos.y - 1.3)
	sim.puck.vel = Vector3(SKATES.x, 0, SKATES.y)


func _speed_at(at: float) -> float:
	for i: int in range(1, SPEEDS.size()):
		if at < SPEEDS[i].x:
			return lerpf(SPEEDS[i - 1].y, SPEEDS[i].y, inverse_lerp(SPEEDS[i - 1].x, SPEEDS[i].x, at))
	return SPEEDS[-1].y


## How many ticks of the game this drawn frame needs.
func ticks(delta: float) -> int:
	_clock += delta
	speed = _speed_at(_clock)
	_owed += delta * speed * MatchSim.TICKS_PER_SECOND
	var whole: int = floori(_owed)
	_owed -= whole
	return whole


## Between the last tick and the next, for drawing.
func blend() -> float:
	return _owed


## The game time left until the hit, with the braking in it.
func _until_hit() -> float:
	const STEP: float = 0.005
	var sum: float = 0.0
	var at: float = _clock
	while at < HIT_AT:
		sum += _speed_at(at) * STEP
		at += STEP
	return sum


## Before every tick.
func direct(sim: MatchSim) -> void:
	if _hit:
		return
	if _clock < HIT_AT:
		_lead(sim, _until_hit())
		return
	_hit = true
	_lead(sim, 0.0)
	Contact._hit(sim, sim.skaters[0], _victim(sim), FORCE)
	_shakes = 1.0
	# Far enough for him to land up in the seats, and he stays down.
	sim.tuning.over_drag = 0.0
	sim.tuning.over_depth = 3.2
	sim.tuning.over_flight = FLIES
	Smash._send_over(sim, _victim(sim), FORCE)
	_victim(sim).stun_left = END_AT * 2.0


## The rag doll only knows how to clear the boards. This one goes over the glass as well.
func _throw() -> void:
	if not _hit or _thrown:
		return
	var view: SkaterView = _main._skater_views[_victim(_main.sim).id]
	if view._doll == null:
		return
	_thrown = true
	view._over = true
	var rink: RinkSpec = _main.sim.rink
	view._doll.throw_over(Vector3.RIGHT, FLIES, rink.board_height + rink.glass_height + CLEARS, SPINS)


func _wake_fans() -> void:
	var here: Vector3 = Vector3(_spot.x, 0.0, _spot.y) + SEAT
	fans = _main.arena.bring_to_life(here + AWAKE, AWAKE_WITHIN)
	for fan: MovingFan in fans:
		if friend == null or fan.global_position.distance_to(here + BESIDE) < friend.global_position.distance_to(here + BESIDE):
			friend = fan
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for fan: MovingFan in fans:
		var from: Vector3 = fan.global_position - here
		var late: float = rng.randf_range(0.0, 0.22)
		var first: MovingFan.Pose = MovingFan.Pose.CLAP if rng.randf() < 0.45 else MovingFan.Pose.LAP
		# They see it coming, and the ones he flies over get their heads down.
		var second: MovingFan.Pose = [MovingFan.Pose.GASP, MovingFan.Pose.CHEER, MovingFan.Pose.POINT, MovingFan.Pose.HEAD][rng.randi_range(0, 3)]
		if from.z < 2.6 and rng.randf() < 0.6:
			second = MovingFan.Pose.DUCK
		var third: MovingFan.Pose = MovingFan.Pose.HEAD if rng.randf() < 0.5 else MovingFan.Pose.CHEER
		fan.plan = [[0.0, first], [HIT_AT + 0.27 + late, second], [NAME_AT - 0.05 + late * 2.0, third]]
		# Nobody sits right in front of the camera, or between you and the fan beside you.
		var beside: Vector3 = fan.global_position - friend.global_position
		if absf(from.x) < 0.45 and from.z > -0.6 and from.z < 1.1 or absf(beside.x) < 0.4 and beside.z < -0.2 and beside.z > -1.2:
			fan.visible = false
	if friend != null:
		friend.plan = [[0.0, MovingFan.Pose.CLAP], [HIT_AT + 0.3, MovingFan.Pose.LAP], [HANDS_AT, MovingFan.Pose.HEAD]]


func _move_fans(delta: float) -> void:
	if fans.is_empty():
		return
	var view: SkaterView = _main._skater_views[_victim(_main.sim).id]
	var him: Vector3 = view.global_transform * view._rig.place_of(&"chest")
	for fan: MovingFan in fans:
		if not fan.visible:
			continue
		fan.watches = him
		if fan == friend and _clock > TURNS_AT:
			fan.watches = _eye.global_position
			fan.twists = move_toward(fan.twists, 0.7, delta)
		fan.move(_clock, delta)


func _look() -> void:
	var eye: Vector3 = EYES[-1][1]
	var at: Vector3 = EYES[-1][2]
	for i: int in range(1, EYES.size()):
		if _clock < float(EYES[i][0]):
			var share: float = clampf(inverse_lerp(float(EYES[i - 1][0]), float(EYES[i][0]), _clock), 0.0, 1.0)
			eye = (EYES[i - 1][1] as Vector3).lerp(EYES[i][1], share)
			at = (EYES[i - 1][2] as Vector3).lerp(EYES[i][2], share)
			break
	var middle := Vector3(_spot.x, 0.0, _spot.y)
	eye += middle
	at += middle
	if friend != null and _clock > FAN_AT:
		# He is on the left of the picture, with the name beside him.
		var share: float = smoothstep(0.0, 0.55, _clock - FAN_AT)
		var head: Vector3 = friend.head_spot() + Vector3(0.0, 0.07, 0.0)
		var side: Vector3 = (head - eye).cross(Vector3.UP).normalized()
		at = eye + (at - eye).normalized().slerp((head + side * 0.52 - eye).normalized(), share)
		_eye.fov = lerpf(LENS, FAN_LENS, share)
	_eye.look_at_from_position(eye, at)
	_eye.h_offset = sin(_clock * 71.0) * 0.05 * _shakes
	_eye.v_offset = sin(_clock * 93.0) * 0.05 * _shakes


## The picture on top. Returns true once, when the name lands.
func show_state(delta: float) -> bool:
	_throw()
	_move_fans(delta)
	_shakes = maxf(_shakes - delta * 2.5, 0.0)
	var landed: bool = _clock >= NAME_AT and not _name.visible
	if landed:
		_name.visible = true
		_shakes = 1.0
	_look()
	var since: float = _clock - NAME_AT
	_flash.color.a = clampf(1.0 - since / 0.35, 0.0, 1.0) if since >= 0.0 else clampf((_clock - HIT_AT) / 0.05, 0.0, 1.0) * clampf(1.0 - (_clock - HIT_AT) / 0.18, 0.0, 1.0) * 0.5
	if since >= 0.0:
		# It comes in too big and settles.
		_name.pivot_offset = _name.size * 0.5
		_name.scale = Vector2.ONE * (1.0 + 1.6 * pow(1.0 - clampf(since / 0.16, 0.0, 1.0), 2.0) + since * 0.012)
		_name.position = Vector2(sin(_clock * 80.0), cos(_clock * 67.0)) * 9.0 * _shakes
		if friend != null:
			var aside: float = smoothstep(0.0, 0.45, _clock - FAN_AT)
			_night.modulate.a = 1.0 - aside * 0.85
			_sign.position = NAME_BOX.position.lerp(NAME_ASIDE, aside)
			_sign.scale = Vector2.ONE * lerpf(1.0, 0.92, aside)
	_black.color.a = maxf(1.0 - _clock / 0.3, clampf((_clock - END_AT + LEAVE) / LEAVE, 0.0, 1.0))
	if _clock >= END_AT:
		finished.emit()
	return landed
