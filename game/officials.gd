class_name Officials
extends Node3D
## The referee and a linesman. They only watch: the calls come from the sim, and
## these two skate to where they would be standing, put an arm up and drop the puck.

const PACE: float = 8.0
const PUSH: float = 12.0
## Metres from the boards they stay out of the way at.
const FROM_BOARDS: float = 1.0
## Room they leave around players.
const ROOM: float = 1.6
## The linesman at a faceoff: how far from the dot he stands, how far out he
## comes from, and how high he holds the puck.
const BY_THE_DOT: float = 0.86
const COMES_FROM: float = 2.6
const PUCK_HIGH: float = 0.72
const CARRIED := Vector2(0.42, 0.98)


var _views: Array[OfficialView] = []
var _now: Array[SkaterState] = []
var _before: Array[SkaterState] = []
## The call the referee is showing, and how much longer.
var _call: String = ""
var _call_left: float = 0.0
## Seconds he shows it, after he has let the whistle go.
const CALL_TIME: float = 2.6
const CALL_AFTER: float = 0.25
## How far from a fight he watches it.
const FIGHT_ROOM: float = 2.3
## The count over a man who is out cold, in seconds from the last punch: down on his knees, the
## slaps on the ice, the bell, and up again to wave it off.
const KNEEL_BY: float = 1.5
const SLAPS: Array[float] = [1.75, 2.35, 2.95]
const BELL_AT: float = 3.35
const COUNT_ENDS: float = 5.0
## Where he kneels: this far beside the head.
const BY_HIM: float = 0.62

## One of the slaps, or the bell.
signal slapped
signal rang

## Seconds into the count, or -1. Where the head lies, and the side he comes to.
var _count: float = -1.0
var _head := Vector2.ZERO
var _side := Vector2.ZERO


func build() -> void:
	for i: int in 2:
		var view := OfficialView.new()
		add_child(view)
		view.build_official(i)
		_views.append(view)
		_now.append(SkaterState.new())
		_before.append(SkaterState.new())


## Straight to their spots. For a faceoff the linesman still has a few metres to skate.
func place(sim: MatchSim) -> void:
	for i: int in 2:
		_now[i].pos = _post(i, sim)
		if i == 1 and sim.phase == MatchSim.Phase.FACEOFF:
			_now[i].pos += Vector2(COMES_FROM * _inside(sim), 0.0)
		_now[i].vel = Vector2.ZERO
		_now[i].facing = (_watched(i, sim) - _now[i].pos).angle()
		if i == 0 and sim.whistle != null and sim.whistle.body != null:
			_be(sim.whistle.body)
		_before[i].copy_from(_now[i])


## The one who is a person is run over.
func flatten(whistle: Whistle, tick: int) -> void:
	_views[0].flatten(whistle.body.vel, whistle.body.facing, whistle.tuning.down_time, tick)


## The referee turns to everybody and shows what it was for.
func call_out(what: String) -> void:
	_call = what
	_call_left = CALL_TIME + CALL_AFTER


## Somebody is out cold with his head here. side is where the referee should kneel from him.
func count_out(head: Vector2, side: Vector2) -> void:
	_count = 0.0
	_head = head
	_side = side.normalized()


## Where the referee is drawn, for the camera behind him.
func referee_at(blend: float) -> Vector2:
	return _before[0].pos.lerp(_now[0].pos, blend)


## How far down his hand is, 0 to 1: up slowly, down fast.
static func slap_at(count: float) -> float:
	for at: float in SLAPS:
		if absf(count - at) < 0.30:
			return smoothstep(at - 0.10, at, count) * (1.0 - smoothstep(at + 0.08, at + 0.28, count))
	return 0.0


func _step_count() -> void:
	var before: float = _count
	_count += MatchSim.DT
	for at: float in SLAPS:
		if before < at and _count >= at:
			slapped.emit()
	if before < BELL_AT and _count >= BELL_AT:
		rang.emit()
		call_out("knockout")
	if _count > COUNT_ENDS:
		_count = -1.0


## Once per tick.
func step(sim: MatchSim) -> void:
	_step_all(sim)
	if sim.whistle != null and sim.whistle.body != null:
		_be(sim.whistle.body)


## The referee is a person: he is wherever that one skates.
func _be(body: SkaterState) -> void:
	_now[0].copy_from(body)
	_now[0].team = 0


