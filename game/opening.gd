class_name Opening
extends CanvasLayer
## The few seconds before the menu: a hit in slow motion that sends a man through the glass,
## and the name of the game coming out of it. Played in the real rink by the real match,
## with only the two men told what to do.

signal finished

## Seconds from the start: when he is hit, when the name lands, when it all ends.
const HIT_AT: float = 1.25
const NAME_AT: float = 2.55
const END_AT: float = 4.7
const LEAVE: float = 0.35
## How fast the game runs before, at and after the hit.
const RUN: float = 0.85
const CRAWL: float = 0.13
const DRIFT: float = 0.30
const BRAKE: float = 0.30
## Where he is hit, from the boards and along them, and how fast both of them come.
const FROM_BOARDS: float = 1.7
const ALONG: float = -9.0
const SKATES := Vector2(0.0, -7.5)
const COMES := Vector2(8.0, -2.4)
const FORCE: float = 14.0
const TOUCH: float = 0.95
## The camera from the spot of the hit, at the start and at the end.
const EYE_FROM := Vector3(-3.3, 0.45, -5.0)
const EYE_TO := Vector3(-2.5, 0.75, -2.9)
const LENS: float = 42.0

var speed: float = RUN
var _clock: float = 0.0
var _owed: float = 0.0
var _hit: bool = false
var _eye: Camera3D
var _spot := Vector2.ZERO
var _black: ColorRect
var _flash: ColorRect
var _name: Control
var _shakes: float = 0.0


func build(sim: MatchSim) -> void:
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
	UiKit.fade(stage, Rect2(-400, 0, 2720, 1080), Vector2.DOWN, Vector2.ZERO, Color(UiKit.NIGHT, 0.35), Color(UiKit.NIGHT, 0.85))
	UiKit.picture(stage, load("res://assets/textures/league.png") as Texture2D, Rect2(510, 220, 900, 580))
	_name.visible = false
	_black = _sheet(Color.BLACK)
	_place(sim)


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
		places.append(Vector2(-9.0 + s.id * 2.2, 14.0))
	sim.arrange(places, PuckState.NOBODY)
	sim.tuning = sim.tuning.duplicate() as SimTuning
	sim.tuning.over_chance = 1.0
	sim.tuning.glass_break_chance = 1.0
	sim.tuning.injury_chance = 0.0
	_spot = Vector2(sim.rink.half_width() - FROM_BOARDS, ALONG)
	_lead(sim, HIT_AT)
	_look()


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
	sim.puck.pos = Vector3(man.pos.x - 0.5, sim.tuning.puck_half_height, man.pos.y - 1.2)
	sim.puck.vel = Vector3(SKATES.x, 0, SKATES.y)


## How many ticks of the game this drawn frame needs.
func ticks(delta: float) -> int:
	_clock += delta
	if _clock < HIT_AT:
		speed = lerpf(RUN, CRAWL, clampf((_clock - HIT_AT + BRAKE) / BRAKE, 0.0, 1.0))
	elif _clock < NAME_AT:
		speed = lerpf(CRAWL, DRIFT, (_clock - HIT_AT) / (NAME_AT - HIT_AT))
	_owed += delta * speed * MatchSim.TICKS_PER_SECOND
	var whole: int = floori(_owed)
	_owed -= whole
	return whole


## Between the last tick and the next, for drawing.
func blend() -> float:
	return _owed


## The game time left until the hit, with the braking in it.
func _until_hit() -> float:
	var left: float = HIT_AT - _clock
	var slow: float = minf(left, BRAKE)
	return (left - slow) * RUN + slow * lerpf(CRAWL, lerpf(CRAWL, RUN, slow / BRAKE), 0.5)


## Before every tick.
func direct(sim: MatchSim) -> void:
	if _hit:
		return
	if _clock < HIT_AT:
		_lead(sim, maxf(_until_hit(), 0.0))
	else:
		_hit = true
		_lead(sim, 0.0)
		Contact._hit(sim, sim.skaters[0], _victim(sim), FORCE)
		_shakes = 1.0


func _look() -> void:
	var way: float = smoothstep(0.0, NAME_AT + 0.6, _clock)
	var middle := Vector3(_spot.x, 0.0, _spot.y)
	_eye.look_at_from_position(middle + EYE_FROM.lerp(EYE_TO, way), middle + Vector3(0.75, 1.15, 0.0))
	_eye.h_offset = sin(_clock * 71.0) * 0.05 * _shakes
	_eye.v_offset = sin(_clock * 93.0) * 0.05 * _shakes


## The picture on top. Returns true once, when the name lands.
func show_state(delta: float) -> bool:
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
	_black.color.a = maxf(1.0 - _clock / 0.3, clampf((_clock - END_AT + LEAVE) / LEAVE, 0.0, 1.0))
	if _clock >= END_AT:
		finished.emit()
	return landed
