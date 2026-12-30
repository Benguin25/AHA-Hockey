class_name GoofyShow
extends Node3D
## Draws whatever the sim said is goofy in this stop (Goofy). Everything is worked out from how
## much of the time is gone, so it is the same on every screen. For show only.

## How far along the boards the seats are that the camera goes to: past the benches.
const SEATS_AT: float = 13.0
## Which row: high enough to look at it over the glass.
const SEATS_ROW: int = 4
## Seconds between two blows with the stick, and how many.
const BLOWS: float = 0.75
const BLOWS_FROM: float = 1.5
const MOST_BLOWS: int = 5
## Men are thrown in the back of the ambulance from this high.
const HELD: float = 0.80
## How near the ice machine gets to the referee.
const JUMPS_AT: float = 3.1
const SHOT_AT: float = 2.6
const SHIRT_FLIES: float = 0.75
const THROWS: int = 400
const HAT_COUNT: int = 330
const TRASH_COUNT: int = 220
const HOT_DOG_COLOURS: Array[Color] = [Color.WHITE, Color(0.93, 0.90, 0.88)]

## What to play, how loud, where (INF: everywhere), and how much the picture shakes.
signal sounded(sound: String, loudness: float, at: Vector3)
signal shook(amount: float)

var act: String = ""
var busy: bool = false
## Whether it has a picture of its own, and where from.
var has_picture: bool = false
var eye := Vector3(0, 6, 12)
var look := Vector3.ZERO
var lens: float = 45.0
## The real one of this skater is not drawn, and maybe not the referee.
var stands_in_for: int = -1
var hides_officials: bool = false
## Nobody is drawn who stands this near to the middle of it.
var clear_at := Vector2.INF
var clear_room: float = 0.0
var litter: Litter
var _arena: ArenaView
var _rink: RinkSpec
var _home: TeamData
var _away: TeamData
var _clock: float = 0.0
var _warm: bool = true
var _spot := Vector3.ZERO
## The way a car comes from, seen from the spot.
var _from := Vector3.BACK
var _side := Vector3.RIGHT
var _done: Dictionary[String, bool] = {}
var _cast: Array[Node3D] = []
var _truck: Truck
var _men: Array[OfficialView] = []
var _him: SkaterView
var _states: Dictionary[SkaterView, SkaterState] = {}
var _holder: Node3D
var _rig: PlayerRig
var _pain: Mocap
var _squash: float = 1.0
var _fans: Array[MovingFan] = []
var _seats: Array[Transform3D] = []
var _shirt: Node3D
var _fire: GPUParticles3D
var _water: GPUParticles3D
var _steam: GPUParticles3D
var _way: int = 0
var _down_at: float = -1.0
var _fell_to := Vector2.ZERO
## Drawn only from when on until when.
var _on_from: float = 0.0
var _on_until: float = INF
var _was_at: float = 0.0


func build(rink: RinkSpec, arena: ArenaView, home: TeamData, away: TeamData) -> void:
	_rink = rink
	_arena = arena
	_home = home
	_away = away
	litter = Litter.new()
	add_child(litter)


## at is where the man it is about stands, and the rest is what he looks like. referee is where
## the referee was.
func start(e: SimEvent, at: Vector2, man: int, looks: int, bare: bool, referee: Vector2) -> void:
	stop()
	act = e.detail
	busy = true
	_way = int(e.power)
	_clock = 0.0
	_was_at = 0.0
	_warm = true
	_done.clear()
	_down_at = -1.0
	_squash = 1.0
	_on_from = 0.0
	_on_until = INF
	has_picture = true
	match act:
		Goofy.AMBULANCE, Goofy.RUN_OVER:
			_start_ambulance(e, at, man, looks, bare)
		Goofy.FIRE_TRUCK:
			_start_fire(e, at, man, looks)
		Goofy.HATS:
			has_picture = false
			litter.throw(Litter.Kind.HAT, HAT_COUNT, at, 13.0, 2.4, _rink, _way, [League.team(e.team).brand_colour, League.team(e.team).trim_colour, Color(0.06, 0.06, 0.08), Color(0.85, 0.85, 0.82), Color(0.55, 0.08, 0.08), Color(0.10, 0.20, 0.45), Color(0.80, 0.55, 0.12)])
			_say("cheer", 1.0)
		Goofy.HOT_DOGS:
			litter.throw(Litter.Kind.HOT_DOG, THROWS, Vector2.ZERO, 17.0, 4.2, _rink, _way, HOT_DOG_COLOURS)
		Goofy.TRASH:
			_start_trash(referee)
		Goofy.BEATING:
			_start_beating(e, at, man, looks)
		Goofy.ZAMBONI:
			_start_zamboni()
		Goofy.FAN:
			has_picture = false
			_start_fan()
		Goofy.CANNON:
			_start_cannon()
		Goofy.MASCOTS:
			_start_mascots()
		Goofy.STANDS:
			_start_stands()
		_:
			busy = false


## Somebody skated into the fan.
func fan_down(at: Vector2, push: Vector2) -> void:
	if act != Goofy.FAN or _men.is_empty() or _down_at >= 0.0:
		return
	_down_at = _clock
	_fell_to = at + push.limit_length(9.0) * 0.35
	var deep: float = _rink.boards_distance(_fell_to) + 0.8
	if deep > 0.0:
		_fell_to -= _rink.boards_normal(_fell_to) * deep
	var s: SkaterState = state_of(_men[0])
	s.down = true
	s.facing = (-push).angle()
	_men[0].topple()


