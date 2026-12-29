class_name CupShow
extends IceShow
## Your team has won it all: one man lifts the cup at centre ice, takes it round the rink with
## everybody behind him, and then they all sit for the photo.

signal lifted
signal lap_began
signal photo_taken

enum Part { LIFT, LAP, POSE, PHOTO }

const LIFT_TIME: float = 6.0
const LAP_TIME: float = 11.0
const POSE_TIME: float = 2.6
## When he starts to lift it, and how long that takes.
const UP_AT: float = 1.5
const UP_TIME: float = 0.9
const OTHERS: int = 9
## The cup next to the size it was drawn at.
const SIZE: float = 0.88
const KNEELING: int = 4
const LAP := Vector2(7.6, 15.5)
const LAP_SPEED: float = 5.2
const PHOTO_SIZE := Vector2i(1440, 810)
const FRAME := Rect2(330, 140, 1260, 750)
const EDGE: float = 26.0
const TILT: float = -2.4
const FLASH_TIME: float = 0.7
## A second press this soon was meant for the part before.
const GUARD: float = 0.8
const CONFETTI: int = 700

var part: Part = Part.LIFT
var _hero: Man
var _team: Array[Man] = []
var _keeper: Man
var _cup: Trophy
var _lap := Curve2D.new()
var _confetti: GPUParticles3D
var _camera_shot: int = -1
var _words: PackedStringArray
var _kit: TeamData
var _card: CanvasLayer
var _flash: ColorRect
var _view: SubViewport
var _is_up: bool = false


## The champions are the team on this side, and man on its roster gets the cup first. Words
## go under the photo.
func begin(side: int, man: int, words: PackedStringArray) -> void:
	_kit = League.team(side)
	_words = words
	_hero = add_player(_kit, man, false)
	for spot: int in _kit.player_names.size():
		if spot != man and _team.size() < OTHERS:
			_team.append(add_player(_kit, spot, false))
	_keeper = add_goalie(side)
	_keeper.goalie.feel(1.0)
	_cup = Trophy.new()
	add_child(_cup)
	for i: int in 49:
		_lap.add_point(LAP * Vector2.from_angle(TAU * i / 48.0 + PI * 0.5))
	_make_confetti()
	_begin_lift()


## On to the photo, or out of it. False if there is nothing left to see.
func push() -> bool:
	if part == Part.PHOTO:
		return _clock < GUARD
	_begin_pose()
	_clock = POSE_TIME
	return true


func advance(dt: float) -> bool:
	_clock += dt
	match part:
		Part.LIFT:
			_lift()
			if _clock >= LIFT_TIME:
				_begin_lap()
		Part.LAP:
			_skate_lap()
			if _clock >= LAP_TIME:
				_begin_pose()
		Part.POSE:
			_pose()
			if _clock >= POSE_TIME:
				draw_men(dt)
				_place_cup()
				_take_photo()
		Part.PHOTO:
			_pose()
			if _flash != null:
				_flash.color.a = 1.0 - clampf(_clock / FLASH_TIME, 0.0, 1.0)
	draw_men(dt)
	_place_cup()
	return true


# ---- the lift ----

func _begin_lift() -> void:
	part = Part.LIFT
	_clock = 0.0
	_hero.jump(Vector2.ZERO, PI * 0.5)
	_hero.holds = 1.0
	for i: int in _team.size():
		var angle: float = lerpf(PI * 1.06, PI * 1.94, i / float(_team.size() - 1))
		var spot: Vector2 = Vector2.from_angle(angle) * (2.1 + 0.8 * (i % 2)) + Vector2(0.0, -0.2)
		# Turned to him, but not with their backs to the camera.
		_team[i].jump(spot, (Vector2(0.0, 2.2) - spot).angle())
		_team[i].holds = 1.0
	_keeper.jump(Vector2(2.9, -1.3), PI * 0.62)
	for man: Man in men:
		if man.skater != null:
			(man.skater as OfficialView).carries = 1.0


func _lift() -> void:
	var up: float = smoothstep(UP_AT, UP_AT + UP_TIME, _clock)
	_hold_cup(up)
	if up >= 0.6 and not _is_up:
		_is_up = true
		_confetti.emitting = true
		lifted.emit()
	for i: int in _team.size():
		_cheer(_team[i], i, smoothstep(UP_AT + 0.4 + 0.05 * i, UP_AT + 1.1 + 0.05 * i, _clock))
	var t: float = _clock / LIFT_TIME
	eye.fov = 40.0
	eye.look_at_from_position(Vector3(lerpf(-1.8, 1.4, t), lerpf(1.0, 1.35, t), lerpf(4.4, 6.2, smoothstep(0.2, 0.7, t))), Vector3(0.0, lerpf(1.35, 1.6, up), 0.0))


