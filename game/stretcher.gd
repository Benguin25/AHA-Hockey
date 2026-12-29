class_name Stretcher
extends Node3D
## Two men take somebody off the ice: on a stretcher, which they may drop, or on their
## shoulders. For show only: the sim just waits (Carry). Everything is worked out from how
## much of the time is gone, so it is the same on every screen.

## Metres: the poles, how far apart they are, and how far past them each man stands.
const LONG: float = 2.10
const WIDE: float = 0.54
const PAST: float = 0.22
## How high it is carried, and lying on the ice.
const CARRIED: float = 0.86
const LYING: float = 0.13
## Seconds: they bend down to it, lift, and go.
const LIFT_AT: float = 0.45
const LIFT_TIME: float = 0.60
const PACE: float = 1.75
const HOBBLE: float = 1.15
## The man on their shoulders: how long he takes to land on his face, when they have seen enough of
## it, how far they walk to get past his hands, how fast they drag him, how far that lifts his chest
## (radians), and how high his middle lies.
const FACE_DOWN: float = 0.42
const LOOKS: float = 1.05
const PAST_HANDS: float = 2.25
const DRAG: float = 1.5
const PULLED_UP: float = 0.30
const THICK: float = 0.27
const FEET_DRAG: float = 0.12
## The one behind loses his grip, the one in front takes this long to notice, and then
## they pick it up again.
const DROP_AT: float = 2.30
const FALLS: float = 0.24
const NOTICED: float = 0.95
const AGAIN_AT: float = 3.75
## He slides this far down when the back end hits the ice.
const SLID: float = 0.22
## The captured man lies this much above the middle of the bed.
const BED_UP: float = 0.0
## The crowd claps for him: from when, without and with a fall before it.
const CLAPS_AT: float = 2.4
const CLAPS_LATE: float = 4.5
## This much ice is needed ahead of them, and room to the boards.
const AHEAD: float = 8.0
const ROOM: float = 1.9
## Between the shoulders of the men who help him walk.
const BESIDE: float = 0.52
## Anybody nearer than this to their way is not drawn.
const CLEAR: float = 1.5

signal dropped
signal cheered

var busy: bool = false
var patient: int = -1
## Where they start and which way they go.
var from := Vector3.ZERO
var way := Vector3.FORWARD
var _lying: bool = true
var _drops: bool = false
var _men: Array[OfficialView] = []
var _hurt: OfficialView
var _bed: Node3D
var _holder: Node3D
var _rig: PlayerRig
var _clock: float = 0.0
## Metres gone by the man in front, and by the one behind.
var _gone: float = 0.0
var _behind: float = 0.0
## How far ahead of his feet the helpers are, and the middle of him.
var _lead: float = 0.0
var _middle: float = 0.0
## The way he stands is not quite straight.
var _lean: float = 0.0
var _warm: bool = true
var _told_drop: bool = false
var _told_claps: bool = false


func build() -> void:
	for i: int in 2:
		var man := OfficialView.new()
		add_child(man)
		man.build_medic(i)
		_men.append(man)
	_bed = Node3D.new()
	add_child(_bed)
	var pole: StandardMaterial3D = Materials.flat(Color(0.75, 0.77, 0.80), 0.35)
	for side: float in [-1.0, 1.0]:
		Materials.add(_bed, Materials.box(Vector3(0.035, 0.035, LONG + 0.30)), pole, Vector3(side * WIDE * 0.5, 0.0, 0.0))
	Materials.add(_bed, Materials.box(Vector3(WIDE, 0.02, LONG - 0.12)), Materials.flat(Color(0.93, 0.50, 0.10), 0.8), Vector3(0, -0.01, 0))
	for z: float in [-0.42, 0.42]:
		Materials.add(_bed, Materials.box(Vector3(WIDE - 0.04, 0.012, 0.06)), Materials.flat(Color(0.08, 0.08, 0.09), 0.7), Vector3(0, 0.004, z))
	visible = false