## Whoever is out there to be chased, or nowhere.
func chased() -> Vector3:
	return _men[0].position if busy and act == Goofy.FAN and not _men.is_empty() else Vector3.INF


## Everything is gone, but what lies on the ice stays until the faceoff.
func stop() -> void:
	busy = false
	stands_in_for = -1
	hides_officials = false
	clear_at = Vector2.INF
	for one: Node3D in _cast:
		one.queue_free()
	_cast.clear()
	_men.clear()
	_states.clear()
	_him = null
	_truck = null
	_holder = null
	_shirt = null
	_fire = null
	_water = null
	_steam = null
	if not _fans.is_empty():
		_fans.clear()
		_arena.settle()
		_arena.show_signs(true)


## The next faceoff: the ice is clean.
func sweep() -> void:
	stop()
	act = ""
	litter.clean()


## A call nobody in the building agrees with.
func pelt(at: Vector2) -> void:
	litter.throw(Litter.Kind.TRASH, TRASH_COUNT / 2, at, 4.0, 3.0, _rink, roundi(at.x * 10.0), [])


## Now is how many seconds of it are gone, of so many.
func work(now: float, tuning: SimTuning, scene: SkaterView.Scene) -> void:
	var dt: float = clampf(now - _clock, 0.0, 0.1)
	_was_at = _clock
	_clock = now
	match act:
		Goofy.AMBULANCE, Goofy.RUN_OVER:
			_ambulance(now)
		Goofy.FIRE_TRUCK:
			_fire_truck(now, dt)
		Goofy.HOT_DOGS:
			_hot_dogs(now)
		Goofy.TRASH:
			_trash(now)
		Goofy.BEATING:
			_beating(now)
		Goofy.ZAMBONI:
			_zamboni(now)
		Goofy.FAN:
			_fan(now, dt)
		Goofy.CANNON:
			_cannon(now, dt)
		Goofy.MASCOTS:
			_mascots(now)
		Goofy.STANDS:
			_stands(now, dt)
	for man: SkaterView in _states:
		var s: SkaterState = _states[man]
		if _warm:
			for i: int in 20:
				man.show_state(s, s, 1.0, tuning, 0.05, scene)
		man.show_state(s, s, 1.0, tuning, dt, scene)
		if now < _on_from or now > _on_until:
			man.visible = false
		if man is Mascot:
			(man as Mascot).wear_head()
	if _truck != null:
		_truck.roll(dt)
	_warm = false


# --- Small helpers -----------------------------------------------------------

func _say(sound: String, loudness: float, at := Vector3.INF) -> void:
	sounded.emit(sound, loudness, at)


## True once, the first time the clock is past this.
func _once(what: String, at: float) -> bool:
	if _clock < at or _done.has(what):
		return false
	_done[what] = true
	return true


func _join(one: Node3D) -> Node3D:
	add_child(one)
	_cast.append(one)
	return one


func _man(view: OfficialView, at: Vector3, facing: Vector3) -> OfficialView:
	_men.append(view)
	_put(view, at, facing)
	return view


func _put(view: SkaterView, at: Vector3, facing: Vector3, pace: float = 0.0) -> SkaterState:
	if not _states.has(view):
		_states[view] = SkaterState.new()
		_states[view].id = -1
	var s: SkaterState = _states[view]
	s.pos = Vector2(at.x, at.z)
	s.facing = Vector2(facing.x, facing.z).angle()
	s.stick_angle = s.facing
	s.vel = Vector2(facing.x, facing.z) * pace
	return s


func state_of(view: SkaterView) -> SkaterState:
	return _states[view]


func _car(kind: Truck.Kind) -> void:
	_truck = Truck.new()
	_join(_truck)
	_truck.build(kind)


## The car with its nose this way.
func _park(at: Vector3, nose: Vector3) -> void:
	_truck.global_transform = Transform3D(Basis.looking_at(nose, Vector3.UP), at)


## Up and down the ice from a spot, where there is most room, and the spot clear of net and boards.
func _make_room(at: Vector2, room: float) -> void:
	var spot := at
	spot.x = clampf(spot.x, -_rink.half_width() + 3.4, _rink.half_width() - 3.4)
	spot.y = clampf(spot.y, -_rink.half_length() + room, _rink.half_length() - room)
	if absf(spot.y) > _rink.goal_line_z() - 3.0 - room * 0.4 and absf(spot.x) < 4.0:
		spot.x = 4.0 * (1.0 if spot.x >= 0.0 else -1.0)
	_spot = Vector3(spot.x, 0, spot.y)
	_from = Vector3(0, 0, -1.0 if spot.y > 0.0 else 1.0)
	_side = Vector3(-1.0 if spot.x > 0.0 else 1.0, 0, 0)
	clear_at = spot


static func _puffs(amount: int, life: float, size: float, colour: Color, glows: bool) -> GPUParticles3D:
	var dot := QuadMesh.new()
	dot.size = Vector2(size, size)
	var paint := Materials.marker(colour)
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.albedo_texture = Effects._soft_dot()
	paint.vertex_color_use_as_albedo = true
	if glows:
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dot.material = paint
	var process := ParticleProcessMaterial.new()
	process.scale_min = 0.6
	process.scale_max = 1.4
	var fades := Gradient.new()
	fades.set_color(0, Color.WHITE)
	fades.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fades
	process.color_ramp = ramp
	var made := GPUParticles3D.new()
	made.amount = amount
	made.lifetime = life
	made.local_coords = false
	made.process_material = process
	made.draw_pass_1 = dot
	made.emitting = false
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.visibility_aabb = AABB(Vector3(-15, -3, -15), Vector3(30, 14, 30))
	return made