## In front of his belt at 0, over his head at 1. His arms decide where it really is.
func _hold_cup(up: float) -> void:
	var bob: float = sin(_clock * 7.0) * 0.03 * up
	for h: int in 2:
		var side: float = -1.0 if h == 0 else 1.0
		var low := Vector3(side * 0.17, 0.84, -0.42)
		var chest := Vector3(side * 0.17, 1.42, -0.44)
		var high := Vector3(side * 0.17, 2.06 + bob, -0.14)
		_hero.hands[h] = low.lerp(chest, up).lerp(chest.lerp(high, up), up)
		_hero.palms[h] = Vector3(-side * 0.35, 1.0, 0.0).normalized()
	(_hero.skater as OfficialView).lifts = up


func _place_cup() -> void:
	var view := _hero.skater as OfficialView
	var middle: Vector3 = (view.hand_at(0) + view.hand_at(1)) * 0.5
	_cup.global_transform = Transform3D(_hero.place().basis, middle + Vector3.UP * 0.045).scaled_local(Vector3.ONE * SIZE)


## Both arms up, or one of them, pumping. Everybody a little different.
func _cheer(man: Man, i: int, much: float) -> void:
	var beat: float = sin(_clock * (7.0 + i % 3) + i * 1.9)
	for h: int in 2:
		var side: float = -1.0 if h == 0 else 1.0
		var rest := Vector3(side * 0.34, 1.02, -0.22)
		var up := Vector3(side * (0.36 + 0.05 * (i % 3)), 1.96 + 0.10 * beat * (side if i % 2 == 0 else 1.0), -0.16)
		if i % 4 == 3 and h == 0:
			up = Vector3(side * 0.36, 1.25, -0.34)
		man.hands[h] = rest.lerp(up, much)
		man.palms[h] = Vector3(0.0, 0.1, -1.0)


# ---- the lap ----

func _begin_lap() -> void:
	part = Part.LAP
	_clock = 0.0
	_camera_shot = -1
	for man: Man in men:
		man.jump(man.pos, man.facing)
	for man: Man in men:
		if man.skater != null:
			(man.skater as OfficialView).carries = 0.0
	lap_began.emit()


func _skate_lap() -> void:
	var far: float = 12.0 + _clock * LAP_SPEED
	_on_lap(_hero, far, 0.0)
	_hold_cup(1.0)
	for i: int in _team.size():
		var row: int = i / 2
		var side: float = -1.0 if i % 2 == 0 else 1.0
		_on_lap(_team[i], far - 2.0 - row * 1.9 - (i % 2) * 0.5, side * (0.95 + 0.25 * (row % 2)))
		_cheer(_team[i], i, 1.0)
	_on_lap(_keeper, far - 11.5, 0.8)
	var ahead: Vector2 = _spot_on_lap(far + 4.4, -0.9)
	var me := Vector3(_hero.pos.x, 1.45, _hero.pos.y)
	if _clock < LAP_TIME * 0.5:
		eye.fov = 48.0
		eye.look_at_from_position(Vector3(ahead.x, 1.15, ahead.y), me - Vector3(0, 0.05, 0))
	else:
		# From a camera by the boards that they all skate past.
		var there: Vector2 = _spot_on_lap(12.0 + LAP_TIME * 0.78 * LAP_SPEED, 3.6)
		eye.fov = 42.0
		eye.look_at_from_position(Vector3(there.x, 1.3, there.y), me)


func _spot_on_lap(far: float, aside: float) -> Vector2:
	var at: float = fposmod(far, _lap.get_baked_length())
	return _lap.sample_baked(at) + along(_lap, at).orthogonal() * aside


func _on_lap(man: Man, far: float, aside: float) -> void:
	man.pos = _spot_on_lap(far, aside)
	man.facing = along(_lap, fposmod(far, _lap.get_baked_length())).angle()


# ---- the photo ----

func _begin_pose() -> void:
	part = Part.POSE
	_clock = 0.0
	_hero.jump(Vector2(0.0, -0.35), PI * 0.5)
	(_hero.skater as OfficialView).carries = 1.0
	var standing: int = _team.size() - KNEELING
	for i: int in _team.size():
		var man: Man = _team[i]
		var view := man.skater as OfficialView
		if i < KNEELING:
			var side: float = -1.0 if i < KNEELING / 2 else 1.0
			man.jump(Vector2(side * (0.62 + 0.82 * (i % 2)), 0.55), PI * 0.5 + side * 0.12)
			view.kneels = true
			view.crouch = 1.0
			continue
		var k: int = i - KNEELING
		var x: float = lerpf(-2.3, 2.3, k / float(maxi(standing - 1, 1)))
		# The one in the middle looks over the shoulder of the man with the cup.
		if absf(x) < 0.5:
			x = 0.62
		man.jump(Vector2(x, -0.85), PI * 0.5 + x * 0.10)
		view.carries = 1.0
	_keeper.jump(Vector2(3.05, -0.35), PI * 0.5 + 0.25)
	_confetti.emitting = true