## at is where he lies, looks the face he has and how what the event said.
func start(e: SimEvent, at: Vector2, man: int, looks: int, bare: bool, rink: RinkSpec) -> void:
	_lying = e.detail == Carry.STRETCHER
	_drops = int(e.power) & Carry.DROPPED != 0
	patient = e.skater
	_find_way(at, rink)
	_forget()
	if _lying:
		_holder = Node3D.new()
		_bed.add_child(_holder)
		_rig = PlayerRig.new(_holder, "res://assets/models/skater.glb", League.team(e.team), man, looks)
		_rig.wear_helmet(not bare)
	else:
		_hurt = OfficialView.new()
		add_child(_hurt)
		_hurt.build_hurt(League.team(e.team), man, looks, bare)
	_bed.visible = _lying
	_clock = 0.0
	_gone = 0.0
	_behind = 0.0
	_lead = 0.0
	_middle = 0.0
	_warm = true
	_told_drop = false
	_told_claps = false
	busy = true
	visible = true


func stop() -> void:
	busy = false
	visible = false
	patient = -1
	_forget()


func _forget() -> void:
	if _holder != null:
		_holder.queue_free()
		_holder = null
	if _hurt != null:
		_hurt.queue_free()
		_hurt = null


## Open ice to walk on, towards the benches if there is some that way.
func _find_way(at: Vector2, rink: RinkSpec) -> void:
	var over: float = rink.boards_distance(at) + ROOM
	if over > 0.0:
		at -= rink.boards_normal(at) * over
	if _in_net(at, rink):
		at.y -= signf(at.y) * 3.5
	var home := Vector2(rink.bench_x(0.0), 0.0) - at
	var best: float = -INF
	var found := Vector2(0.0, 1.0 if at.y < 0.0 else -1.0)
	for i: int in 16:
		var dir := Vector2.from_angle(TAU * i / 16.0)
		var free: bool = true
		for step: int in 9:
			var p: Vector2 = at + dir * (AHEAD * step / 8.0)
			free = free and rink.boards_distance(p) < -ROOM + 0.05 and not _in_net(p, rink)
		if free and dir.dot(home.normalized()) > best:
			best = dir.dot(home.normalized())
			found = dir
	from = Vector3(at.x, 0.0, at.y)
	way = Vector3(found.x, 0.0, found.y)


static func _in_net(p: Vector2, rink: RinkSpec) -> bool:
	return absf(p.x) < rink.net_width * 0.5 + 1.4 and absf(absf(p.y) - rink.goal_line_z() - rink.net_depth * 0.5) < rink.net_depth * 0.5 + 1.4


## Will he fall off their shoulders on the way?
func falls_off() -> bool:
	return _drops and not _lying


## The middle of the three of them now.
func spot() -> Vector3:
	return from + way * (_gone + _middle)