# --- The ambulance -----------------------------------------------------------

func _start_ambulance(e: SimEvent, at: Vector2, man: int, looks: int, bare: bool) -> void:
	_make_room(at, 10.0 if act == Goofy.RUN_OVER else 7.0)
	clear_room = 7.0
	stands_in_for = e.skater
	hides_officials = true
	_car(Truck.Kind.AMBULANCE)
	_truck.siren = true
	_holder = Node3D.new()
	_join(_holder)
	_rig = PlayerRig.new(_holder, "res://assets/models/skater.glb", League.team(e.team), man, looks)
	_rig.wear_helmet(not bare)
	_pain = Mocap.take("writhing_in_pain")
	for i: int in 2:
		var medic := OfficialView.new()
		_join(medic)
		medic.build_medic(i)
		_man(medic, _spot, _from)
		medic.visible = false


## Where the middle of the car is along the way it came, against the man on the ice.
func _drive(now: float) -> float:
	var half: float = _truck.half + 1.0
	if act == Goofy.AMBULANCE:
		# Backwards, up to his feet.
		return lerpf(19.0, half, 1.0 - pow(1.0 - clampf(now / 3.0, 0.0, 1.0), 2.0))
	# Over him, back over him, and once more, to be sure.
	if now < 1.7:
		return lerpf(20.0, -half - 0.8, smoothstep(-0.4, 1.0, now / 1.7))
	if now < 4.0:
		return lerpf(-half - 0.8, half + 1.2, smoothstep(2.2, 3.9, now))
	return lerpf(half + 1.2, -half, smoothstep(4.1, 5.0, now))


func _ambulance(now: float) -> void:
	var twice: bool = act == Goofy.RUN_OVER
	var stops: float = 5.0 if twice else 3.0
	var throws: float = stops + 2.1
	var away: float = throws + 0.95
	var along: float = _drive(now)
	var leaves: float = pow(maxf(now - away, 0.0), 2.0) * 4.2
	# Its back is always to him at the end.
	var nose: Vector3 = -_from if twice else _from
	along += leaves * (-1.0 if twice else 1.0)
	_park(_spot + _from * along, nose)
	_truck.doors = smoothstep(stops, stops + 0.35, now) * (1.0 - smoothstep(throws + 0.45, throws + 0.65, now))
	if _once("siren", 0.0):
		_say("siren", 0.55)
	if (not twice and _once("beeps", 0.5)) or (twice and _once("beeps", 2.2)):
		_say("reverse", 0.5)
	if _once("engine", away):
		_say("engine", 0.5)
	# Flat as a pancake for a moment, every time.
	var on_him: float = clampf(1.0 - (absf(along) - _truck.half) / 0.5, 0.0, 1.0) if twice and now < stops - 0.02 else 0.0
	_squash = move_toward(_squash, lerpf(1.0, 0.28, on_him), 0.10 if on_him > 0.0 else 0.035)
	for i: int in 3:
		if twice and _once("bump%d" % i, [0.95, 3.0, 4.5][i]):
			_say("hit_big", 0.9, _spot)
			_say("ooh", 0.9)
			shook.emit(0.8)
	var hop: float = on_him * 0.16 * absf(sin(now * 14.0))
	_truck.position.y = hop
	_truck.rotation.z = on_him * 0.05 * sin(now * 14.0)
	# Two swings, and in he goes.
	var picks: float = smoothstep(stops + 0.5, stops + 0.95, now)
	var flies: float = clampf((now - throws) / 0.45, 0.0, 1.0)
	var swing: float = sin((now - stops - 0.95) * TAU / 0.6) * 0.45 * picks * (1.0 - flies)
	var into: Vector3 = _from if not twice else -_from
	var place: Vector3 = _spot + Vector3.UP * lerpf(0.0, HELD, picks) + into * swing
	if flies > 0.0:
		var bed: Vector3 = _truck.global_transform * Vector3(0, 0.75, 0.4)
		place = (_spot + Vector3.UP * HELD).lerp(bed, flies) + Vector3.UP * 0.9 * flies * (1.0 - flies) * 2.0
	if _once("thud", throws + 0.42):
		_say("hit_big", 0.8, _spot)
		shook.emit(0.5)
	if _once("shut", throws + 0.62):
		_say("boards", 0.8, _spot)
		_say("cheer", 0.5)
	_holder.visible = now < throws + 0.66
	var lies := Basis(Vector3.UP.cross(_side).normalized() * -1.0, Vector3.UP, _side)
	_holder.global_transform = Transform3D(lies.orthonormalized().scaled(Vector3(1.0 + (1.0 - _squash) * 0.35, _squash, 1.0 + (1.0 - _squash) * 0.35)), place)
	if _pain != null:
		_rig.play_clip(_pain, fmod(now * (1.0 if picks < 0.5 else 0.3), _pain.length()), 1.0, 0.0, ClipPlayer.lies(_pain, 0.0) - PI * 0.5)
	for i: int in 2:
		var end: float = -1.0 if i == 0 else 1.0
		var medic: OfficialView = _men[i]
		_on_from = stops + 0.15
		_on_until = throws + 0.75
		# From the doors to his head and his feet.
		var there: Vector3 = _spot + _side * end * 1.15
		var walks: float = smoothstep(stops + 0.1, stops + 0.5, now)
		var stands: Vector3 = (there + into * 1.0).lerp(there, walks)
		medic.crouch = smoothstep(stops + 0.35, stops + 0.5, now) * (1.0 - picks)
		medic.carries = picks
		_put(medic, stands, -_side * end)
		for h: int in 2:
			medic.hands[h] = place + _side * end * 0.72 + into * (0.18 if h == 0 else -0.18) * end + Vector3.UP * 0.10
			medic.palms[h] = Vector3.UP
			medic.held[h] = (1.0 - flies) * walks
	if twice and now < stops:
		eye = _spot + _side * 6.6 + _from * 2.6 + Vector3.UP * 1.3
		look = _spot + Vector3.UP * 0.6 + _from * clampf(along, -4.0, 6.0) * 0.35
		lens = 52.0
	else:
		eye = _spot + _side * 5.8 - into * 2.6 + Vector3.UP * 1.7
		look = _spot + into * (1.1 + minf(leaves * 0.6, 4.0)) + Vector3.UP * 0.9
		lens = 50.0