func _step_all(sim: MatchSim) -> void:
	_call_left = maxf(_call_left - MatchSim.DT, 0.0) if sim.phase == MatchSim.Phase.DEAD else 0.0
	if sim.phase != MatchSim.Phase.DEAD:
		_count = -1.0
	elif _count >= 0.0:
		_step_count()
	for i: int in 2:
		var man: SkaterState = _now[i]
		_before[i].copy_from(man)
		var post: Vector2 = _post(i, sim)
		var counts: bool = i == 0 and _count >= 0.0
		var kneels: bool = counts and _count > KNEEL_BY * 0.45 and _count < BELL_AT
		_views[i].crouch = move_toward(_views[i].crouch, 1.0 if kneels and man.pos.distance_to(_head + _side * BY_HIM) < 0.5 else 0.0, MatchSim.DT * 2.6)
		_views[i].slaps = _views[i].crouch
		_views[i].hands[1] = Vector3(_head.x, 0.0, _head.y) + Vector3(_side.x, 0.0, _side.y) * 0.30 + Vector3.UP * lerpf(0.72, 0.06, slap_at(_count))
		if i == 0:
			_views[0].held[1] = _views[0].crouch
		if counts:
			post = _head + _side * BY_HIM
		elif sim.phase != MatchSim.Phase.FACEOFF:
			for s: SkaterState in sim.active:
				var gap: Vector2 = man.pos - s.pos
				if gap.length() < ROOM:
					post += gap.normalized() * ROOM
		var dropping: bool = i == 1 and sim.phase == MatchSim.Phase.FACEOFF
		var hurries: bool = dropping or counts
		var want: Vector2 = ((post - man.pos) * (3.4 if hurries else 1.6)).limit_length(3.6 if dropping else PACE)
		man.vel = man.vel.move_toward(want, (PUSH * 2.0 if hurries else PUSH) * MatchSim.DT)
		man.pos += man.vel * MatchSim.DT
		var over: float = sim.rink.boards_distance(man.pos) + sim.tuning.skater_radius
		if over > 0.0:
			man.pos -= sim.rink.boards_normal(man.pos) * over
		# Going far he looks where he is going. Otherwise he backs and glides with his eyes on play.
		var look: Vector2 = man.vel if man.vel.length() > 4.5 else _watched(i, sim) - man.pos
		if counts:
			look = _head - man.pos
		man.facing = rotate_toward(man.facing, look.angle(), (9.0 if counts else 5.0) * MatchSim.DT)
		man.backskating = man.vel.length() > 0.6 and man.vel.dot(man.facing_dir()) < 0.0
		var shows: bool = i == 0 and _call_left > 0.0 and _call_left < CALL_TIME
		if shows:
			# He stops for it, and looks down the ice to where the picture is from.
			man.vel = man.vel.move_toward(Vector2.ZERO, PUSH * 2.0 * MatchSim.DT)
			man.facing = rotate_toward(man.facing, (-_side).angle() if counts else PI * 0.5, 9.0 * MatchSim.DT)
			man.backskating = false
		_views[i].signal_for = _call if shows else ""
		_views[i].stoop = 1.0 if dropping and man.pos.distance_to(post) < 0.6 and sim.faceoff_timer > -0.25 else 0.0
		_views[i].arm_up = i == 0 and (not sim.ref.delayed.is_empty() or sim.whistle != null and sim.whistle.asking)


## The puck in the linesman's hand: by his side on the way in, then over the dot.
func puck_in_hand(sim: MatchSim, blend: float) -> Vector3:
	var man: SkaterState = _now[1]
	var at: Vector2 = _before[1].pos.lerp(man.pos, blend)
	var by_him: Vector2 = at + man.facing_dir() * CARRIED.x
	var over: Vector2 = sim.faceoff_spot + Vector2(0.10 * _inside(sim), 0.0)
	var low: float = _views[1].stooped()
	var flat: Vector2 = by_him.lerp(over, low)
	return Vector3(flat.x, lerpf(CARRIED.y, PUCK_HIGH, low), flat.y)


## His hand goes with the puck until he lets go.
func hold_puck(at: Vector3, holding: bool, dt: float) -> void:
	_views[1].hands[1] = at + Vector3(0.05 * signf(_now[1].pos.x - at.x), 0.10, 0.0) if holding else _views[1].hands[1]
	_views[1].held[1] = move_toward(_views[1].held[1], 1.0 if holding else 0.0, dt * (6.0 if holding else 3.5))


func show_state(blend: float, tuning: SimTuning, dt: float, scene: SkaterView.Scene) -> void:
	for i: int in 2:
		_views[i].show_state(_before[i], _now[i], blend, tuning, dt, scene)


static func _watched(i: int, sim: MatchSim) -> Vector2:
	return sim.faceoff_spot if sim.phase == MatchSim.Phase.FACEOFF and i == 1 else sim.puck.flat_pos()


## Which way the middle of the ice is from the dot.
static func _inside(sim: MatchSim) -> float:
	return -1.0 if sim.faceoff_spot.x > 0.0 else 1.0


## Where each of them belongs right now. The referee keeps to the side without benches.
static func _post(i: int, sim: MatchSim) -> Vector2:
	var wall: float = sim.rink.box_x(-FROM_BOARDS)
	var puck: Vector2 = sim.puck.flat_pos()
	var line: float = sim.rink.goal_line_z()
	if i == 0 and sim.fight != null and sim.fight.stage != Fight.Stage.OFFER:
		return sim.fight.spot + CameraShots.behind_fight(sim.fight.spot, sim.fight.angle) * FIGHT_ROOM
	if sim.solo != null:
		var dir: float = MatchSim.attack_dir(sim.skaters[sim.solo.shooter].team)
		return Vector2(5.0, line * dir) if i == 0 else Vector2(wall, 0.0)
	if sim.phase == MatchSim.Phase.FACEOFF:
		var spot: Vector2 = sim.faceoff_spot
		return spot + Vector2(BY_THE_DOT * _inside(sim), 0.0) if i == 1 else Vector2(wall, clampf(spot.y - 6.0 * signf(spot.y + 0.01), -line, line))
	if i == 0:
		return Vector2(wall, clampf(puck.y - 5.0 * signf(sim.puck.vel.z + puck.y * 0.2), -line + 4.0, line - 4.0))
	return Vector2(-wall, clampf(puck.y, -sim.rink.blue_line_z(), sim.rink.blue_line_z()))