## Is somebody in their way, or in front of the picture?
func blocks(at: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var to: Vector2 = a + Vector2(way.x, way.z) * AHEAD
	var p := Vector2(at.x, at.z)
	return Geometry2D.get_closest_point_to_segment(p, a - Vector2(way.x, way.z) * 1.6, to).distance_to(p) < CLEAR


## Now is how many seconds of it are gone.
func work(now: float, tuning: SimTuning, scene: SkaterView.Scene) -> void:
	var dt: float = clampf(now - _clock, 0.0, 0.1)
	_clock = now
	if _drops and not _told_drop and now >= DROP_AT + (FALLS if _lying else FACE_DOWN):
		_told_drop = true
		dropped.emit()
	if not _told_claps and now >= (CLAPS_LATE if _drops else CLAPS_AT):
		_told_claps = true
		cheered.emit()
	if _lying:
		_carry(now, dt, tuning, scene)
	else:
		_help(now, dt, tuning, scene)
	_warm = false


func _carry(now: float, dt: float, tuning: SimTuning, scene: SkaterView.Scene) -> void:
	var up: float = smoothstep(LIFT_AT, LIFT_AT + LIFT_TIME, now)
	var pace: float = PACE * smoothstep(LIFT_AT + LIFT_TIME, LIFT_AT + LIFT_TIME + 0.7, now)
	var front: float = lerpf(LYING, CARRIED, up)
	var back: float = front
	var slip: float = 0.0
	var fallen: float = 0.0
	var chase: float = pace
	if _drops and now > DROP_AT:
		var fell: float = clampf((now - DROP_AT) / FALLS, 0.0, 1.0)
		var again: float = smoothstep(AGAIN_AT, AGAIN_AT + 0.45, now)
		var after: float = maxf(now - DROP_AT - FALLS, 0.0)
		var hop: float = absf(sin(after * 17.0)) * 0.09 * exp(-after * 6.0)
		fallen = fell * fell * (1.0 - again)
		back = lerpf(CARRIED, LYING, fallen) + hop
		slip = SLID * smoothstep(0.0, 0.25, after)
		# The one in front drags it on until he looks round.
		pace = lerpf(PACE, PACE * 0.75, fell) * (1.0 - smoothstep(DROP_AT + NOTICED, DROP_AT + NOTICED + 0.3, now)) if again < 1.0 else PACE * smoothstep(AGAIN_AT + 0.45, AGAIN_AT + 1.0, now)
		chase = 0.0 if now < DROP_AT + 0.55 else pace if again >= 1.0 else clampf((_gone - _behind) * 6.0, 0.0, 2.8)
	_gone += pace * dt
	_behind += chase * dt
	if not (_drops and now > DROP_AT and now < AGAIN_AT + 0.45):
		_behind = _gone
	var sway: float = sin(now * 7.5) * 0.012 * minf(pace, 1.0)
	var a: Vector3 = spot() + way * LONG * 0.5 + Vector3.UP * (front + sway)
	var b: Vector3 = spot() - way * LONG * 0.5 + Vector3.UP * (back - sway)
	_bed.global_transform = Transform3D(Basis.looking_at(a - b, Vector3.UP), (a + b) * 0.5)
	var right: Vector3 = way.cross(Vector3.UP)
	for i: int in 2:
		var lead: float = 1.0 if i == 0 else -1.0
		var gone: float = _gone if i == 0 else _behind
		var at: Vector3 = from + way * (gone + lead * (LONG * 0.5 + PAST))
		var lets_go: float = fallen if i == 1 else 0.0
		var grip_at: Vector3 = _bed.global_transform * Vector3(0.0, 0.0, -lead * (LONG * 0.5 + 0.08))
		for h: int in 2:
			var side: float = -1.0 if h == 0 else 1.0
			_men[i].hands[h] = grip_at + right * side * WIDE * 0.5
			_men[i].palms[h] = Vector3(-right * side + Vector3.UP * 0.6).normalized()
			if lets_go > 0.02:
				# Both hands to his head.
				_men[i].hands[h] = _men[i].hands[h].lerp(at + right * side * 0.20 + Vector3.UP * 1.72 + way * 0.10, smoothstep(0.0, 0.6, lets_go))
				_men[i].palms[h] = -right * side
			_men[i].held[h] = 1.0
		_men[i].crouch = (1.0 - up) if i == 0 or fallen == 0.0 else smoothstep(AGAIN_AT - 0.45, AGAIN_AT - 0.1, now) * fallen
		if i == 1 and _men[i].crouch > 0.0 and fallen > 0.0:
			for h: int in 2:
				_men[i].hands[h] = _men[i].hands[h].lerp(grip_at + right * (-1.0 if h == 0 else 1.0) * WIDE * 0.5, _men[i].crouch)
		_men[i].carries = 1.0 - _men[i].crouch
		_stand(_men[i], at, pace if i == 0 else chase, dt, tuning, scene)
	_lie(now, slip, fallen)


## Captured: he rolls about on it and holds what hurts.
func _suffer(now: float, slip: float, pain: Mocap) -> void:
	var jolt: float = exp(-(now - DROP_AT - FALLS) * 4.0) if _drops and now > DROP_AT + FALLS else 0.0
	var hop: float = 0.16 * absf(sin((now - DROP_AT - FALLS) * 14.0)) * jolt
	# Feet first: his head points at the man behind.
	_holder.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, BED_UP + hop, 0.10 + slip))
	_rig.play_clip(pain, fmod(now + 4.0 * jolt * 0.1, pain.length()), 1.0, 0.0, ClipPlayer.lies(pain, 0.0) - PI * 0.5)