# --- A man on fire -----------------------------------------------------------

func _start_fire(e: SimEvent, at: Vector2, man: int, looks: int) -> void:
	_make_room(at, 9.0)
	clear_room = 7.0
	stands_in_for = e.skater
	hides_officials = true
	_car(Truck.Kind.FIRE)
	_truck.siren = true
	var star := OfficialView.new()
	_join(star)
	star.build_bare(League.team(e.team), man, looks)
	star.wear_helmet(true)
	_man(star, _spot, _side)
	star.enact("fist_pump")
	_fire = _puffs(260, 0.65, 0.42, Color(1.0, 0.42, 0.06, 0.75), true)
	var burns: ParticleProcessMaterial = _fire.process_material as ParticleProcessMaterial
	burns.gravity = Vector3(0, 3.5, 0)
	burns.direction = Vector3.UP
	burns.spread = 18.0
	burns.initial_velocity_min = 0.6
	burns.initial_velocity_max = 1.8
	burns.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	burns.emission_box_extents = Vector3(0.30, 0.75, 0.30)
	_join(_fire)
	_fire.emitting = true
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.45, 0.10)
	glow.omni_range = 7.0
	glow.name = "Glow"
	_fire.add_child(glow)
	_water = _puffs(700, 0.85, 0.26, Color(0.78, 0.90, 1.0, 0.55), false)
	var wet: ParticleProcessMaterial = _water.process_material as ParticleProcessMaterial
	wet.gravity = Vector3(0, -7.0, 0)
	wet.spread = 3.0
	wet.initial_velocity_min = 13.0
	wet.initial_velocity_max = 14.5
	_join(_water)
	_steam = _puffs(120, 1.6, 0.9, Color(0.92, 0.95, 1.0, 0.30), false)
	var rises: ParticleProcessMaterial = _steam.process_material as ParticleProcessMaterial
	rises.gravity = Vector3(0, 0.9, 0)
	rises.initial_velocity_min = 0.4
	rises.initial_velocity_max = 1.6
	rises.spread = 70.0
	rises.direction = Vector3.UP
	rises.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	rises.emission_sphere_radius = 0.6
	_join(_steam)


func _fire_truck(now: float, _dt: float) -> void:
	var stops: float = 2.3
	var sprays: float = 2.8
	var hits: float = sprays + 0.45
	var ends: float = 5.4
	var star: OfficialView = _men[0]
	var stands: float = _truck.half + 5.2
	var along: float = lerpf(24.0, stands, 1.0 - pow(1.0 - clampf(now / stops, 0.0, 1.0), 2.0))
	_park(_spot + _from * along, -_from)
	if _once("siren", 0.0):
		_say("siren", 0.55)
	if _once("burns", 0.1):
		_say("cheer", 0.6)
	if _once("water", sprays):
		_say("hose", 0.8, _spot)
	# The water takes him off his feet and pushes him down the ice.
	var pushed: float = 3.4 * smoothstep(0.0, 1.0, clampf((now - hits - 0.1) / 1.9, 0.0, 1.0))
	var at: Vector3 = _spot - _from * pushed
	if _once("out", hits):
		_fire.emitting = false
		_steam.emitting = true
		star.topple()
		_say("hit", 0.6, _spot)
		_say("ooh", 0.8)
	if _once("dry", ends):
		_water.emitting = false
		_steam.emitting = false
		_say("claps", 0.8)
	_put(star, at, _side.lerp(_from, 0.3).normalized() if now < hits else _from)
	_fire.global_position = at + Vector3.UP * 0.9
	(_fire.get_node("Glow") as OmniLight3D).light_energy = (2.6 + 0.8 * sin(now * 23.0)) * (1.0 - smoothstep(hits - 0.1, hits + 0.3, now))
	_steam.global_position = at + Vector3.UP * 0.4
	var tip: Vector3 = _truck.global_transform * _truck.nozzle
	_water.global_position = tip
	_water.emitting = now > sprays and now < ends
	var goal: Vector3 = at + Vector3.UP * lerpf(1.2, 0.3, smoothstep(hits, hits + 0.6, now))
	var flat := Vector3(goal.x - tip.x, 0, goal.z - tip.z)
	var takes: float = flat.length() / 13.6
	(_water.process_material as ParticleProcessMaterial).direction = Vector3(flat.x, goal.y - tip.y + 3.5 * takes * takes, flat.z).normalized()
	eye = _spot + _side * 8.6 - _from * 1.8 + Vector3.UP * 1.9
	look = _spot + _from * (3.0 - pushed * 0.5) + Vector3.UP * 1.25
	lens = 58.0


# --- Things from the stands --------------------------------------------------

