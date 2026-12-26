class_name Officials
extends Node3D
## The referee and a linesman. They only watch: the calls come from the sim, and
## these two skate to where they would be standing and put an arm up.

const PACE: float = 8.0
const PUSH: float = 12.0
## Metres from the boards they stay out of the way at.
const FROM_BOARDS: float = 1.0
## Room they leave around players.
const ROOM: float = 1.6


var _views: Array[OfficialView] = []
var _now: Array[SkaterState] = []
var _before: Array[SkaterState] = []


func build() -> void:
	for i: int in 2:
		var view := OfficialView.new()
		add_child(view)
		view.build_official(i)
		_views.append(view)
		_now.append(SkaterState.new())
		_before.append(SkaterState.new())


## Straight to their spots, for a faceoff.
func place(sim: MatchSim) -> void:
	for i: int in 2:
		_now[i].pos = _post(i, sim)
		_now[i].vel = Vector2.ZERO
		_now[i].facing = (_watched(i, sim) - _now[i].pos).angle()
		_before[i].copy_from(_now[i])


## Once per tick.
func step(sim: MatchSim) -> void:
	for i: int in 2:
		var man: SkaterState = _now[i]
		_before[i].copy_from(man)
		var post: Vector2 = _post(i, sim)
		if sim.phase != MatchSim.Phase.FACEOFF:
			for s: SkaterState in sim.active:
				var gap: Vector2 = man.pos - s.pos
				if gap.length() < ROOM:
					post += gap.normalized() * ROOM
		var want: Vector2 = ((post - man.pos) * 1.6).limit_length(PACE)
		man.vel = man.vel.move_toward(want, PUSH * MatchSim.DT)
		man.pos += man.vel * MatchSim.DT
		var over: float = sim.rink.boards_distance(man.pos) + sim.tuning.skater_radius
		if over > 0.0:
			man.pos -= sim.rink.boards_normal(man.pos) * over
		# Going far he looks where he is going. Otherwise he backs and glides with his eyes on play.
		var look: Vector2 = man.vel if man.vel.length() > 4.5 else _watched(i, sim) - man.pos
		man.facing = rotate_toward(man.facing, look.angle(), 5.0 * MatchSim.DT)
		man.backskating = man.vel.length() > 0.6 and man.vel.dot(man.facing_dir()) < 0.0
		_views[i].arm_up = i == 0 and not sim.ref.delayed.is_empty()


func show_state(blend: float, tuning: SimTuning, dt: float, scene: SkaterView.Scene) -> void:
	for i: int in 2:
		_views[i].show_state(_before[i], _now[i], blend, tuning, dt, scene)


static func _watched(i: int, sim: MatchSim) -> Vector2:
	return sim.faceoff_spot if sim.phase == MatchSim.Phase.FACEOFF and i == 1 else sim.puck.flat_pos()


## Where each of them belongs right now. The benches are on the left, so the
## referee keeps to the right.
static func _post(i: int, sim: MatchSim) -> Vector2:
	var wall: float = sim.rink.half_width() - FROM_BOARDS
	var puck: Vector2 = sim.puck.flat_pos()
	var line: float = sim.rink.goal_line_z()
	if sim.solo != null:
		var dir: float = MatchSim.attack_dir(sim.skaters[sim.solo.shooter].team)
		return Vector2(5.0, line * dir) if i == 0 else Vector2(wall, 0.0)
	if sim.phase == MatchSim.Phase.FACEOFF:
		var spot: Vector2 = sim.faceoff_spot
		var inside: float = -1.0 if spot.x > 0.0 else 1.0
		return spot + Vector2(1.25 * inside, 0.0) if i == 1 else Vector2(wall, clampf(spot.y - 6.0 * signf(spot.y + 0.01), -line, line))
	if i == 0:
		return Vector2(wall, clampf(puck.y - 5.0 * signf(sim.puck.vel.z + puck.y * 0.2), -line + 4.0, line - 4.0))
	return Vector2(-wall, clampf(puck.y, -sim.rink.blue_line_z(), sim.rink.blue_line_z()))