func _pose() -> void:
	for h: int in 2:
		var side: float = -1.0 if h == 0 else 1.0
		_hero.hands[h] = Vector3(side * 0.17, 1.98, -0.16)
		_hero.palms[h] = Vector3(-side * 0.35, 1.0, 0.0).normalized()
	(_hero.skater as OfficialView).lifts = 1.0
	for i: int in _team.size():
		var man: Man = _team[i]
		for h: int in 2:
			var side: float = -1.0 if h == 0 else 1.0
			if i < KNEELING:
				# One hand on his knee, and the outer one up.
				var outer: bool = (side < 0.0) == (man.pos.x > 0.0)
				man.hands[h] = Vector3(side * 0.40, 1.42, -0.18) if outer and i % 2 == 1 else Vector3(side * 0.20, 0.62, -0.40)
				man.palms[h] = Vector3(0.0, 0.1, -1.0) if outer and i % 2 == 1 else Vector3.DOWN
			else:
				man.hands[h] = Vector3(side * 0.42, 1.92, -0.12) if i % 2 == h else Vector3(side * 0.62, 1.40, -0.02)
				man.palms[h] = Vector3(0.0, 0.1, -1.0) if i % 2 == h else Vector3.DOWN
	eye.fov = 30.0
	eye.look_at_from_position(Vector3(0.25, 1.35, 7.6), Vector3(0.25, 1.40, 0.0))


## Taken by a camera of its own, so nothing on the screen gets into it.
func _take_photo() -> void:
	part = Part.PHOTO
	_clock = 0.0
	_view = SubViewport.new()
	_view.size = PHOTO_SIZE
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_view)
	var lens := Camera3D.new()
	_view.add_child(lens)
	lens.fov = eye.fov
	lens.global_transform = eye.global_transform
	lens.current = true
	_show_card()
	photo_taken.emit()


func _show_card() -> void:
	_card = CanvasLayer.new()
	_card.layer = 4
	add_child(_card)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(root)
	UiKit.cover(root, Color(UiKit.DARK, 0.86)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stage: Control = UiKit.stage(root)
	var frame := Control.new()
	frame.position = FRAME.position
	frame.size = FRAME.size
	frame.pivot_offset = FRAME.size * 0.5
	frame.rotation_degrees = TILT
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(frame)
	UiKit.plate(frame, Rect2(Vector2(14, 18), FRAME.size), Color(0, 0, 0, 0.45), 0.0)
	UiKit.plate(frame, Rect2(Vector2.ZERO, FRAME.size), Color(0.97, 0.96, 0.93), 0.0)
	var wide: float = FRAME.size.x - EDGE * 2.0
	var tall: float = wide * PHOTO_SIZE.y / PHOTO_SIZE.x * 0.9
	var picture: TextureRect = UiKit.picture(frame, _view.get_texture(), Rect2(EDGE, EDGE, wide, tall))
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.clip_contents = true
	var y: float = EDGE + tall + 4.0
	UiKit.shrink(UiKit.placed(frame, _words[0], 62, Rect2(EDGE, y, wide, 70), UiKit.INK, UiKit.HEAVY), wide, 62)
	if _words.size() > 1:
		UiKit.shrink(UiKit.placed(frame, _words[1], 34, Rect2(EDGE, y + 64, wide, 42), Color(0.35, 0.35, 0.38)), wide, 34)
	_flash = UiKit.cover(root, Color.WHITE)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _make_confetti() -> void:
	_confetti = GPUParticles3D.new()
	_confetti.amount = CONFETTI
	_confetti.lifetime = 7.0
	_confetti.emitting = false
	_confetti.visibility_aabb = AABB(Vector3(-20, -12, -25), Vector3(40, 24, 50))
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(11.0, 1.5, 18.0)
	way.direction = Vector3.DOWN
	way.spread = 40.0
	way.initial_velocity_min = 0.3
	way.initial_velocity_max = 1.2
	way.gravity = Vector3(0, -0.6, 0)
	way.damping_min = 0.1
	way.damping_max = 0.4
	way.angle_min = -180.0
	way.angle_max = 180.0
	way.angular_velocity_min = -260.0
	way.angular_velocity_max = 260.0
	var colours := Gradient.new()
	colours.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colours.offsets = PackedFloat32Array([0.0, 0.35, 0.65, 0.85])
	colours.colors = PackedColorArray([_kit.brand_colour, _kit.trim_colour, Color.WHITE, Trophy.GOLD])
	var ramp := GradientTexture1D.new()
	ramp.gradient = colours
	way.color_initial_ramp = ramp
	_confetti.process_material = way
	var paper := QuadMesh.new()
	paper.size = Vector2(0.07, 0.045)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.roughness = 0.6
	paper.material = paint
	_confetti.draw_pass_1 = paper
	_confetti.position = Vector3(0, 9.0, 0)
	add_child(_confetti)