func _hot_dogs(now: float) -> void:
	if _once("start", 0.0):
		_say("cheer", 0.9)
	for i: int in 9:
		if _once("splat%d" % i, 1.3 + i * 0.45):
			_say("splat", 0.55)
	if now < 3.4:
		eye = Vector3(9.5, 7.5, 21.0).lerp(Vector3(8.0, 6.5, 17.0), now / 3.4)
		look = Vector3(0, 2.5, 0)
		lens = 56.0
	else:
		eye = Vector3(5.0, 0.55, 6.5).lerp(Vector3(3.2, 0.5, 5.4), (now - 3.4) / 4.0)
		look = Vector3(-1.5, 0.9, -5.0)
		lens = 48.0


func _start_trash(referee: Vector2) -> void:
	_make_room(referee, 6.0)
	clear_room = 3.5
	hides_officials = true
	var ref := OfficialView.new()
	_join(ref)
	ref.build_official(0)
	_man(ref, _spot, _side)
	litter.throw(Litter.Kind.TRASH, TRASH_COUNT, clear_at, 5.0, 4.0, _rink, _way, [])
	_say("boo", 1.0)


func _trash(now: float) -> void:
	var ref: OfficialView = _men[0]
	var ducks: float = smoothstep(1.1, 1.7, now)
	ref.crouch = ducks
	_put(ref, _spot, _side.rotated(Vector3.UP, sin(now * 1.7) * 0.5))
	# Both arms over his head.
	var head: Vector3 = ref.head_place().origin
	for h: int in 2:
		var out: float = -1.0 if h == 0 else 1.0
		var right: Vector3 = _side.cross(Vector3.UP)
		ref.hands[h] = head + Vector3.UP * (0.20 + 0.02 * sin(now * 11.0 + h)) + right * out * 0.10
		ref.palms[h] = Vector3.DOWN
		ref.held[h] = smoothstep(0.7, 1.2, now)
	if _once("again", 2.6):
		_say("boo", 0.9)
	for i: int in 7:
		if _once("bonk%d" % i, 1.4 + i * 0.55):
			_say("splat" if i % 2 == 0 else "pad", 0.6, _spot)
	eye = _spot + _side * 5.4 + _from * 1.6 + Vector3.UP * 1.5
	look = _spot + Vector3.UP * 0.95
	lens = 46.0


# --- The referee and a stick -------------------------------------------------

func _start_beating(e: SimEvent, at: Vector2, man: int, looks: int) -> void:
	_make_room(at, 6.0)
	clear_room = 5.0
	stands_in_for = e.skater
	hides_officials = true
	var ref := OfficialView.new()
	_join(ref)
	ref.build_official(0)
	_man(ref, _spot, -_from)
	_him = SkaterView.new()
	_join(_him)
	_him.build(League.team(e.team), man, looks)
	_put(_him, _spot - _from * 4.0, _from)


func _beating(now: float) -> void:
	var ref: OfficialView = _men[0]
	# He points at him first. That was a mistake.
	ref.arm_up = now < 0.9
	var near: float = smoothstep(0.2, 1.3, now)
	var there: Vector3 = _spot - _from * lerpf(4.0, 1.45, near)
	var s: SkaterState = _put(_him, there, _from, 3.0 * (1.0 - near))
	s.stick_angle = s.facing
	var falls: float = BLOWS_FROM + BLOWS * 2.0 + 0.2
	for i: int in MOST_BLOWS:
		var at: float = BLOWS_FROM + i * BLOWS
		if _once("swing%d" % i, at - 0.12):
			_him.play(&"slash")
		if _once("blow%d" % i, at + 0.05):
			_say("stick", 1.0, _spot)
			_say("hit", 0.5, _spot)
			shook.emit(0.25)
			if i == 1:
				_say("cheer", 0.8)
	ref.crouch = smoothstep(BLOWS_FROM, BLOWS_FROM + 0.4, now) if now < falls else 0.0
	var head: Vector3 = ref.head_place().origin
	for h: int in 2:
		ref.hands[h] = head + Vector3.UP * 0.17 + Vector3.RIGHT * (0.10 if h == 0 else -0.10) - _from * 0.05
		ref.palms[h] = Vector3.DOWN
		ref.held[h] = smoothstep(BLOWS_FROM - 0.1, BLOWS_FROM + 0.25, now) * (1.0 if now < falls else 0.0)
	var slid: float = 0.7 * smoothstep(falls, falls + 0.6, now)
	_put(ref, _spot + _from * slid, -_from)
	if _once("falls", falls):
		ref.topple()
		_say("hit_big", 0.7, _spot)
		_say("ooh", 0.9)
	if _once("done", BLOWS_FROM + BLOWS * MOST_BLOWS + 0.2):
		_him.celebrate(true, 0)
		_say("whistle", 0.6)
	eye = _spot + _side * 5.0 - _from * 1.6 + Vector3.UP * 1.45
	look = _spot - _from * 0.5 + Vector3.UP * 0.85
	lens = 44.0


# --- The ice machine ---------------------------------------------------------

func _start_zamboni() -> void:
	_from = Vector3(0, 0, -1.0 if _way % 2 == 0 else 1.0)
	_spot = Vector3(6.0 if _way % 4 < 2 else -6.0, 0, 0)
	_side = Vector3(-signf(_spot.x), 0, 0)
	clear_at = Vector2(_spot.x, _spot.z)
	clear_room = 6.0
	hides_officials = true
	_car(Truck.Kind.ZAMBONI)
	var driver := OfficialView.new()
	_join(driver)
	driver.build_crew(0)
	_holder = driver
	var ref := OfficialView.new()
	_join(ref)
	ref.build_official(0)
	_man(ref, _spot, _from)