## On his back, feet first, with an arm hanging over the side.
func _lie(now: float, slip: float, fallen: float) -> void:
	var pain: Mocap = Mocap.take("writhing_in_pain")
	if pain != null:
		_suffer(now, slip, pain)
		return
	_holder.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, 0.08 + slip))
	var jolt: float = 0.0
	if _drops and now > DROP_AT + FALLS:
		jolt = exp(-(now - DROP_AT - FALLS) * 4.0)
	var hop: float = -0.14 * absf(sin((now - DROP_AT - FALLS) * 14.0)) * jolt
	var hip := Vector3(0.0, 0.0, -0.15 + hop)
	var roll: float = 0.03 * sin(now * 3.7)
	var pelvis := Basis(Vector3.UP, roll)
	_rig.set_bone(&"hips", pelvis, hip)
	var at: Vector3 = hip + pelvis * _rig.offset(&"hips", &"spine")
	var ribs := Basis(Vector3.UP, roll * 1.5)
	_rig.set_bone(&"spine", ribs, at)
	at += ribs * _rig.offset(&"spine", &"chest")
	_rig.set_bone(&"chest", ribs, at)
	var chest := Transform3D(ribs, at)
	at += ribs * _rig.offset(&"chest", &"neck")
	# His head rolls from side to side.
	var look := Basis(Vector3.UP, 0.50 * sin(now * 1.9 + 0.6)) * Basis(Vector3.RIGHT, -0.5 * jolt)
	_rig.set_bone(&"neck", look, at)
	_rig.set_bone(&"head", look, at + look * _rig.offset(&"neck", &"head"))
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var word: String = "_L" if i == 0 else "_R"
		var top: Vector3 = hip + pelvis * _rig.offset(&"hips", StringName("thigh" + word))
		var ankle := Vector3(side * 0.17, -0.90, -0.12 + hop * 1.4 - 0.10 * jolt)
		_rig.pose_limb(StringName("thigh" + word), StringName("shin" + word), StringName("foot" + word), top, ankle, Vector3(side * 0.4, 0.0, -1.0), Vector3.FORWARD)
		_rig.set_bone(StringName("foot" + word), Basis(Vector3.UP, -side * 0.45), ankle)
	# The left arm hangs down and swings, the right one lies on his belly.
	var swing: float = sin(now * 4.6) * 0.07
	var hangs: Vector3 = chest.origin + Vector3(-0.44, -0.22 + swing, lerpf(0.30, 0.02, fallen))
	hangs = hangs.lerp(chest.origin + Vector3(-0.42, 0.30, -0.35), jolt)
	_rig.pose_arm(0, chest, Transform3D(Basis.IDENTITY, hangs), 1.0)
	var belly: Vector3 = chest.origin + Vector3(0.10, -0.32, -0.24)
	belly = belly.lerp(chest.origin + Vector3(0.40, 0.32, -0.38), jolt)
	_rig.pose_arm(1, chest, Transform3D(Basis.IDENTITY, belly), 1.0)


