class_name IdlePose
extends RefCounted
## A man with nothing to do: stands tall with his stick in one hand, breathes,
## shifts his weight, looks about, and now and then taps his stick, looks down and
## slides the blade over the ice, or rolls his shoulders. For the menus. Written for a right-handed shot.

enum Act { NONE, TAP, SLIDE, SHOULDERS }

const ACT_TIME: Array[float] = [0.0, 1.5, 3.4, 1.9]
const BREATH: float = 3.9
## How long he looks at one thing, at least and at most.
const LOOK := Vector2(1.8, 4.6)
const REST := Vector2(3.5, 7.5)

## Where he likes to look: turned left, and down, in radians.
var home := Vector2.ZERO
var gaze := Vector2.ZERO
var act: Act = Act.NONE
var _clock: float = 0.0
var _look_at := Vector2.ZERO
var _look_left: float = 1.0
var _act_time: float = 0.0
var _rest_left: float = 3.0
var _dice := RandomNumberGenerator.new()


func _init(number: int) -> void:
	_dice.seed = number * 7919 + 3
	_clock = _dice.randf() * 20.0
	_rest_left = _dice.randf_range(1.5, REST.y)


func start(what: Act) -> void:
	act = what
	_act_time = 0.0


func step(dt: float) -> void:
	_clock += dt
	_look_left -= dt
	if _look_left <= 0.0:
		_look_left = _dice.randf_range(LOOK.x, LOOK.y)
		# Mostly at you, sometimes at the stands or the ice.
		_look_at = Vector2.ZERO if _dice.randf() < 0.5 else Vector2(_dice.randf_range(-0.6, 0.6), _dice.randf_range(-0.12, 0.30))
	gaze = gaze.lerp(home + _look_at, 1.0 - exp(-4.5 * dt))
	if act != Act.NONE:
		_act_time += dt
		if _act_time >= ACT_TIME[act]:
			act = Act.NONE
			_rest_left = _dice.randf_range(REST.x, REST.y)
	else:
		_rest_left -= dt
		if _rest_left <= 0.0:
			start(_dice.randi_range(Act.TAP, Act.SHOULDERS) as Act)


func write(pose: SkaterPose) -> void:
	var breath: float = sin(_clock * TAU / BREATH)
	# His weight wanders from one leg to the other, never in step with his breath.
	var lean: float = 0.65 * sin(_clock * 0.47) + 0.35 * sin(_clock * 0.81 + 1.3)
	var drift: float = sin(_clock * 0.33 + 2.0)
	pose.hip = Vector3(0.034 * lean, 0.985 - 0.006 * absf(lean), 0.02 + 0.010 * drift)
	pose.pelvis = Vector3(0.02, 0.05 * drift, -0.045 * lean)
	pose.chest = Vector3(0.055 + 0.014 * breath, 0.03 + 0.05 * drift, 0.035 * lean)
	pose.head = Vector3(0.0, 0.0, 0.03 * lean)
	pose.foot_l = Vector3(-0.205, 0.0, -0.03)
	pose.foot_r = Vector3(0.205, 0.0, 0.05)
	pose.skate_l = Vector3(0.0, 0.20, 0.0)
	pose.skate_r = Vector3(0.0, -0.26, 0.0)
	pose.knee_l = Vector3(-0.35, 0.0, -1.0)
	pose.knee_r = Vector3(0.40, 0.0, -1.0)
	# Any closer in and his arm is at full stretch, and the hand slips along the stick.
	pose.tip = Vector3(-0.12, 0.0, -1.03)
	pose.grip = Vector3(-0.34, -0.335 + 0.007 * breath, -0.235)
	pose.hands_apart = 0.46
	pose.free = 1.0
	pose.palm = Vector3(0.405 + 0.006 * breath, -0.335 + 0.009 * breath, -0.045 - 0.02 * lean)
	var t: float = _act_time
	match act:
		Act.TAP:
			# Up and down twice.
			var lift: float = pow(maxf(sin(t * TAU / 0.75), 0.0), 1.3) * smoothstep(1.5, 1.35, t)
			pose.tip.y += 0.085 * lift
			pose.grip.y += 0.022 * lift
		Act.SLIDE:
			# The free hand stays at his side: he is too broad to reach across himself.
			var on: float = smoothstep(0.0, 0.6, t) * smoothstep(3.4, 2.7, t)
			var way: float = sin((t - 0.4) * TAU / 1.25) * on
			pose.tip.x += 0.09 * way
			pose.grip.x += 0.015 * way
			pose.chest.x += 0.05 * on
			pose.head.x += 0.16 * on
		Act.SHOULDERS:
			var roll: float = sin(clampf(t / 1.9, 0.0, 1.0) * PI)
			pose.chest += Vector3(-0.09 * roll, 0.16 * sin(t * TAU / 1.9), 0.05 * sin(t * TAU / 1.9))
			pose.palm += Vector3(0.03, 0.05, 0.06) * roll
			pose.head.z += 0.16 * sin(t * TAU / 1.9)