func _zamboni(now: float) -> void:
	# Out it comes, nearly over the referee, and all the way back, beeping.
	var along: float = lerpf(24.0, 2.8, 1.0 - pow(1.0 - clampf(now / 3.4, 0.0, 1.0), 1.6)) + 16.0 * pow(clampf((now - 4.7) / 3.2, 0.0, 1.0), 1.5)
	_park(_spot + _from * along, -_from)
	var driver: OfficialView = _holder as OfficialView
	driver.global_transform = Transform3D(_truck.global_basis, _truck.global_transform * (_truck.seat - Vector3(0, BenchView.SEAT_TOP, 0)))
	BenchView.pose_seated(driver._rig, now, 0.0, 0.0)
	if _once("engine", 0.0):
		_say("engine", 0.55)
	if _once("horn", 2.3):
		_say("whistle", 0.8)
	if _once("ooh", JUMPS_AT):
		_say("ooh", 0.7)
	if _once("beeps", 4.7):
		_say("reverse", 0.5)
		_say("boo", 0.45)
	var ref: OfficialView = _men[0]
	var backs: float = 1.6 * smoothstep(2.5, 3.4, now)
	_put(ref, _spot - _from * backs, _from)
	var right: Vector3 = _from.cross(Vector3.UP)
	# He waves it off with both arms.
	var waves: float = smoothstep(1.2, 1.6, now)
	for h: int in 2:
		var out: float = -1.0 if h == 0 else 1.0
		ref.hands[h] = _spot - _from * backs + right * out * (0.30 + 0.25 * sin(now * 9.0)) + _from * 0.32 + Vector3.UP * 1.85
		ref.palms[h] = _from
		ref.held[h] = waves * (1.0 - smoothstep(6.2, 6.8, now))
	eye = _spot + _side * 5.2 - _from * 4.6 + Vector3.UP * 1.7
	look = _spot + _from * minf(along * 0.45, 4.5) + Vector3.UP * 1.15
	lens = 48.0


# --- A fan on the ice --------------------------------------------------------

func _start_fan() -> void:
	var fan := OfficialView.new()
	_join(fan)
	# A T-shirt, jeans and no gloves, so nobody takes him for a player.
	var clothes: TeamData = (load("res://data/crew.tres") as TeamData).duplicate() as TeamData
	var shirt: Color = [Color(1.0, 0.82, 0.05), Color(1.0, 0.30, 0.62), Color(0.30, 0.95, 0.25)][_way % 3]
	clothes.main_colour = shirt
	clothes.trim_colour = shirt
	clothes.accent_colour = Color(0.10, 0.17, 0.32)
	clothes.pants_colour = Color(0.10, 0.17, 0.32)
	clothes.glove_colour = Color(0.72, 0.52, 0.40)
	fan.build_bare(clothes, 0, _way % 6)
	var at: Vector2 = Goofy.fan_at(_rink, _way, 0.0)
	_man(fan, Vector3(at.x, 0, at.y), Vector3.FORWARD)
	fan.enact("jogging_stumble", true, 1.5)
	_say("cheer", 0.9)
	_say("whistle", 0.6)


func _fan(now: float, dt: float) -> void:
	var fan: OfficialView = _men[0]
	if _down_at >= 0.0:
		var s: SkaterState = state_of(fan)
		s.vel = Vector2.ZERO
		s.pos = s.pos.lerp(_fell_to, 1.0 - exp(-4.0 * dt))
		return
	var at: Vector2 = Goofy.fan_at(_rink, _way, now)
	var next: Vector2 = Goofy.fan_at(_rink, _way, now + 0.05)
	var way: Vector2 = (next - at).normalized()
	_put(fan, Vector3(at.x, 0, at.y), Vector3(way.x, 0, way.y), 3.0)
	# Arms up all the way.
	var right := Vector3(-way.y, 0, way.x)
	for h: int in 2:
		var out: float = -1.0 if h == 0 else 1.0
		fan.hands[h] = Vector3(at.x, 1.95 + 0.10 * sin(now * 12.0 + h * 2.0), at.y) + right * out * 0.42
		fan.palms[h] = Vector3(way.x, 0, way.y)
		fan.held[h] = 1.0


# --- Mascots -----------------------------------------------------------------

func _mascot(which: int, at: Vector3, facing: Vector3) -> Mascot:
	var one := Mascot.new()
	_join(one)
	one.build_mascot(_home if which == 0 else _away, which)
	_man(one, at, facing)
	return one


func _start_mascots() -> void:
	_spot = Vector3.ZERO
	_side = Vector3(0, 0, 1)
	clear_at = Vector2.ZERO
	clear_room = 6.5
	hides_officials = true
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var one: Mascot = _mascot(i, Vector3(side * 0.55, 0, 0), Vector3(-side, 0, 0))
		one.enact("combo_punch" if i == 0 else "punching_hook", true, 1.1)
	_say("cheer", 0.9)