## An arm round each of them, on one leg.
func _help(now: float, dt: float, tuning: SimTuning, scene: SkaterView.Scene) -> void:
	# Off their shoulders and flat on his face. They look, go round to his hands and drag him off.
	var gone: float = now - DROP_AT if _drops else -1.0
	var falls: float = clampf(gone / FACE_DOWN, 0.0, 1.0)
	falls *= falls
	var after: float = maxf(gone - FACE_DOWN, 0.0)
	var walks_round: float = smoothstep(LOOKS, LOOKS + 1.0, gone)
	var grabs: float = smoothstep(LOOKS + 0.85, LOOKS + 1.25, gone)
	var drags: float = smoothstep(LOOKS + 1.35, LOOKS + 1.8, gone)
	var pace: float = HOBBLE * smoothstep(0.1, 0.8, now)
	if gone > 0.0:
		pace = HOBBLE * (1.0 - smoothstep(0.0, 0.25, gone)) + DRAG * drags
	_gone += pace * dt
	_lead = PAST_HANDS * walks_round
	_middle = 0.95 * smoothstep(0.0, 1.0, falls)
	var right: Vector3 = way.cross(Vector3.UP)
	# He hops, they walk.
	var hop: float = 0.0 if Mocap.take("injured_walk") != null else absf(sin(now * 5.2)) * 0.06 * minf(pace, 1.0)
	var feet: Vector3 = from + way * _gone
	# Flat first, and off the ice by the shoulders once they pull.
	var tilt: float = falls * (PI * 0.5 - _lean) - drags * PULLED_UP
	var lying := Transform3D(Basis(way.cross(Vector3.UP).normalized(), -tilt), Vector3.ZERO)
	var bump: float = 0.10 * absf(sin(after * 13.0)) * exp(-after * 7.0) if falls >= 1.0 else 0.0
	var lies: float = lerpf(THICK, FEET_DRAG, drags) * falls
	var tug: float = sin(now * 9.0) * 0.02 * drags
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var man: OfficialView = _men[i]
		var inner: int = 1 - i
		var wrist: Vector3 = feet + way * tug + lying * (right * side * 0.24 + Vector3.UP * 2.0 - way * 0.12) + Vector3.UP * lies
		man.crouch = grabs * (1.0 - drags) * 0.8
		man.carries = drags * 0.6
		# One hand on his back, the other holds his wrist. Then both let go, and the inner one takes a wrist.
		var lets_go: float = smoothstep(0.0, 0.2, gone)
		var at: Vector3 = feet + way * _lead + right * side * lerpf(BESIDE, 0.40, walks_round)
		man.hands[inner] = (feet + right * side * 0.10 - way * 0.20 + Vector3.UP * 1.12).lerp(wrist, grabs)
		man.palms[inner] = way.lerp(Vector3.UP, grabs).normalized()
		man.hands[i] = feet + right * side * (BESIDE + 0.14) + way * 0.24 + Vector3.UP * 1.28
		# Oh no.
		var oh: float = smoothstep(0.35, 0.6, gone) * (1.0 - smoothstep(LOOKS - 0.1, LOOKS + 0.2, gone))
		if gone > 0.0:
			man.hands[i] = at + right * side * 0.20 + Vector3.UP * 1.72 + way * 0.10
		man.palms[i] = Vector3(-right * side + Vector3.UP).normalized() if gone < 0.0 else -right * side
		man.held[inner] = maxf(1.0 - lets_go, grabs)
		man.held[i] = maxf(1.0 - lets_go, oh)
		_stand(man, at, pace + PAST_HANDS * smoothstep(0.0, 0.2, walks_round) * (1.0 - smoothstep(0.8, 1.0, walks_round)), dt, tuning, scene)
		var shoulder: Vector3 = feet + right * side * (BESIDE + 0.10) + way * 0.22 + Vector3.UP * (1.36 + hop)
		var over_head: Vector3 = feet + right * side * 0.24 + Vector3.UP * 2.0 - way * 0.12
		_hurt.hands[i] = shoulder.lerp(over_head, smoothstep(0.0, 0.35, gone))
		_hurt.palms[i] = Vector3.DOWN.lerp(way, smoothstep(0.0, 0.35, gone)).normalized()
		_hurt.held[i] = 1.0
	var captured: bool = Mocap.take("injured_walk") != null
	var limps: float = 1.0 - smoothstep(0.0, 0.3, gone)
	_hurt.limp = 0.0 if captured else limps
	_hurt.walks = limps if captured else 0.0
	_hurt.carries = 1.0 - limps
	# Upright again first: posing him only turns him about his own middle.
	_hurt.basis = Basis(Vector3.UP, atan2(-way.x, -way.z))
	_stand(_hurt, feet - way * 0.05 + Vector3.UP * hop, pace * limps, dt, tuning, scene)
	_lean = _hurt.lean()
	if gone > 0.0:
		var place: Transform3D = _hurt.transform
		var turned: Basis = lying.basis * place.basis
		_hurt.transform = Transform3D(turned, place.origin + Vector3.UP * (_hurt.lift_for(turned) * smoothstep(0.4, 1.0, falls) + bump) + way * tug)


## Puts one of them down, facing the way they go.
func _stand(man: OfficialView, at: Vector3, pace: float, dt: float, tuning: SimTuning, scene: SkaterView.Scene) -> void:
	man.pace = pace
	if man != _hurt:
		man.walks = 1.0 - man.crouch
	var s := SkaterState.new()
	s.id = -1
	s.pos = Vector2(at.x, at.z)
	s.vel = Vector2(way.x, way.z) * pace
	s.facing = Vector2(way.x, way.z).angle()
	if _warm:
		for k: int in 30:
			man.show_state(s, s, 1.0, tuning, 0.05, scene)
	man.show_state(s, s, 1.0, tuning, dt, scene)
	man.position.y += at.y
