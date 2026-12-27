class_name GlassCrew
extends Node3D
## Two men carry a new pane to the hole in the glass, lift it over the boards and
## drop it into the frame. For show only: the sim just waits.

## Parts of the whole job: at the boards, up in the air, down in the frame.
const THERE: float = 0.34
const LIFTED: float = 0.62
const IN: float = 0.84
## Where they start, metres in from the boards, and how near they come.
const FROM: float = 3.2
## They come from this far along the boards, already moving, and step back this far when it is in.
const ASIDE: float = 4.2
const BACK: float = 0.9
const NEAR: float = 0.42

## How high the pane is carried, how far over the boards it is lifted, and how far
## it drops into the frame.
const CARRIED: float = 0.74
const OVER: float = 0.10
const DROP: float = 0.14
## Each man's place: past the end of the pane, and this far in from it.
const PAST: float = 0.10
const OFF: float = 0.40
## Where his hands go: one under the bottom edge this far in from the end, one on
## the end itself this far above that.
const UNDER: float = 0.14
const UPPER: float = 0.62

signal pane_in

var busy: bool = false
var _men: Array[OfficialView] = []
var _now: Array[SkaterState] = []
var _before: Array[SkaterState] = []
var _pane: MeshInstance3D
var _rink: RinkSpec
## The first picture: their bodies settle before anybody sees them.
var _warm: bool = false
## The hole: a spot at the foot of the pane, and the way in to the ice.
var _hole := Vector3.ZERO
var _into := Vector3.ZERO
var _done: bool = false
## Which way along the boards they come from.
var _aside := Vector3.ZERO


func build(rink: RinkSpec) -> void:
	_rink = rink
	for i: int in 2:
		var man := OfficialView.new()
		add_child(man)
		man.build_crew(i)
		_men.append(man)
		_now.append(SkaterState.new())
		_before.append(SkaterState.new())
	var glass: StandardMaterial3D = Materials.flat(Color(0.78, 0.90, 0.95, 0.30), 0.05)
	glass.metallic_specular = 0.9
	_pane = Materials.add(self, Materials.box(Vector3(ArenaView.PANE - 0.03, rink.glass_height, 0.02)), glass)
	_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Polished edges, so that it is seen to be a sheet of glass.
	var rim: StandardMaterial3D = Materials.flat(Color(0.72, 0.95, 0.90, 0.85), 0.1)
	rim.emission_enabled = true
	rim.emission = Color(0.22, 0.34, 0.32)
	for side: float in [-1.0, 1.0]:
		var end: MeshInstance3D = Materials.add(_pane, Materials.box(Vector3(0.018, rink.glass_height, 0.026)), rim)
		end.position.x = side * (ArenaView.PANE * 0.5 - 0.02)
		var edge: MeshInstance3D = Materials.add(_pane, Materials.box(Vector3(ArenaView.PANE - 0.03, 0.018, 0.026)), rim)
		edge.position.y = side * rink.glass_height * 0.5
	visible = false


func start(hole: Vector3, into: Vector3) -> void:
	_hole = hole
	_into = into
	busy = true
	_done = false
	visible = true
	_pane.visible = true
	# From the side the picture is not taken from.
	_aside = into.cross(Vector3.UP).normalized()
	_aside *= signf(_aside.dot(hole) + 0.0001) * ASIDE
	_warm = true


func stop() -> void:
	busy = false
	visible = false


## part is how much of the job is done, 0 to 1.
func work(part: float, tuning: SimTuning, dt: float, scene: SkaterView.Scene) -> void:
	# Already on their way when we first see them, and slower and slower.
	var walk: float = 1.0 - pow(1.0 - clampf(part / THERE, 0.0, 1.0), 2.0)
	var back: float = smoothstep(IN + 0.04, 1.0, part)
	var lift: float = smoothstep(THERE - 0.04, LIFTED, part)
	var down: float = smoothstep(LIFTED, IN, part)
	var half: float = _rink.glass_height * 0.5
	var away: float = lerpf(lerpf(FROM, NEAR, walk), 0.0, smoothstep(0.62, 1.0, lift))
	var high: float = lerpf(CARRIED, _rink.board_height + OVER + DROP, lift) - DROP * down + half
	_pane.global_transform = Transform3D(Basis(_into.cross(Vector3.UP), Vector3.UP, -_into).orthonormalized(), _hole + _into * away + _aside * (1.0 - walk) + Vector3.UP * high)
	if part >= IN and not _done:
		_done = true
		_pane.visible = false
		pane_in.emit()
	var along: Vector3 = _into.cross(Vector3.UP).normalized()
	for i: int in 2:
		_before[i].copy_from(_now[i])
		_place(i, part, walk, back)
		if _warm:
			_before[i].copy_from(_now[i])
		elif dt > 0.0:
			_now[i].vel = (_now[i].pos - _before[i].pos) / dt
		var side: float = -1.0 if i == 0 else 1.0
		var bottom: Vector3 = _pane.global_position + Vector3.DOWN * half
		var end: Vector3 = along * side * ArenaView.PANE * 0.5
		var let_go: float = 1.0 - smoothstep(IN + 0.10, IN + 0.15, part)
		# Facing the boards, the first man has the pane on his left. Once it is in, both
		# lean on it to seat it.
		var seated: float = smoothstep(IN - 0.02, IN + 0.03, part)
		var under: int = i
		_men[i].hands[under] = (bottom + end - along * side * UNDER + Vector3.DOWN * 0.03).lerp(bottom + end - along * side * 0.30 + _into * 0.05 + Vector3.UP * 0.22, seated)
		_men[i].palms[under] = Vector3.UP.lerp(-_into, seated)
		_men[i].hands[1 - under] = (bottom + end + along * side * 0.03 + Vector3.UP * UPPER).lerp(bottom + end + along * side * 0.05 + _into * 0.05 + Vector3.UP * 0.46, seated)
		_men[i].palms[1 - under] = (-along * side).lerp(-_into, seated)
		for h: int in 2:
			_men[i].held[h] = let_go
		_men[i].carries = 1.0 - 0.6 * back
		_men[i].lifts = lift * (1.0 - 0.5 * down)
		_men[i].show_state(_now[i], _now[i], 1.0, tuning, dt, scene)
		if _warm:
			for k: int in 30:
				_men[i].show_state(_now[i], _now[i], 1.0, tuning, 0.05, scene)
	_warm = false


## Each has his own end of the pane, and faces the boards.
func _place(i: int, part: float, walk: float, back: float) -> void:
	var along: Vector3 = _into.cross(Vector3.UP).normalized()
	var at: Vector3 = _hole + _into * (lerpf(FROM, NEAR, walk) + OFF + BACK * back - (NEAR - 0.02) * smoothstep(THERE - 0.06, THERE + 0.10, part) * (1.0 - back)) + _aside * (1.0 - walk) + along * (-1.0 if i == 0 else 1.0) * (ArenaView.PANE * 0.5 + PAST)
	_now[i].id = -1
	_now[i].pos = Vector2(at.x, at.z)
	# Half turned to where he is going until he is there.
	var way: Vector3 = -_into - _aside.normalized() * 0.7 * (1.0 - smoothstep(0.75, 1.0, walk))
	_now[i].facing = Vector2(way.x, way.z).angle()