func _mascots(now: float) -> void:
	var ends: float = 5.0
	var wins: int = _way % 2
	var turn: float = now * 0.35
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var out := Vector3(cos(turn), 0, sin(turn)) * side
		var gap: float = 0.62 + 0.05 * sin(now * 7.0 + i)
		if i != wins:
			gap += 1.1 * smoothstep(ends + 0.05, ends + 0.7, now)
		if now < ends or i == wins:
			_put(_men[i], out * gap, -out)
		else:
			state_of(_men[i]).pos = Vector2(out.x, out.z) * gap
	for i: int in 10:
		if _once("punch%d" % i, 0.35 + i * 0.47):
			_say("punch", 0.8, _spot)
			if i % 3 == 1:
				_say("ooh", 0.5)
	if _once("knocked", ends):
		var loser: OfficialView = _men[1 - wins]
		var s: SkaterState = state_of(loser)
		s.facing = (-s.pos).angle()
		loser.topple()
		_say("punch", 1.0, _spot)
		_say("hit_big", 0.8, _spot)
		_say("cheer", 1.0)
		shook.emit(0.7)
		_men[wins].enact("chicken_dance" if _way % 3 else "robot_hip_hop_dance")
	eye = Vector3(sin(now * 0.12) * 1.5, 1.7, 4.9 + 0.8 * smoothstep(ends, ends + 1.0, now))
	look = Vector3(0, 1.15, 0)
	lens = 46.0


# --- The shirt cannon --------------------------------------------------------

## A place in the stands across from the middle of the ice, low enough to see.
func _seats_near(along: float) -> Vector3:
	return Vector3(_rink.half_width() + ArenaView.row_offset(SEATS_ROW), ArenaView.row_height(SEATS_ROW), along)


func _wake(at: Vector3, within: float) -> void:
	_arena.show_signs(false)
	_fans = _arena.bring_to_life(at, within)
	_fans.sort_custom(func(a: MovingFan, b: MovingFan) -> bool: return a.position.distance_to(at) < b.position.distance_to(at))
	_seats.clear()
	for fan: MovingFan in _fans:
		_seats.append(fan.transform)
	# The seats are kept dark for the game, so they get a lamp of their own.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.light_energy = 3.2
	lamp.omni_range = 9.0
	_join(lamp)
	lamp.position = at - _side * 2.4 + Vector3(0, 4.2, 1.2)


func _start_cannon() -> void:
	_spot = Vector3(2.0, 0, 9.0)
	_side = Vector3(1, 0, 0)
	clear_at = Vector2(3.0, 9.0)
	clear_room = 5.5
	var one: Mascot = _mascot(0, _spot, _side)
	one.carries = 0.6
	# On this side of the ice there are benches, or on the other.
	if _rink.bench_side > 0.0:
		_side = -_side
		_spot.x = -_spot.x
		clear_at.x = -clear_at.x
	_wake(Vector3(_side.x * absf(_seats_near(0.0).x), _seats_near(0.0).y, SEATS_AT), 2.8)
	_shirt = Node3D.new()
	_join(_shirt)
	var cloth := Materials.flat(_home.brand_colour, 0.9)
	var roll: MeshInstance3D = Materials.add(_shirt, Materials.capsule(0.09, 0.34), cloth)
	roll.rotation.z = PI * 0.5
	Materials.add(_shirt, Materials.cylinder(0.093, 0.05), Materials.flat(Color.WHITE, 0.8)).rotation.z = PI * 0.5
	var gun := Node3D.new()
	gun.name = "Gun"
	_join(gun)
	var steel := Materials.flat(Color(0.12, 0.12, 0.14), 0.35)
	var tube: MeshInstance3D = Materials.add(gun, Materials.cylinder(0.12, 1.15, 18), Materials.flat(_home.trim_colour, 0.35), Vector3(0, 0, -0.35))
	tube.rotation.x = PI * 0.5
	Materials.add(gun, Materials.cylinder(0.135, 0.10, 18), steel, Vector3(0, 0, -0.90)).rotation.x = PI * 0.5
	var tank: MeshInstance3D = Materials.add(gun, Materials.capsule(0.10, 0.50), steel, Vector3(0, -0.20, 0.05))
	tank.rotation.x = PI * 0.5
	_holder = gun


