class_name GlassCrew
extends Node3D
## Two men carry a new pane to the hole in the glass, lift it over the boards and
## drop it into the frame. For show only: the sim just waits.

## Parts of the whole job: at the boards, up in the air, down in the frame.
const THERE: float = 0.34
const LIFTED: float = 0.62
const IN: float = 0.84
## Where they start, metres in from the boards, and how near they come.
const FROM: float = 3.4
const NEAR: float = 0.42

signal pane_in

var busy: bool = false
var _men: Array[OfficialView] = []
var _now: Array[SkaterState] = []
var _before: Array[SkaterState] = []
var _pane: MeshInstance3D
var _rink: RinkSpec
## The hole: a spot at the foot of the pane, and the way in to the ice.
var _hole := Vector3.ZERO
var _into := Vector3.ZERO
var _done: bool = false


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
	visible = false


func start(hole: Vector3, into: Vector3) -> void:
	_hole = hole
	_into = into
	busy = true
	_done = false
	visible = true
	_pane.visible = true
	for i: int in 2:
		_place(i, 0.0)
		_before[i].copy_from(_now[i])


func stop() -> void:
	busy = false
	visible = false


## part is how much of the job is done, 0 to 1.
func work(part: float, tuning: SimTuning, dt: float, scene: SkaterView.Scene) -> void:
	var walk: float = smoothstep(-0.12, 1.0, part / THERE)
	var lift: float = smoothstep(THERE - 0.04, LIFTED, part)
	var down: float = smoothstep(LIFTED, IN, part)
	var half: float = _rink.glass_height * 0.5
	var away: float = lerpf(lerpf(FROM, NEAR, walk), 0.0, smoothstep(0.55, 1.0, lift))
	var high: float = lerpf(half + 0.22, _rink.board_height + half + 0.34, lift) - 0.34 * down
	_pane.global_transform = Transform3D(Basis(_into.cross(Vector3.UP), Vector3.UP, -_into).orthonormalized(), _hole + _into * away + Vector3.UP * high)
	if part >= IN and not _done:
		_done = true
		_pane.visible = false
		pane_in.emit()
	var along: Vector3 = _into.cross(Vector3.UP).normalized()
	for i: int in 2:
		_before[i].copy_from(_now[i])
		_place(i, walk)
		if dt > 0.0:
			_now[i].vel = (_now[i].pos - _before[i].pos) / dt
		var side: float = -1.0 if i == 0 else 1.0
		var edge: Vector3 = _pane.global_position + along * side * (ArenaView.PANE * 0.5 + 0.02)
		# Once it is in they give it a slap with both hands.
		var slap: float = smoothstep(IN, IN + 0.05, part) * (0.5 + 0.5 * cos((part - IN) * 75.0))
		for h: int in 2:
			var at: Vector3 = edge
			at.y = clampf(_pane.global_position.y - half * 0.45 + 0.42 * h, 0.85 + 0.42 * h, 1.45 + 0.35 * h)
			at += _into * (0.05 + (0.20 * slap if part > IN else 0.0))
			_men[i].hands[h] = at
			_men[i].held[h] = 1.0
		_men[i].show_state(_now[i], _now[i], 1.0, tuning, dt, scene)


## Each has his own end of the pane, and faces the boards.
func _place(i: int, walk: float) -> void:
	var along: Vector3 = _into.cross(Vector3.UP).normalized()
	var at: Vector3 = _hole + _into * (lerpf(FROM, NEAR, walk) + 0.32) + along * (-1.0 if i == 0 else 1.0) * (ArenaView.PANE * 0.5 + 0.26)
	_now[i].id = -1
	_now[i].pos = Vector2(at.x, at.z)
	_now[i].facing = Vector2(-_into.x, -_into.z).angle()