func _cannon(now: float, dt: float) -> void:
	var one: OfficialView = _men[0]
	var target: Vector3 = _fans[0].head_spot() if not _fans.is_empty() else _spot + _side * 12.0 + Vector3.UP * 4.0
	var aim: Vector3 = (target - (_spot + Vector3.UP * 1.3)).normalized()
	var flat := Vector3(aim.x, 0, aim.z).normalized()
	var right: Vector3 = flat.cross(Vector3.UP)
	# He looks along the stands for a victim first.
	var seeks: float = sin(now * 2.6) * 0.5 * (1.0 - smoothstep(1.2, 1.9, now))
	var points: Vector3 = Vector3(flat.x, lerpf(0.75, aim.y + 0.12, smoothstep(1.2, 1.9, now)), flat.z).rotated(Vector3.UP, seeks).normalized()
	var kick: float = maxf(0.0, 1.0 - absf(now - SHOT_AT - 0.08) / 0.22) * 0.25
	_put(one, _spot, flat.rotated(Vector3.UP, seeks))
	var held: Vector3 = _spot + right * 0.16 + flat * 0.42 + Vector3.UP * 1.22 - points * kick
	_holder.global_transform = Transform3D(Basis.looking_at(points, Vector3.UP), held)
	for h: int in 2:
		one.hands[h] = held + points * (0.22 if h == 0 else -0.08) - Vector3.UP * 0.12 + right * (-0.05 if h == 0 else 0.08)
		one.palms[h] = Vector3.UP
		one.held[h] = 1.0
	if _once("music", 0.0):
		_say("cheer", 0.7)
	if _once("bang", SHOT_AT):
		_say("cannon", 1.0, _spot)
		shook.emit(0.5)
	var gone: float = clampf((now - SHOT_AT) / SHIRT_FLIES, 0.0, 1.0)
	var muzzle: Vector3 = held + points * 0.95
	var hit: float = now - SHOT_AT - SHIRT_FLIES
	_shirt.visible = now > SHOT_AT
	_shirt.global_position = muzzle.lerp(target, gone) + Vector3.UP * 4.0 * gone * (1.0 - gone) * 0.9
	_shirt.rotation = Vector3(now * 9.0, now * 5.0, 0)
	if hit > 0.0:
		# It bounces off his face and drops into the next row.
		_shirt.global_position = target + -_side * hit * 1.6 + Vector3.UP * (1.6 * hit - 4.9 * hit * hit)
		_shirt.visible = hit < 0.8
	if _once("bonk", SHOT_AT + SHIRT_FLIES):
		_say("hit_big", 0.9)
		_say("ooh", 1.0)
	for i: int in _fans.size():
		var fan: MovingFan = _fans[i]
		fan.watches = _spot + Vector3.UP * 1.5 if hit < 0.1 or i == 0 else _fans[0].global_position + Vector3.UP * 0.5
		if _warm:
			fan.plan = [[0.0, MovingFan.Pose.LAP], [0.2 + 0.13 * (i % 7), MovingFan.Pose.CHEER if i == 0 else MovingFan.Pose.CLAP], [SHOT_AT + SHIRT_FLIES + 0.05 + 0.05 * (i % 5), MovingFan.Pose.CHEER if i == 0 else MovingFan.Pose.HEAD if i % 2 else MovingFan.Pose.GASP]]
		fan.move(now, dt)
	if not _fans.is_empty() and hit > 0.0:
		# Over backwards, seat and all.
		var tips: float = smoothstep(0.0, 0.32, hit) * 1.45 + sin(minf(hit, 1.2) * 14.0) * 0.08 * exp(-hit * 3.0)
		_fans[0].transform = _seats[0] * Transform3D(Basis(Vector3.RIGHT, tips), Vector3(0, 0.12 * smoothstep(0.0, 0.3, hit), 0.10 * tips))
	if now < SHOT_AT + 0.28:
		eye = _spot - _side * 2.9 + Vector3(0, 1.95, 2.0)
		look = _spot + _side * 3.0 + Vector3.UP * 1.75
		lens = 52.0
	else:
		var seat: Vector3 = _seats[0].origin if not _seats.is_empty() else target
		eye = seat - _side * 2.6 + Vector3(0, 1.75, 0.9)
		look = seat + Vector3.UP * 0.85
		lens = 46.0


# --- A fight in the stands ---------------------------------------------------

func _start_stands() -> void:
	_side = Vector3(-1.0 if _rink.bench_side > 0.0 else 1.0, 0, 0)
	var middle := Vector3(_side.x * absf(_seats_near(0.0).x), _seats_near(0.0).y, SEATS_AT)
	_wake(middle, 2.9)
	_spot = middle
	litter.throw(Litter.Kind.TRASH, 30, Vector2(_side.x * (_rink.half_width() - 1.5), SEATS_AT), 2.5, 4.5, _rink, _way, [])
	_say("cheer", 0.7)


func _stands(now: float, dt: float) -> void:
	var foe: int = 1
	# Whoever sits next to him in the same row.
	for i: int in range(1, _fans.size()):
		if absf(_seats[i].origin.y - _seats[0].origin.y) < 0.15:
			foe = i
			break
	for i: int in _fans.size():
		var fan: MovingFan = _fans[i]
		var fights: bool = i == 0 or i == foe
		if _warm:
			if fights:
				fan.twists = 0.0
				fan.plan = [[0.0, MovingFan.Pose.CHEER]]
				for k: int in 16:
					fan.plan.append([0.5 + k * 0.42 + (0.21 if i == 0 else 0.0), MovingFan.Pose.POINT if k % 2 == 0 else MovingFan.Pose.HEAD])
			else:
				fan.plan = [[0.0, MovingFan.Pose.GASP], [0.8 + 0.17 * (i % 6), MovingFan.Pose.CLAP if i % 3 else MovingFan.Pose.HEAD]]
		fan.watches = _fans[foe if i == 0 else 0].head_spot() if _fans.size() > foe else _spot
		if fights and _fans.size() > foe:
			var other: Vector3 = _seats[foe if i == 0 else 0].origin
			var to: Vector3 = other - _seats[i].origin
			to.y = 0.0
			var lunge: float = 0.10 * sin(now * 7.5 + (0.0 if i == 0 else PI))
			var turned := Basis.looking_at(to.normalized(), Vector3.UP).rotated(Vector3.UP, 0.12 * sin(now * 6.0 + i))
			var at: Vector3 = _seats[i].origin + to.normalized() * (maxf(to.length() - 0.72, 0.0) * 0.5 + lunge)
			fan.transform = Transform3D(turned.scaled(_seats[i].basis.get_scale()), at + Vector3.UP * 0.05 * absf(sin(now * 9.0)))
		fan.move(now, dt)
	for i: int in 12:
		if _once("punch%d" % i, 0.7 + i * 0.5):
			_say("punch", 0.55)
			if i % 4 == 2:
				_say("ooh", 0.6)
	var middle: Vector3 = (_seats[0].origin + _seats[foe].origin) * 0.5 if _fans.size() > foe else _spot
	eye = middle - _side * 2.6 + Vector3(0, 1.75, 0.5 + 0.10 * sin(now * 3.0))
	look = middle + Vector3.UP * 0.95
	lens = 48.0
