class_name SkaterView
extends Node3D
## Draws one skater: a rigged model in full gear, posed by code from the sim
## state. Skating comes from SkaterGait, moves from SkaterMoves, and this puts
## them together and bends the body to fit. Never changes the sim.
## Everything here is worked out for a right-handed shot. A lefty is a mirror image:
## he gets the world the wrong way round, and his parent turns the picture back.
## Local axes: -z is forward, +x is the skater's right, y = 0 is the ice.

## The furthest the whole body leans into a turn, a push or a stop.
const MAX_TILT: float = 0.50
## Lean per g of acceleration. Less than real, or he would lie down in turns.
const TILT_PER_G: float = 0.165
## How the stick is held.
const SHAFT_LENGTH: float = 1.42
## Shoulder to the middle of a closed glove, just short of a locked elbow.
const ARM_REACH: float = 0.60
## Where the top hand goes when the stick is longer than the gap.
const SPARE_WAY := Vector3(-0.42, -0.28, 0.86)
## With his body in the way the hands may come this close together, in metres.
const HANDS_CLOSEST: float = 0.24
## Shoulders turned towards the stick, so the lower hand gets down the shaft.
const TURNED_IN: float = 0.35
const TURNS: int = 5
const LEG_REACH: float = 0.872
const BLADE_HALF: float = 0.15
## The puck sits against the front of the blade, not inside it.
const BLADE_BACK: float = 0.075
const SKATE_HEIGHT: float = 0.15
## The moment in both falls where he starts to get up, and how long he takes to
## get there from any other way of lying.
const RISE_FROM: float = 0.80
const RISE_BLEND: float = 0.32
## Guard: one hand on his sweater, the other ready.
const FIST_L := Vector3(-0.06, 0.16, -0.46)
const FIST_R := Vector3(0.27, 0.12, -0.16)
## How long a hit waits for the sim to say that he is down.
const LAUNCH_WAIT: float = 0.3
## How hard the last punch throws him, like a hit.
const KNOCKOUT: float = 15.0
## And his helmet: along the ice, and up.
const HELMET_KNOCKOUT := Vector2(3.2, 4.6)
## Nearer to the goal camera than this he would only be in the way.
const TOO_CLOSE: float = 3.0
const CHEERS: Array[StringName] = [&"cheer_sky", &"cheer_pump", &"cheer_wide"]
## Punches: clip, and the seconds in it where it starts, lands and is back.
const SWINGS: Array[Array] = [
	["punching_hook", 0.12, 0.39, 0.92], ["combo_punch", 0.16, 0.38, 0.55], ["combo_punch", 1.05, 1.25, 1.47],
	["uppercut", 0.28, 0.51, 0.78], ["combo_punch", 2.16, 2.38, 2.62]]
const HURTS: Array[Array] = [["head_hit", 0.12], ["big_hit_to_head", 0.12]]
## Seconds a punch to the head shows.
const HURT_TIME: float = 0.62
## Falls: the captured pieces from standing to standing, each a clip and from when to when.
## With a push from behind, from in front, and towards his left.
const FALLS_AHEAD: Array[Array] = [
	[["soccer_tackle", 0.65, 1.65], ["soccer_tackle", 1.65, 2.65]],
	[["fall_flat", 0.35, 1.15], ["soccer_tackle", 1.60, 2.65]],
	[["tripping", 0.90, 1.60], ["soccer_tackle", 1.60, 2.65]],
	[["soccer_trip", 0.10, 1.10], ["soccer_tackle", 1.80, 2.65]]]
const FALLS_BACK: Array[Array] = [
	[["falling_down", 0.30, 1.15], ["getting_up_from_back", 4.45, 5.40]],
	[["stumble_backwards", 0.55, 1.65], ["getting_up_from_back", 4.45, 5.40]],
	[["slipping", 0.60, 1.55], ["getting_up_from_back", 4.45, 5.40]],
	[["sweep_fall", 0.78, 1.85], ["getting_up_from_back", 4.45, 5.40]],
	[["knocked_down", 0.55, 1.45], ["getting_up_from_back", 4.45, 5.40]]]
## Only for the hardest ones he does not lie limp after.
const FLUNG: Array = [["flying_back_death", 0.05, 1.20], ["getting_up_from_back", 4.45, 5.40]]
const FLUNG_FROM: float = 11.0
const FALL_LEFT: Array = [["hit_to_side_of_body", 0.40, 1.80], ["getting_up_from_back", 4.45, 5.40]]
## Hurt: he lies limp this long, then rolls about until somebody fetches him.
const WRITHES_AFTER: float = 1.1
## What the upper half does when he is hit but stays up: from behind, from in front, from the side.
const JOLTS: Array[Array] = [["hit_to_body", 0.16], ["head_hit", 0.12], ["big_hit_to_head", 0.12]]
const JOLT_TIME: float = 0.75
## The cellies that are one captured dance: which, and from when.
const DANCES: Dictionary[int, Array] = {
	Celly.Kind.CHICKEN: ["chicken_dance", 0.0], Celly.Kind.YMCA: ["ymca_dance", 0.0], Celly.Kind.MACARENA: ["macarena_dance", 0.0],
	Celly.Kind.SILLY: ["silly_dancing", 0.0], Celly.Kind.ROBOT: ["robot_hip_hop_dance", 1.0], Celly.Kind.MOONWALK: ["moonwalk", 0.0],
	Celly.Kind.FLEX: ["taunt", 0.0]}
## How quickly the drawn body, stick and reach catch up with the sim, per second.
const BODY_EASE: float = 20.0
const STICK_EASE: float = 26.0
const TIP_EASE: float = 30.0
const ROUND_EASE: float = 80.0
## However far behind they are, they never swing faster than this, in radians per second.
const BODY_FASTEST: float = 12.5
const STICK_FASTEST: float = 19.0
## And the blade never moves faster than this against the rest of him, in m/s.
const BLADE_FASTEST: float = 22.0
## In a shot, a pass or a check it goes this fast at most.
const SWING_FASTEST: float = 24.0
## In a big swing the blade comes down this much sooner than it comes round.
const DOWN_FIRST: float = 2.2
## How near another man's middle his stick may come, and from how far he minds it.
const STICK_CLEAR: float = 0.30
const STICK_MINDS: float = 2.0
const ASIDE_EASE: float = 16.0
## The blade stays this far inside the boards.
const BOARDS_CLEAR: float = 0.19
## Somebody this close in front of him and he stands up straighter, in metres.
const CROWDED: float = 1.45
## Seconds to pick up a stick he lost.
const PICK_UP: float = 0.3
## Which part of getting up he picks his stick up in.
const TAKES := Vector2(0.35, 0.75)
## The same in the middle of a deke, so the puck never leaves the blade.
const TIGHT_EASE: float = 70.0
## Where the shaft starts, seen from the blade, and which way the blade's neck points.
const BLADE_JOINT := Vector3(0, 0.135, 0.09)
const BLADE_NECK := Vector3(0, 0.7071, 0.7071)
const BEND_ON_ICE: float = 0.50
const BEND_IN_AIR: float = 0.10
## From the heel of the blade to the puck, in metres.
const PUCK_ON_BLADE: float = 0.30
## Seconds each move takes to take over from what he was doing. A shot is quick.
const BLENDS: Dictionary[StringName, float] = {&"wrist": 0.10, &"slap": 0.09, &"pass": 0.10, &"saucer": 0.10, &"hit": 0.12, &"stagger": 0.12}
## Out of a hundred: how often he goes over the boards in a wild flip.
const WILD: int = 18
## Radians a second he tips over the boards: on an ordinary hit, on the hardest, and in a flip.
const TIP_OVER: Vector3 = Vector3(2.2, 3.6, 8.5)
## How much of each bone goes along: the back, the neck and the head.
const UPPER: PackedFloat32Array = [0.0, 0.5, 0.8, 0.9, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
## Out of a hundred: how often a helmet comes off on the biggest hits, and on the
## others that put a man down.
const HELMET_SMASH: int = 60
const HELMET_DOWN: int = 20


## What a skater can see: enough to look at the puck and get ready for it.
class Scene:
	extends RefCounted
	var puck := Vector3.ZERO
	var puck_vel := Vector3.ZERO
	var carrier: int = PuckState.NOBODY
	## Lined up for a faceoff.
	var faceoff: bool = false
	var fight: Fight
	var rink: RinkSpec
	## Where everybody on the ice is, by skater.
	var bodies := PackedVector2Array()

	func see(skaters: Array[SkaterState]) -> void:
		bodies.resize(skaters.size())
		for i: int in skaters.size():
			bodies[i] = skaters[i].pos if skaters[i].place == SkaterState.Place.ICE else Vector2(1000.0, 0.0)


var _left: bool = false
## How far his top hand is moved so both arms reach the stick and it stays out of him.
var _round_him := Vector3.ZERO
var _dt: float = 0.0
## His stick after a big hit, where it lies until he is up again: shaft, blade.
var _lying: Array[Transform3D] = []
var _mirror: Node3D
var _over_before := SkaterState.new()
var _over_now := SkaterState.new()
var _over_scene := Scene.new()
## The one fall he does, for pictures of it.
var always: Array = []
## Set for one frame each time a skate digs in.
var stride_landed: bool = false
## While he carries it, the puck is drawn this far from where the sim has it.
var puck_sway := Vector3.ZERO

var _rig: PlayerRig
var _gait := SkaterGait.new()
var _pose := SkaterPose.new()
## Carries him from one move into the next.
var _glide := PoseGlide.new()
var _shaft: MeshInstance3D
var _blade: MeshInstance3D
var _marks: MeshInstance3D
var _glow: PowerGlow
var _marks_paint: ShaderMaterial
var _chest := Transform3D.IDENTITY
var _move: SkaterMoves.Move
var _move_time: float = 0.0
var _move_aim: float = 0.0
var _fall: SkaterMoves.Move
var _fall_time: float = 99.0
## The fall is turned this far, so he goes down the way he was hit.
var _fall_turn: float = 0.0
## Limp after the biggest hits, until it is time to get up.
var _doll: Ragdoll
## The hit that starts it: direction and force. It starts from the next pose drawn.
var _launch := Vector3.ZERO
var _launch_wait: float = 0.0
## The pose he is leaving, and how much of it is left.
var _old_pose: Array[Transform3D] = []
var _old_stick: Array[Transform3D] = []
var _old_left: float = 0.0
var _old_time: float = RISE_BLEND
var _over: bool = false
## How hard the hit was, from 0 for the lightest that makes him limp.
var _force: float = 0.0
var _kit: TeamData
var _man: int = -1
var _cheer: SkaterMoves.Move
const YOUR_RING := Color(0.02, 0.42, 0.95)
## Online: the skaters others are playing, by their place in the game. The same on every screen,
## except that your own is always blue.
const FRIEND_RINGS: Array[Color] = [Color(0.08, 0.62, 0.20), Color(0.56, 0.18, 0.90), Color(0.90, 0.10, 0.38), Color(0.62, 0.42, 0.05)]

var _cheer_time: float = 0.0
var _cheering: float = 0.0
## Smoothed so nothing snaps from one pose to the next.
var _effort: float = 0.0
var _tilt := Vector2.ZERO
var _world_tilt := Vector2.ZERO
var _cross: float = 0.0
var _crouch: float = 0.0
var _stop: float = 0.0
var _charge: float = 0.0
var _lunge: float = 0.0
## 1 while he gathers himself for a wrist shot or a pass.
var _load: float = 0.0
## How far his body is turned back for a slap shot. It leads the stick on the way down.
var _coil: float = 0.0
## 1 on the one hit in a few that sends him over the boards head over heels.
var _wild: bool = false
var _climbs: bool = false
## Getting up after lying limp.
var _rises: bool = false
## Seconds he has lain limp, and whether he was knocked out and feels nothing.
var _limp_for: float = 0.0
var _out_cold: bool = false
var _poke: float = 0.0
var _deked: float = 0.0
## How far the blade is turned over to pull the puck in with its toe. -1 to 1.
var _hook: float = 0.0
var _one_hand: float = 0.0
var _carry: float = 0.0
var _set: float = 0.0
## 1 with somebody right in front of him, so their heads do not end up in one place.
var _crowd: float = 0.0
var _gaze := Vector2.ZERO
## 1 with his gloves off and his fists up, and where each fist is, from the chest.
var _fists: float = 0.0
var _fist_l := FIST_L
var _fist_r := FIST_R
## Where his stick lies on the ice during a fight.
var _dropped: Array[Transform3D] = []
## He was just put somewhere, and this is the first picture of him there.
var _placed: bool = false
var _brace := Vector3.ZERO
var _nod := Vector3.ZERO
var _clock: float = 0.0
var _boxed: bool = false
## Captured movements, how much of them shows, and whether he must be nearly
## standing still for them.
var _clips := ClipPlayer.new()
var _clip_in: float = 0.0
## Whom he has his arm round, and what he holds a fist out to.
var _friend: SkaterView
var _bump_at := Vector3.INF
var _bump_goal := Vector3.ZERO
var _bumping: float = 0.0
var _clip_waits: bool = false
var _helmet: LooseHelmet
var _skates: LooseSkates
var _skates_lay: bool = false
## Punches thrown in this fight, the last one's clock, and seconds since he took one.
var _swings: int = 0
var _swing_clock: float = 0.0
var _hurt_for: float = 9.0
var _hurts: int = 0
var _was_hurt: float = 0.0
var _guard: float = 0.0
var _held: float = 0.0
## He is falling in a captured way, and is let go of it once he is up.
var _clip_falls: bool = false
## The jolt his upper half still feels.
var _jolt: Array = []
var _jolt_time: float = 0.0
## He had his stick in his hand in the pose he comes from.
var _old_held: bool = false
## Where he is drawn as facing, and his stick, and how far out the blade is.
var _drawn_at := Vector2(1000.0, 0.0)
var _drawn_facing: float = 0.0
var _drawn_stick: float = 0.0
var _drawn_tip := Vector3.ZERO
var _tip_settled: bool = false
var _tip_basis := Basis.IDENTITY
## The blade as the last pose had it, before anything pushed it aside.
var _swung := Vector3.INF
## How far other men and the boards push it aside, in the world. It gives bit by bit.
var _aside := Vector3.ZERO
## His stick, knocked away: where it was when it left his hands, and for how long it has flown.
var _stray: Array[Transform3D] = []
var _stray_time: float = 0.0
## 1 with nothing in his hands.
var _empty: float = 0.0
const STRAY_FLIGHT: float = 0.75
const STRAY_HEIGHT: float = 0.8
const STRAY_TURNS: float = 1.5
## Which way the toe pointed, seen along the shaft. Decides when the stick is upright.
var _toe_was := Vector3.FORWARD
## How far each elbow is lifted out of the way of his own belly.
var _elbows := Vector2.ZERO
var _rink: RinkSpec
## How far his hips come down so that both skates reach the ice.
var _dip: float = 0.0
## 1 while he skates backwards.
var _backwards: float = 0.0
var _punch_land: float = 0.2
var _grab_land: float = 0.24
var _tuning: SimTuning
var _trod: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _touched: Array[bool] = [false, false]


## The way to make one. Where he is drawn is his global_position.
static func stand_in(parent: Node3D) -> SkaterView:
	var view := SkaterView.new()
	view._mirror = Node3D.new()
	parent.add_child(view._mirror)
	view._mirror.add_child(view)
	return view


func _take_hand(left: bool) -> void:
	_left = left
	_mirror.scale = Vector3(-1.0 if left else 1.0, 1.0, 1.0)
	_rig.paint.set_shader_parameter("mirrored", 1.0 if left else 0.0)
	_helmet.set_mirrored(left)
	# Whatever he remembers is on the wrong side now.
	calm_down()
	_dropped.clear()
	_drawn_at = Vector2(1000.0, 0.0)
	_world_tilt = Vector2.ZERO


static func _turn_over(s: SkaterState, into: SkaterState) -> SkaterState:
	into.copy_from(s)
	into.pos.x = -s.pos.x
	into.vel.x = -s.vel.x
	into.facing = wrapf(PI - s.facing, -PI, PI)
	into.threat_angle = wrapf(PI - s.threat_angle, -PI, PI)
	into.stick_angle = -s.stick_angle
	into.stick_at.x = -s.stick_at.x
	into.stick_turn = wrapf(PI - s.stick_turn, -PI, PI)
	into.deke_side = -s.deke_side
	return into


## Spot is his place on the team's roster.
func build(kit: TeamData, spot: int, who: int, id: int = who) -> void:
	_kit = kit
	_man = spot
	_rig = PlayerRig.new(self, "res://assets/models/skater.glb", kit, spot, who)
	_clock = id * 1.7
	_gait.phase = id * 0.37

	var stick: Node3D = (load("res://assets/models/stick.glb") as PackedScene).instantiate() as Node3D
	_shaft = stick.get_node("Shaft") as MeshInstance3D
	_blade = stick.get_node("Blade") as MeshInstance3D
	for piece: MeshInstance3D in [_shaft, _blade]:
		piece.owner = null
		stick.remove_child(piece)
		add_child(piece)
		piece.material_override = Materials.painted(0.42)
	stick.free()
	_helmet = LooseHelmet.new()
	# Officials are nobody's mirror image, so they have no parent of their own.
	(_mirror if _mirror != null else get_parent()).add_child(_helmet)
	_helmet.build(_rig)

	var ground := PlaneMesh.new()
	ground.size = Vector2(1.9, 1.9)
	_marks_paint = ShaderMaterial.new()
	_marks_paint.shader = load("res://game/shaders/player_mark.gdshader") as Shader
	_marks = Materials.add(self, ground, _marks_paint, Vector3(0, 0.012, 0))
	_marks.layers = IceMirror.FLAT_LAYER
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks.visible = false


## Ring with a tip: this is you. Four dashes: a pass now would go here.
## The ring of whoever plays him: see ring_of. Clear if the computer does.
func show_marks(is_you: bool, is_target: bool, ring := Color.TRANSPARENT) -> void:
	var is_friend: bool = ring.a > 0.0 and not is_you
	_marks.visible = is_you or is_target or is_friend
	_marks_paint.set_shader_parameter("target", 0.0 if is_you or (is_friend and not is_target) else 1.0)
	_marks_paint.set_shader_parameter("you", ring if ring.a > 0.0 else YOUR_RING)


## Starts a move from SkaterMoves, aimed at a world direction.
func play(title: StringName, facing: float = 0.0, way := Vector2.ZERO) -> void:
	_move = SkaterMoves.get_move(title)
	_move_time = 0.0
	_glide.stir(BLENDS.get(title, 0.14))
	if _left:
		facing = PI - facing
		way.x = -way.x
	_move_aim = clampf(angle_difference(facing, way.angle()), -1.3, 1.3) if way.length() > 0.1 else 0.0


## Style picks which celebration. The other team hangs their heads.
func celebrate(happy: bool, style: int) -> void:
	_cheer = SkaterMoves.get_move(CHEERS[style % CHEERS.size()] if happy else &"bent" if style % 4 == 2 else &"slump")
	_cheer_time = 0.0
	if not happy and style % 4 != 2:
		var sad: String = "defeat" if style % 4 == 0 else "defeated" if style % 4 == 1 else "agony"
		_run([ClipPlayer.take(sad, 0.6, 0.0, 1.0, ClipPlayer.Stick.TOP, true)], true)


## The celebration he picked: Celly.Kind.
func perform(kind: int) -> void:
	_cheer = SkaterMoves.get_move(CHEERS[kind % CHEERS.size()])
	_cheer_time = 0.0
	var gone: ClipPlayer.Stick = ClipPlayer.Stick.GONE
	match kind:
		Celly.Kind.PUMP:
			_run([ClipPlayer.take("cheering"), ClipPlayer.take("victory", 0.0, 0.0, 1.0, ClipPlayer.Stick.TOP, true)])
		Celly.Kind.GUITAR:
			_run([ClipPlayer.take("guitar_playing", 0.0, 0.0, 1.0, ClipPlayer.Stick.GUITAR, true)])
		Celly.Kind.DANCE:
			_run([ClipPlayer.take("gangnam_style", 0.0, 0.0, 1.0, gone, true)])
		Celly.Kind.FLIP:
			_run([ClipPlayer.take("stylish_flip", 0.2, 1.75, 1.0, gone), ClipPlayer.take("victory", 1.2, 0.0, 1.0, gone, true)])
		Celly.Kind.SALUTE:
			_run([ClipPlayer.take("salute"), ClipPlayer.take("victory", 1.2, 0.0, 1.0, ClipPlayer.Stick.TOP, true)])
		_:
			var dance: Array = DANCES.get(kind, ["cheering", 0.0])
			_run([ClipPlayer.take(dance[0], dance[1], 0.0, 1.0, gone, true)])


## What the whole team does once they are all there: Celly.Together. Number is his place
## among the scorer's teammates, or -1 for the scorer himself.
func join_in(which: int, number: int, star: SkaterView) -> void:
	_cheer = SkaterMoves.get_move(CHEERS[(number + 1) % CHEERS.size()]) if which != Celly.Together.BENCH else null
	_cheer_time = 0.0
	_friend = null
	match which:
		Celly.Together.HUG:
			_pick_up()
			_run([ClipPlayer.take("joyful_jump", 0.0, 0.0, 1.0, ClipPlayer.Stick.TOP, true)])
			_friend = star
		Celly.Together.BENCH:
			_pick_up()
			_clips.stop()
			_soften(0.35)


## He has the stick in his hands again.
func _pick_up() -> void:
	if not _dropped.is_empty():
		_dropped.clear()
		_old_held = false


## He holds his arm out to somebody, here in the world, or INF for nobody. Eased.
func reach_out(at: Vector3) -> void:
	_bump_at = at


func _bump(dt: float) -> void:
	var on: bool = _bump_at.is_finite()
	_bumping = _ease(_bumping, 1.0 if on else 0.0, 7.0, dt)
	if on:
		_bump_goal = _bump_at
	if _bumping < 0.01:
		return
	var at: Vector3 = global_transform.affine_inverse() * _bump_goal
	var i: int = 0 if at.x < 0.0 else 1
	var bone: StringName = &"hand_L" if i == 0 else &"hand_R"
	_rig.pose_arm(i, _chest, Transform3D(_rig.pose_of(bone), _rig.place_of(bone).lerp(at, _bumping)), _bumping)


## His free arm round the scorer. The scorer keeps his own in the air.
func _hold_friend() -> void:
	if _friend == null or _friend == self or not _clips.playing():
		return
	var chest := Transform3D(_rig.pose_of(&"chest"), _rig.place_of(&"chest"))
	var at: Vector3 = global_transform.affine_inverse() * (_friend.global_transform * (_friend._rig.place_of(&"chest") + Vector3(0.0, 0.16, 0.10)))
	_rig.pose_arm(1, chest, Transform3D(_rig.pose_of(&"hand_R"), at), 1.0)


## A teammate scored: he goes wild once he has got there.
func mob(style: int) -> void:
	_cheer = SkaterMoves.get_move(CHEERS[style % CHEERS.size()])
	_cheer_time = 0.0
	var titles: Array[String] = ["rallying", "cheering", "excited", "victory"]
	_run([ClipPlayer.take(titles[style % titles.size()], 0.0, 0.0, 1.0, ClipPlayer.Stick.TOP, true)], true)


## Down on one knee while somebody is helped off.
func kneel() -> void:
	if _clips.playing() or _doll != null:
		return
	_run([ClipPlayer.take("kneeling_down", 0.9, 2.5), ClipPlayer.take("kneeling_down", 2.5, 2.7, 0.1, ClipPlayer.Stick.TOP, true)], true)


## Starts captured movements, if they are there. Waits: only once he has slowed down.
func _run(cuts: Array[ClipPlayer.Cut], waits: bool = false) -> void:
	if not _clips.start(cuts):
		return
	_clip_falls = false
	_clip_waits = waits
	if not waits:
		_soften(0.25)
		_clip_in = 1.0
		_cheer = null
	if _clips.cut.stick == ClipPlayer.Stick.GONE and _dropped.is_empty():
		_drop_stick()


## In a menu: this one, over and over.
func show_celly(kind: int) -> void:
	_dropped.clear()
	perform(kind)
	# There is no ice to throw it on.
	_dropped.clear()


## The change from the pose he is in now takes this long.
func _soften(seconds: float) -> void:
	_old_held = _dropped.is_empty()
	_old_pose = _rig.snapshot()
	_old_stick = [_shaft.transform, _blade.transform]
	_old_left = 1.0
	_old_time = seconds


## The last punch of a fight: off his feet and out cold, and his helmet goes flying.
func knock_out(push: Vector2) -> void:
	if _left:
		push.x = -push.x
	var go: Vector2 = push.normalized() * HELMET_KNOCKOUT.x
	_lose_helmet(Vector3(go.x, HELMET_KNOCKOUT.y, go.y))
	_wild = true
	_out_cold = true
	_move = null
	_launch = Vector3(push.x, 0.0, push.y).normalized() * KNOCKOUT
	_launch_wait = LAUNCH_WAIT


## His helmet came off and lies somewhere.
func is_bare() -> bool:
	return _helmet.out


## Knocked off his head, this fast.
func _lose_helmet(speed: Vector3) -> void:
	if _helmet.out:
		return
	var head := Transform3D(_rig.pose_of(&"head"), _rig.place_of(&"head"))
	_helmet.fly(transform * head, _rig, speed, Vector3(speed.z, 2.0, -speed.x) * 2.2)
	_rig.wear_helmet(false)


## Out of his skates. They stay where he was.
func leave_skates(at: Vector2, facing: float, push: Vector2) -> void:
	if _left:
		facing = PI - facing
		push.x = -push.x
		at.x = -at.x
	if _skates == null:
		_skates = LooseSkates.new()
		(_mirror if _mirror != null else get_parent()).add_child(_skates)
		_skates.build(_rig)
	_skates.stand(at, facing, push)
	_rig.paint.set_shader_parameter("bare_feet", 1.0)


func _skates_on() -> void:
	if _skates != null and _skates.out:
		_skates.put_back()
		_rig.paint.set_shader_parameter("bare_feet", 0.0)


func _helmet_on() -> void:
	if _helmet.out:
		_helmet.put_back()
		_rig.wear_helmet(true)


## Back to normal, for when everyone is placed somewhere.
func calm_down() -> void:
	_cheer = null
	_move = null
	_doll = null
	_launch = Vector3.ZERO
	_out_cold = false
	_fall = null
	_old_left = 0.0
	_clips.stop()
	_friend = null
	_bump_at = Vector3.INF
	_clip_in = 0.0
	_clip_falls = false
	_jolt = []
	_glide.forget()
	_climbs = false
	_lying.clear()
	_stray.clear()
	_empty = 0.0
	_placed = true
	if not _dropped.is_empty():
		# Thrown aside for a fight or a dance: he has it again, and his gloves.
		_bare_hands(false)
	_helmet_on()
	_skates_on()


## A replay shows him before it came off, so what lies on the ice waits until that is over.
func set_helmet_aside() -> void:
	_helmet.remember()
	_skates_lay = _skates != null and _skates.out


func bring_helmet_back() -> void:
	if _helmet.recall():
		_rig.wear_helmet(false)
	if _skates_lay:
		_skates_lay = false
		_skates.out = true
		_skates.visible = true
		_rig.paint.set_shader_parameter("bare_feet", 1.0)


## Which of the faces he has.
func face() -> int:
	return _rig.face


## Another man from the bench has this spot now.
func become(man: int) -> void:
	_man = man
	_rig.paint.set_shader_parameter("back_print", null)
	_rig.be(_kit.face_of(man, man * 5 + 2))
	KitPrint.put_on(_rig.paint, self, _kit, man)


func knocked(push: Vector2, facing: float, hit: SimEvent, down_time: float = 1.5) -> void:
	if _left:
		facing = PI - facing
		push.x = -push.x
	if hit.flattened() and _roll(hit) < (HELMET_SMASH if hit.detail == "smash" else HELMET_DOWN):
		var go: Vector2 = push.normalized() * (1.6 + 0.10 * hit.power)
		_lose_helmet(Vector3(go.x, 2.6 + 0.10 * hit.power, go.y))
	if hit.detail == "smash":
		_wild = _roll(hit) % 50 * 2 < WILD
		_move = null
		_launch = Vector3(push.x, 0.0, push.y).normalized() * hit.power
		_launch_wait = LAUNCH_WAIT
		return
	if not hit.flattened():
		play(&"stagger")
		var from: float = angle_difference(facing, push.angle())
		_jolt = JOLTS[0 if absf(from) < PI * 0.3 else 1 if absf(from) > PI * 0.7 else 2]
		_jolt_time = 0.0
		return
	_drop(angle_difference(facing, push.angle()), down_time, _roll(hit), hit.power)


## Down on the ice: a captured fall, or our own if there are none on this PC.
func _drop(way: float, down_time: float, roll: int, power: float) -> void:
	if _go_down(way, down_time, roll, power):
		return
	var forwards: bool = absf(way) < PI * 0.5
	_fall = SkaterMoves.get_move(&"fall_front" if forwards else &"fall_back")
	_fall_time = 0.0
	_move = null
	_fall_turn = -clampf(way if forwards else wrapf(way - PI, -PI, PI), -1.1, 1.1)


## A number from 0 to 99 that is the same for this hit in both games and in the replay.
static func _roll(hit: SimEvent) -> int:
	return posmod(hash(Vector3i(roundi(hit.pos.x * 20.0), roundi(hit.pos.z * 20.0), hit.other)), 100)


## A captured fall and the way back up, in the time the sim keeps him down.
func _go_down(way: float, down_time: float, roll: int, power: float = 0.0) -> bool:
	var forwards: bool = absf(way) < PI * 0.5
	var fall: Array = FALLS_AHEAD[roll % FALLS_AHEAD.size()] if forwards else FLUNG if power > FLUNG_FROM and roll % 2 == 0 else FALLS_BACK[roll % FALLS_BACK.size()]
	if not always.is_empty():
		fall = always
	var turn: float = -clampf(way if forwards else wrapf(way - PI, -PI, PI), -1.1, 1.1)
	if way < -PI * 0.3 and way > -PI * 0.7:
		fall = FALL_LEFT
		turn = -(way + PI * 0.5)
	var long: float = 0.0
	for piece: Array in fall:
		long += float(piece[2]) - float(piece[1])
	var cuts: Array[ClipPlayer.Cut] = []
	for piece: Array in fall:
		cuts.append(ClipPlayer.take(piece[0], piece[1], piece[2], long / down_time))
	if not _clips.start(cuts):
		return false
	cuts[0].turn = turn
	for i: int in range(1, cuts.size()):
		ClipPlayer.join(cuts[i - 1], cuts[i])
	_start_fall()
	_soften(0.16)
	return true


## Too hurt to get up: he rolls about on the ice, holding what hurts, head this way.
func _writhe(facing: float, head: float) -> void:
	var piece: ClipPlayer.Cut = ClipPlayer.take("writhing_in_pain", 0.0, 0.0, 1.0, ClipPlayer.Stick.GONE, true)
	if piece == null:
		return
	if _lying.is_empty():
		_lying = [transform * _shaft.transform, transform * _blade.transform]
	_soften(0.7)
	_old_held = false
	_clips.start([piece])
	piece.turn = -angle_difference(facing + PI * 0.5 + ClipPlayer.lies(piece.move, 0.0), head)
	_start_fall()
	_doll = null


func _start_fall() -> void:
	_rises = false
	_clip_waits = false
	_clip_falls = true
	_clip_in = 1.0
	_move = null
	_fall = null
	_jolt = []


## Starts whatever moves go with something that just happened.
static func act(e: SimEvent, sim: MatchSim, views: Array[SkaterView]) -> void:
	var way := Vector2(sim.puck.vel.x, sim.puck.vel.z)
	match e.type:
		SimEvent.SHOT:
			views[e.skater].play(&"wrist" if e.detail == "wrist" else &"slap", sim.skaters[e.skater].facing, way)
		SimEvent.PASS when e.skater >= 0:
			views[e.skater].play(&"saucer" if e.detail == "saucer" else &"pass", sim.skaters[e.skater].facing, way)
		SimEvent.FACEOFF_WON:
			views[e.skater].play(&"pass", sim.skaters[e.skater].facing, way)
		SimEvent.PASS_DONE:
			views[e.other].play(&"receive")
		SimEvent.CALL:
			views[e.skater].play(&"tap")
		SimEvent.STICK_FOUND when e.detail == "":
			views[e.skater].play(&"pick_up")
		SimEvent.STICK_LIFT:
			views[e.skater].play(&"lift")
		SimEvent.POKE:
			if e.detail == "slash":
				views[e.skater].play(&"slash")
		SimEvent.HIT:
			var victim: SkaterState = sim.skaters[e.other]
			views[e.skater].play(&"cross" if e.detail == "cross" else &"hit", sim.skaters[e.skater].facing, victim.pos - sim.skaters[e.skater].pos)
			views[e.other].knocked(victim.vel, victim.facing, e, maxf(victim.stun_left, 0.8))
			if e.detail == "smash" and _roll(e) < sim.config.chaos * sim.tuning.goofy_skates * 100.0:
				views[e.other].leave_skates(victim.pos, victim.facing, victim.vel)
		SimEvent.REF_HIT:
			var man: SkaterState = sim.skaters[e.skater]
			views[e.skater].knocked(man.vel, man.facing, SimEvent.new(SimEvent.HIT, e.tick, e.pos, -1, e.power, "down", e.team, e.skater), man.stun_left)
		SimEvent.FIGHT_OVER:
			views[e.skater].celebrate(true, 1)
			views[e.skater]._run([ClipPlayer.take("rallying", 0.0, 0.0, 1.0, ClipPlayer.Stick.GONE, true)])
			if e.detail != "knockout":
				views[e.other]._run([ClipPlayer.take("defeated", 0.6, 0.0, 1.0, ClipPlayer.Stick.GONE, true)])
			else:
				views[e.other].knock_out(sim.skaters[e.other].pos - sim.skaters[e.skater].pos)
		SimEvent.GOAL:
			for i: int in views.size():
				views[i].celebrate(sim.skaters[i].team == e.team, i + sim.score[0] + sim.score[1])
		SimEvent.CELLY:
			for i: int in views.size():
				if i == e.skater:
					views[i].perform(int(e.power))
				elif sim.skaters[i].team == e.team:
					views[i].mob(i + int(e.power))
		SimEvent.TOGETHER:
			var number: int = 0
			for i: int in views.size():
				if sim.skaters[i].team == e.team and sim.skaters[i].place == SkaterState.Place.ICE and not sim.skaters[i].down:
					views[i].join_in(int(e.power), -1 if i == e.skater else number, views[e.skater])
					number += int(i != e.skater)
		SimEvent.CARRY:
			for i: int in views.size():
				var s: SkaterState = sim.skaters[i]
				if i != e.skater and s.place == SkaterState.Place.ICE and not s.down:
					views[i].kneel()
		SimEvent.FACEOFF_SET, SimEvent.PUCK_RESET:
			for view: SkaterView in views:
				view.calm_down()


## Where the parts that must not slide or jump are, for tools/check_animation.gd.
func joints() -> Dictionary:
	var found: Dictionary = {"blade": global_transform * _blade.transform}
	for bone: String in ["foot_L", "foot_R", "hand_L", "hand_R", "head", "hips"]:
		found[bone] = global_transform * _rig.skeleton.get_bone_global_pose(_rig.skeleton.find_bone(bone))
	return found


## He is holding his stick with both hands: not celebrating, falling or fighting.
func both_hands() -> bool:
	return _shaft.visible and _empty < 0.01 and _dropped.is_empty() and _lying.is_empty() and _doll == null and _old_left == 0.0 \
		and _clip_in == 0.0 and _fists < 0.01 and _pose.free < 0.05


## The blade is one piece with the shaft. On the ice it may lie a little flatter than
## the shaft would have it, in the air it may not.
func _fit_blade() -> void:
	var up: Vector3 = _shaft.transform.basis.y.normalized()
	var turn: Basis = _blade.transform.basis.orthonormalized()
	var neck: Vector3 = turn * BLADE_NECK
	var bent: float = neck.angle_to(up)
	var most: float = lerpf(BEND_ON_ICE, BEND_IN_AIR, smoothstep(0.06, 0.30, _blade.position.y))
	if bent > most:
		var axis: Vector3 = neck.cross(up)
		axis = axis.normalized() if axis.length() > 0.001 else turn.x
		turn = Basis(axis, bent - most) * turn
	_blade.transform = Transform3D(turn, _shaft.position - turn * BLADE_JOINT)


## How far the blade is bent away from how it sits on the end of the shaft, in
## radians, and how far off the end it is, in metres.
func blade_off() -> Vector2:
	var up: Vector3 = _shaft.transform.basis.y.normalized()
	return Vector2((_blade.transform.basis * BLADE_NECK).normalized().angle_to(up), (_blade.transform * BLADE_JOINT).distance_to(_shaft.position))


## Where on the shaft a hand is, in metres from the blade, and how far the shaft
## is from the middle of that glove.
func hand_on_shaft(i: int) -> Vector2:
	var at: Vector3 = _rig.held_point(i) - _shaft.position
	var up: Vector3 = _shaft.transform.basis.y.normalized()
	return Vector2(at.dot(up), (at - up * at.dot(up)).length())


## Cuts the ice where his skates went since the last frame.
func mark_ice(marks: IceMarks) -> void:
	for i: int in 2:
		var at: Vector3 = global_transform * (_pose.foot_l if i == 0 else _pose.foot_r)
		var now := Vector2(at.x, at.z)
		var touching: bool = at.y < 0.02 and _fall == null and _clip_in < 0.3
		if touching and _touched[i] and now.distance_to(_trod[i]) > 0.004:
			marks.cut(_trod[i], now, 0.30 + 0.25 * absf(_cross), 0.30 * _stop if _stop > 0.4 else 0.0)
		_trod[i] = now
		_touched[i] = touching


## What he is in the middle of, in words.
func doing() -> String:
	if _fall != null or _clip_falls and _clips.playing():
		return "falling"
	if _move != null:
		for title: StringName in [&"wrist", &"slap", &"pass", &"saucer", &"receive", &"lift", &"hit", &"cross", &"slash", &"stagger"]:
			if _move == SkaterMoves.get_move(title):
				return "%s at %.2f" % [title, _move_time]
	if _clip_in > 0.3 and _clips.playing():
		return "captured"
	return "celebrating" if _cheering > 0.0 else "stopping" if _stop > 0.3 else "skating"


func show_state(before: SkaterState, now: SkaterState, blend: float, t: SimTuning, dt: float, scene: Scene) -> void:
	if now.left != _left:
		_take_hand(now.left)
	if not _left:
		_draw(before, now, blend, t, dt, scene)
		return
	_over_scene.puck = Vector3(-scene.puck.x, scene.puck.y, scene.puck.z)
	_over_scene.puck_vel = Vector3(-scene.puck_vel.x, scene.puck_vel.y, scene.puck_vel.z)
	_over_scene.carrier = scene.carrier
	_over_scene.faceoff = scene.faceoff
	_over_scene.fight = scene.fight
	_over_scene.rink = scene.rink
	_over_scene.bodies = scene.bodies.duplicate()
	for i: int in scene.bodies.size():
		_over_scene.bodies[i].x = -scene.bodies[i].x
	_draw(_turn_over(before, _over_before), _turn_over(now, _over_now), blend, t, dt, _over_scene)
	puck_sway.x = -puck_sway.x


func _draw(before: SkaterState, now: SkaterState, blend: float, t: SimTuning, dt: float, scene: Scene) -> void:
	var at: Vector2 = before.pos.lerp(now.pos, blend)
	position = Vector3(at.x, 0, at.y)
	_grow(now, t)
	# Sim angle 0 is +x. A node facing -z has yaw 0.
	_turn_round(lerp_angle(before.facing, now.facing, blend), lerpf(before.stick_angle, now.stick_angle, blend), at, 1.0 if now.deke_left > 0.0 else 0.4 if scene.carrier == now.id else 0.0, dt)
	_clock += dt
	_dt = dt
	_tuning = t
	visible = now.place != SkaterState.Place.BENCH
	if now.man != _man and _man >= 0 and _kit != null:
		become(now.man)
	_helmet.step(dt, scene.rink)
	if _skates != null:
		_skates.step(dt)
	var boxed: bool = now.place == SkaterState.Place.BOX
	if boxed or _boxed:
		_boxed = boxed
		_shaft.visible = not boxed
		_blade.visible = not boxed
	if boxed:
		_fall = null
		_move = null
		_marks.visible = false
		BenchView.pose_seated(_rig, _clock, 0.0, 0.0)
		return
	if _clips.step(dt):
		_soften(0.2)
		if _clip_falls and now.hurt and now.down and (not _clips.playing() or not _clips.cut.loop):
			var head: Vector3 = transform.basis * (_rig.pose_of(&"hips") * Vector3.UP)
			_writhe(now.facing, Vector2(head.x, head.z).angle())
	_smooth(before, now, t, dt, scene)
	var stick: float = angle_difference(_drawn_facing, _drawn_stick)
	_skate(now, stick, t, dt)
	_work_stick(now, stick, t, scene, dt)
	_lay_moves(now, t, dt)
	_climb(now, scene)
	_put_up_fists(now, dt, scene)
	_glide.settle(_pose, dt)
	_calm_stick(now, dt, scene)
	_bend_body()
	_feel_jolt(dt)
	_bend_legs()
	_bend_arms()
	_trade_punches(now, dt, scene)
	_lay_clip(now, dt)
	_hold_friend()
	_bump(dt)
	if _clip_in > 0.0 and _clips.playing() and _clips.cut.stick != ClipPlayer.Stick.GONE and now.place == SkaterState.Place.ICE:
		_keep_in_rink(scene.rink)
	_go_limp(now, t, dt, scene)
	_leave_stick(now)
	_lose_stick(now, dt)
	_fit_blade()
	_rig.swing_cloth(dt)
	if scene.carrier == now.id and _deked > 0.01 and now.deke_kind != Dekes.Kind.TOE_DRAG:
		# In a quick move it sits right on the blade.
		var on_blade: Vector3 = transform * (_blade.transform * Vector3(0.0, 0.0, -PUCK_ON_BLADE)) - scene.puck
		puck_sway = puck_sway.lerp(Vector3(on_blade.x, 0.0, on_blade.z).limit_length(0.8), _deked)
	_marks.rotation.y = -rotation.y


## A giant swells up, and everybody with a powerup glows.
func _grow(now: SkaterState, t: SimTuning) -> void:
	scale = Vector3.ONE * Powers.size_of(now, t)
	if _glow == null:
		if now.power == Powers.Kind.NONE:
			return
		_glow = PowerGlow.new()
		add_child(_glow)
	_glow.show_power(now.power if now.place == SkaterState.Place.ICE else 0, now.power_left)


## Stands about on a menu, with no sim behind him. He faces -z of whatever holds him.
func stand_idle(idle: IdlePose, left: bool, dt: float) -> void:
	if left != _left:
		_take_hand(left)
	_dt = dt
	_tilt = Vector2.ZERO
	idle.step(dt)
	idle.write(_pose)
	_gaze = idle.gaze * Vector2(-1.0 if left else 1.0, 1.0)
	var changed: bool = _clips.step(dt)
	if changed:
		_soften(0.2)
	_bend_body()
	_bend_legs()
	_bend_arms()
	var gone: bool = _clips.playing() and _clips.cut.stick == ClipPlayer.Stick.GONE
	_shaft.visible = not gone
	_blade.visible = not gone
	if _clips.playing():
		_clips.lay(_rig, _shaft, _blade, 1.0)
	if _old_left > 0.0:
		_old_left = maxf(_old_left - dt / _old_time, 0.0)
		_rig.blend_from(_old_pose, smoothstep(0.0, 1.0, _old_left))
		if not gone:
			ClipPlayer.keep_in_hand(_rig, _shaft, _blade)
	_fit_blade()


## Another team, jersey or man, without building him again.
func dress(kit: TeamData, spot: int, who: int) -> void:
	_kit = kit
	_man = spot
	_rig.wear(kit, spot, self)
	_rig.be(who)


## The sim turns him and his stick at full rate from one tick to the next. A body has
## weight: what is drawn swings after it, a few hundredths of a second behind.
## Tight, 0 to 1, is how closely it has to follow.
func _turn_round(facing: float, stick: float, at: Vector2, tight: float, dt: float) -> void:
	if at.distance_to(_drawn_at) > 1.5:
		_drawn_facing = facing
		_drawn_stick = facing + stick
		_tip_settled = false
	_drawn_at = at
	_drawn_facing = _swing(_drawn_facing, facing, lerpf(BODY_EASE, TIGHT_EASE, tight), BODY_FASTEST, dt)
	_drawn_stick = _swing(_drawn_stick, facing + stick, lerpf(STICK_EASE, TIGHT_EASE, tight), STICK_FASTEST, dt)
	rotation.y = -_drawn_facing - PI * 0.5


static func _swing(from: float, to: float, ease: float, fastest: float, dt: float) -> float:
	var step: float = angle_difference(from, to) * (1.0 - exp(-ease * dt))
	return from + clampf(step, -fastest * dt, fastest * dt)


## His back and head give with a hit he stays up from. His stick goes along.
func _feel_jolt(dt: float) -> void:
	if _jolt.is_empty():
		return
	var move: Mocap = Mocap.take(_jolt[0])
	if move != null:
		var amount: float = smoothstep(0.0, 0.08, _jolt_time) * smoothstep(JOLT_TIME, 0.35, _jolt_time)
		_rig.play_clip(move, float(_jolt[1]) + _jolt_time, amount, 0.0, 0.0, UPPER)
		_chest = Transform3D(_rig.pose_of(&"chest"), _rig.place_of(&"chest"))
	_jolt_time += dt
	if _jolt_time >= JOLT_TIME:
		_jolt = []


func _lay_clip(now: SkaterState, dt: float) -> void:
	var want: float = 1.0 if _clips.playing() else 0.0
	if _clip_falls and _clips.playing() and not now.down:
		# On his feet again: straight back to skating.
		_clip_in = move_toward(_clip_in, 0.0, dt * 4.0)
		if _clip_in == 0.0:
			_clips.stop()
	elif _clip_waits:
		want *= 0.0 if now.down else smoothstep(3.2, 1.4, now.vel.length())
		_clip_in = move_toward(_clip_in, want, dt * 5.0)
	else:
		_clip_in = want
	_clips.unwind()
	_clips.lay(_rig, _shaft, _blade, smoothstep(0.0, 1.0, _clip_in))


## The captured fight, timed by what the sim says he is doing.
func _trade_punches(now: SkaterState, dt: float, scene: Scene) -> void:
	var side: int = scene.fight.side_of(now.id) if scene.fight != null and scene.fight.stage == Fight.Stage.FIGHT else -1
	var stance: Mocap = Mocap.take("fighting_idle")
	if side < 0 or stance == null:
		_guard = 0.0
		_held = 0.0
		_hurt_for = 9.0
		return
	var m: Fight.Man = scene.fight.men[side]
	_rig.play_clip(stance, fmod(_clock, stance.length()), _fists)
	_held = _ease(_held, 1.0 if m.held_left > 0.0 else 0.0, 14.0, dt)
	if _held > 0.01:
		# Bent double with his sweater over his head.
		_overlay("hit_to_body", 0.50 + 0.06 * sin(_clock * 13.0), _held)
	if m.hurt_left > _was_hurt + 0.05:
		_hurt_for = 0.0
		_hurts += 1
	_was_hurt = m.hurt_left
	if _hurt_for < HURT_TIME:
		var hurt: Array = HURTS[(_hurts + side) % HURTS.size()]
		_overlay(hurt[0], float(hurt[1]) + _hurt_for, smoothstep(0.0, 0.05, _hurt_for) * smoothstep(HURT_TIME, 0.3, _hurt_for))
		_hurt_for += dt
	_guard = _ease(_guard, 1.0 if m.act == Fight.Act.BLOCK else 0.0, 20.0, dt)
	if _guard > 0.01:
		_overlay("center_block", 0.24 + 0.025 * sin(_clock * 7.0), _guard)
	if m.act == Fight.Act.PUNCH or m.act == Fight.Act.GRAB:
		if m.act == Fight.Act.PUNCH and m.clock < _swing_clock:
			_swings += 1
		_swing_clock = m.clock
		var punch: bool = m.act == Fight.Act.PUNCH
		var swing: Array = SWINGS[(_swings + side * 2) % SWINGS.size()] if punch else ["grab_and_slam", 1.12, 1.48, 1.68]
		var land: float = _punch_land if punch else _grab_land
		var at: float = remap(m.clock, 0.0, land, swing[1], swing[2]) if m.clock < land else remap(m.clock, land, m.length, swing[2], swing[3])
		_overlay(swing[0], at, smoothstep(0.0, 0.06, m.clock) * smoothstep(m.length, m.length - 0.12, m.clock))
	else:
		_swing_clock = 9.0


func _overlay(title: String, time: float, amount: float) -> void:
	var move: Mocap = Mocap.take(title)
	if move != null:
		_rig.play_clip(move, time, amount * _fists)


## Hangs over the ordinary pose for as long as he is out cold.
func _go_limp(now: SkaterState, t: SimTuning, dt: float, scene: Scene) -> void:
	if now.place == SkaterState.Place.OVER and _doll == null:
		# On his feet again: up onto the boards and back down on the ice.
		position.y = SkaterMoves.at_height(scene.rink.boards_distance(now.pos))
	if _launch != Vector3.ZERO and now.down:
		_force = clampf(inverse_lerp(t.smash_force, t.smash_force * 1.5, _launch.length()), 0.0, 1.0)
		var speed := Vector3(now.vel.x, 0.0, now.vel.y)
		_clips.stop()
		_clip_in = 0.0
		_doll = Ragdoll.new(_rig, transform, _shaft.transform, _blade.transform, speed, _launch.normalized(), _launch.length())
		_over = false
		_limp_for = 0.0
		_launch = Vector3.ZERO
	elif _launch != Vector3.ZERO:
		# Online he may be on his feet for another moment when the news of the hit gets here.
		_launch_wait -= dt
		if _launch_wait <= 0.0:
			_launch = Vector3.ZERO
	if _doll != null:
		var over: bool = now.place == SkaterState.Place.OVER
		if over and not _over:
			var out: Vector2 = scene.rink.boards_normal(now.pos)
			_doll.throw_over(Vector3(out.x, 0.0, out.y), t.over_flight, scene.rink.board_height,
				TIP_OVER.z if _wild else lerpf(TIP_OVER.x, TIP_OVER.y, _force))
		_over = over
		_doll.step(minf(dt, 0.1), Vector2(position.x, position.z), scene.rink, over)
		_doll.show(transform, _shaft, _blade)
		if not now.down or now.stun_left < t.down_time - RISE_FROM and not now.hurt:
			_get_up(now)
		elif now.hurt and not _out_cold and not over:
			_limp_for += dt
			if _limp_for > WRITHES_AFTER:
				_writhe(now.facing, _doll.lies().angle())
	elif _old_left > 0.0:
		_old_left = maxf(_old_left - dt / _old_time, 0.0)
		var amount: float = smoothstep(0.0, 1.0, _old_left)
		_rig.blend_from(_old_pose, amount)
		_shaft.transform = _shaft.transform.interpolate_with(_old_stick[0], amount)
		_blade.transform = _blade.transform.interpolate_with(_old_stick[1], amount)
		if _old_held and _dropped.is_empty():
			ClipPlayer.keep_in_hand(_rig, _shaft, _blade)


## Knocked out of his hands, it stays on the ice until he is on his feet.
func _leave_stick(now: SkaterState) -> void:
	if _lying.is_empty():
		return
	_shaft.transform = transform.affine_inverse() * _lying[0]
	_blade.transform = transform.affine_inverse() * _lying[1]
	if _rises and _clips.playing() and now.place == SkaterState.Place.ICE:
		# He takes it with him as he comes up off his knee.
		var c: ClipPlayer.Cut = _clips.cut
		var taken: float = smoothstep(TAKES.x, TAKES.y, inverse_lerp(c.from, c.to, _clips.time))
		if taken > 0.0:
			var lay: Array[Transform3D] = [_shaft.transform, _blade.transform]
			ClipPlayer.in_top_hand(_rig, _shaft, _blade)
			_shaft.transform = lay[0].interpolate_with(_shaft.transform, taken)
			_blade.transform = lay[1].interpolate_with(_blade.transform, taken)
	# Over the boards he needs both hands, so it waits for him on the ice.
	if not now.down and now.place != SkaterState.Place.OVER or _doll != null:
		_lying.clear()
		if _doll == null:
			_soften(PICK_UP)
			_old_held = false


## It flies off, lands and lies there until he has one again.
func _lose_stick(now: SkaterState, dt: float) -> void:
	_empty = _ease(_empty, 1.0 if now.stickless else 0.0, 9.0, dt)
	var placed: bool = _placed
	_placed = false
	if not now.stickless:
		if not _stray.is_empty():
			_stray.clear()
			if now.pos.distance_to(now.stick_at) < 2.0 and _doll == null:
				_soften(PICK_UP)
				_old_held = false
		return
	_lying.clear()
	if _stray.is_empty():
		_stray = [transform * _shaft.transform]
		# Put somewhere without one: it has been lying there for a while.
		_stray_time = STRAY_FLIGHT if placed else 0.0
		_empty = 1.0 if placed else _empty
	_stray_time += dt
	var u: float = clampf(_stray_time / STRAY_FLIGHT, 0.0, 1.0)
	var along := Vector3(cos(now.stick_turn), 0.0, sin(now.stick_turn))
	var turn := Basis(along.cross(Vector3.UP), along, Vector3.UP)
	var rest := Vector3(now.stick_at.x, 0.03, now.stick_at.y) - along * SHAFT_LENGTH * 0.5
	var held: Basis = _stray[0].basis.orthonormalized()
	held.z = held.x.cross(held.y)
	var spun: Basis = held.slerp(turn.orthonormalized(), smoothstep(0.0, 1.0, u)).rotated(Vector3.UP, TAU * STRAY_TURNS * (1.0 - u) * u)
	var at: Vector3 = _stray[0].origin.lerp(rest, u) + Vector3.UP * STRAY_HEIGHT * 4.0 * u * (1.0 - u)
	var back: Transform3D = transform.affine_inverse()
	_shaft.transform = back * Transform3D(spun.scaled_local(Vector3(1, SHAFT_LENGTH, 1)), at)
	# The blade lies on its side.
	var toe: Vector3 = spun.x
	var face: Vector3 = toe.cross(spun.y).normalized()
	_blade.transform = back * Transform3D(Basis(face, face.cross(toe), -toe), at)


## With nothing in his hands he pumps his arms.
func _swing_arms() -> void:
	var pump: float = sin(_gait.phase * TAU + 0.5) * clampf(_effort, 0.0, 1.0)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var hand := Vector3(side * 0.34, -0.40 + 0.05 * absf(pump), -0.18 - 0.26 * pump * side)
		var bone: StringName = &"hand_L" if i == 0 else &"hand_R"
		var at: Vector3 = _rig.place_of(bone).lerp(_chest.origin + hand.rotated(Vector3.UP, _pose.chest.y * 0.6), _empty)
		_rig.pose_arm(i, _chest, Transform3D(_rig.pose_of(bone), at), _empty)


## From wherever he came to rest into the second half of the ordinary fall.
func _get_up(now: SkaterState) -> void:
	# Out of a big hit the stick was not in his hand.
	_old_held = false
	_old_pose = _rig.snapshot()
	_old_stick = [_shaft.transform, _blade.transform]
	_old_left = 1.0
	_old_time = RISE_BLEND
	if now.down:
		var up: bool = _doll.face_up()
		var piece: ClipPlayer.Cut = ClipPlayer.take("getting_up_from_back", 4.45, 5.40, 1.45) if up else ClipPlayer.take("soccer_tackle", 1.70, 2.65, 1.25)
		if _clips.start([piece]):
			piece.stick = ClipPlayer.Stick.GONE
			_lying = [transform * _shaft.transform, transform * _blade.transform]
			piece.unwinds = -angle_difference(now.facing + (PI if up else 0.0), _doll.lies().angle())
			piece.turn = piece.unwinds
			_start_fall()
			_rises = true
			_doll = null
			return
		_fall = SkaterMoves.get_move(&"fall_back" if up else &"fall_front")
		_fall_time = RISE_FROM
		# Flat on his back his head points behind him, on his face it points ahead.
		var head: float = _doll.lies().angle()
		_fall_turn = -angle_difference(now.facing + (PI if up else 0.0), head)
	_doll = null


func _smooth(before: SkaterState, now: SkaterState, t: SimTuning, dt: float, scene: Scene) -> void:
	var speed: float = now.vel.length()
	var gain: Vector2 = (now.vel - before.vel) / MatchSim.DT
	var up: bool = now.stun_left == 0.0
	# Losing speed means coasting: he only strides while he is pushing. Hard turns are pushed too.
	var bend: float = Vector2(-now.vel.y, now.vel.x).normalized().dot(gain) if speed > 1.0 else 0.0
	var pushing: bool = up and not now.stopping and speed > 0.6 and (speed > before.vel.length() - 0.004 or absf(bend) > 9.0)
	_effort = move_toward(_effort, clampf(speed / 6.0, 0.55, 1.0) if pushing else 0.0, dt * (6.0 if pushing else 3.0))
	_cross = _ease(_cross, signf(bend) * smoothstep(8.0, 17.0, absf(bend)) if not now.backskating and up else 0.0, 7.0, dt)
	_crouch = _ease(_crouch, 1.0 if now.sprinting else 0.55 if speed > 2.0 else 0.15, 6.0, dt)
	_stop = _ease(_stop, 1.0 if now.stopping else 0.0, 13.0, dt)
	_lunge = _ease(_lunge, 1.0 if now.check_left > 0.0 else 0.0, 22.0, dt)
	_deked = _ease(_deked, 1.0 if now.deke_left > 0.0 else 0.0, 16.0, dt)
	_poke = _ease(_poke, 1.0 if now.poke_left > 0.0 else 0.0, 20.0 if now.poke_left > 0.0 else 9.0, dt)
	_set = _ease(_set, 1.0 if scene.faceoff and now.vel.length() < 1.2 else 0.0, 7.0, dt)
	_crowd = _ease(_crowd, _crowded(now, scene) if up else 0.0, 12.0, dt)
	# The body leans towards whatever pushes it: into turns, forward off the
	# mark, back against a stop.
	var lean: Vector2 = (gain / 9.8 * TILT_PER_G).limit_length(MAX_TILT) if up else Vector2.ZERO
	_world_tilt = _world_tilt.lerp(lean, 1.0 - exp(-8.0 * dt))
	_tilt = _world_tilt.rotated(rotation.y)
	if _tilt.y < 0.0:
		# He is bent forward already.
		_tilt.y *= 0.5

	_carry = _ease(_carry, 1.0 if scene.carrier == now.id else 0.0, 10.0, dt)
	var arriving: bool = now.one_timer_ready or scene.puck.distance_to(position) < 2.5
	_one_hand = _ease(_one_hand, 1.0 if now.sprinting and not arriving and up and speed > 5.0 else 0.0, 5.0, dt)

	var back: float = Shooting.slap_charge(now, t) if Shooting.is_slap(now, t) else 0.0
	var coil: float = back
	if now.one_timer_ready:
		# Up while the pass is coming, down again just as it gets here.
		var away: float = scene.puck.distance_to(position) / maxf(scene.puck_vel.length(), 1.0)
		back = 0.85 * smoothstep(0.02, 0.24, away)
		coil = 0.85 * smoothstep(0.08, 0.32, away)
	elif now.swing > 0.0:
		var down: float = clampf(now.swing / maxf(t.slap_swing_time, 0.01), 0.0, 1.0)
		coil = back * (1.0 - smoothstep(0.0, 0.7, down))
		back *= 1.0 - down * down
	_charge = _ease(_charge, sqrt(back), 13.0 if back > _charge else 42.0, dt)
	_coil = _ease(_coil, sqrt(coil), 11.0 if coil > _coil else 30.0, dt)
	var loads: bool = scene.carrier == now.id and back == 0.0 and (now.windup > 0.0 or now.pass_charge > 0.0 or now.saucer_charge > 0.0)
	_load = _ease(_load, 1.0 if loads else 0.0, 20.0 if loads else 14.0, dt)

	var to_puck: Vector3 = transform.affine_inverse() * scene.puck
	var look := Vector2(clampf(atan2(-to_puck.x, -to_puck.z), -1.15, 1.15),
		clampf(atan2(1.55 - to_puck.y, Vector2(to_puck.x, to_puck.z).length()), -0.1, 0.75))
	if scene.carrier == now.id:
		# Head up with the puck.
		look *= 0.3
	if _cheer != null or not up:
		look = Vector2.ZERO
	_gaze = _gaze.lerp(look, 1.0 - exp(-9.0 * dt))


## How little room there is in front of him, 0 to 1.
static func _crowded(now: SkaterState, scene: Scene) -> float:
	var most: float = 0.0
	for i: int in scene.bodies.size():
		var away: Vector2 = scene.bodies[i] - now.pos
		if i == now.id or away.length() > CROWDED:
			continue
		most = maxf(most, smoothstep(CROWDED, 1.0, away.length()) * smoothstep(0.1, 0.6, away.normalized().dot(now.facing_dir())))
	return most


## Legs, hips and the lean of the back.
func _skate(now: SkaterState, stick: float, t: SimTuning, dt: float) -> void:
	var travel: Vector2 = now.vel.rotated(rotation.y)
	_gait.move(transform, travel, _effort, _cross, _stop, now.backskating or (Dekes.spinning(now) and now.vel.dot(now.facing_dir()) < 0.0), maxf(_set, _crouch * 0.4), dt)
	stride_landed = _gait.landed
	_pose.foot_l = _gait.foot[0]
	_pose.foot_r = _gait.foot[1]
	_pose.skate_l = _gait.skate[0]
	_pose.skate_r = _gait.skate[1]
	var beat: float = _gait.phase * TAU
	var bob: float = 0.028 * cos(beat * 2.0 - 0.5) * _effort
	var breath: float = sin(_clock * 2.1) * 0.012 * (1.0 - _effort)
	_backwards = _ease(_backwards, 1.0 if now.backskating else 0.0, 10.0, dt)
	var back: float = _backwards
	var height: float = 0.95 - 0.13 * _crouch - 0.06 * _stop - 0.08 * _lunge - 0.13 * _set
	_pose.hip = Vector3(_gait.weight * 0.10, height + bob + breath, 0.05 + 0.08 * _crouch + 0.06 * _set - 0.06 * _stop)
	var hunch: float = 0.62 + 0.30 * _crouch + 0.18 * _lunge + 0.22 * _set - 0.18 * _stop - 0.22 * back
	hunch += 0.04 * sin(beat * 2.0 + 0.6) * _effort + breath
	hunch *= 1.0 - 0.65 * _crowd * (1.0 - _set)
	var roll: float = _gait.weight * -0.08
	_pose.pelvis = Vector3(hunch * 0.45, _gait.hips_yaw + _gait.weight * 0.14, roll)
	# Shoulders turn against the hips, and go with the stick.
	_pose.chest = Vector3(hunch, _gait.hips_yaw * 0.35 - _gait.weight * 0.16 - stick * 0.42 + TURNED_IN * (1.0 - _one_hand), -roll * 0.6)
	_pose.head = Vector3.ZERO
	var knees := Basis(Vector3.UP, _gait.hips_yaw)
	_pose.knee_l = knees * Vector3(-0.32 - 0.2 * _set, 0, -1)
	_pose.knee_r = knees * Vector3(0.32 + 0.2 * _set, 0, -1)


## Blade, hands, stickhandling, wind-up, poke and the arm swing of a sprint.
func _work_stick(now: SkaterState, stick: float, t: SimTuning, scene: Scene, dt: float) -> void:
	var swing := Basis(Vector3.UP, -stick)
	var tip: Vector3 = swing * Vector3(t.stick_side + BLADE_BACK * 0.4, 0.0, -Skating.reach_of(now, t) + BLADE_BACK)
	# Stickhandling: the blade crosses over the puck and pulls it back and forth.
	var quick: float = lerpf(2.3, 1.5, clampf(now.vel.length() / t.sprint_speed, 0.0, 1.0))
	var tap: float = sin(_clock * TAU * quick)
	var calm: float = _carry * (1.0 - _charge) * (0.0 if now.windup > 0.0 or now.pass_charge > 0.0 or now.saucer_charge > 0.0 or now.deke_left > 0.0 else 1.0)
	var across: Vector3 = swing * Vector3.RIGHT
	tip += across * tap * 0.12 * calm + Vector3.UP * 0.035 * absf(cos(_clock * TAU * quick)) * calm
	var sway: Vector3 = across * sin(_clock * TAU * quick - 0.75) * 0.07 * calm
	if scene.carrier == now.id:
		# By the boards or a net the puck is pulled in closer. The blade goes with it.
		var near: Vector3 = transform.affine_inverse() * scene.puck
		near = Vector3(near.x, tip.y, near.z)
		tip = tip.lerp(near, smoothstep(0.4, 0.65, tip.distance_to(near)))
	# When he turns, the blade stays where it was and then catches up.
	var old_tip: Vector3 = basis.inverse() * (_tip_basis * _drawn_tip)
	_drawn_tip = old_tip + ((tip - old_tip) * (1.0 - exp(-TIP_EASE * dt))).limit_length(BLADE_FASTEST * dt) if _tip_settled else tip
	_tip_basis = basis
	_tip_settled = true
	# The puck stays with the blade that is drawn, not the one the sim has.
	var real := Vector3(cos(now.facing + now.stick_angle), 0.0, sin(now.facing + now.stick_angle))
	real = real * Skating.reach_of(now, t) + real.cross(Vector3.UP) * t.stick_side
	var drawn: Vector3 = swing * Vector3(t.stick_side, 0.0, -Skating.reach_of(now, t))
	puck_sway = (basis * (drawn + _drawn_tip - tip) - real).limit_length(0.45) + basis * sway
	puck_sway.y = 0.0
	tip = _drawn_tip
	_pose.tip = tip
	_pose.grip = Vector3(-0.18 + 0.05 * tap * calm, -0.20 - 0.06 * _set, -0.30 - 0.02 * tap * calm)
	_pose.hands_apart = lerpf(0.42, 0.55, _set)
	_pose.chest.y += -0.06 * tap * calm

	# A sprint without the puck: one hand on the stick, arms pumping with the legs.
	var pump: float = sin(_gait.phase * TAU + 0.5)
	_pose.free = _one_hand
	_pose.palm = Vector3(0.36 - 0.06 * pump, -0.34 + 0.05 * absf(pump), -0.16 - 0.34 * pump)
	_pose.grip = _pose.grip.lerp(Vector3(-0.30, -0.26, -0.30 + 0.16 * pump), _one_hand)
	_pose.tip += Vector3(-0.10 - 0.16 * pump, 0.03 + 0.05 * absf(pump), 0.06 * pump) * _one_hand

	# In the middle of a move he sinks into it, and his shoulders sell it.
	var hook: float = 0.0
	if now.deke_left > 0.0 and now.deke_kind == Dekes.Kind.TOE_DRAG:
		var done: float = Dekes.progress(now, t)
		hook = now.deke_side * smoothstep(0.12, 0.34, done) * smoothstep(1.0, 0.82, done)
	_hook = _ease(_hook, hook, 24.0, dt)
	if _deked > 0.01 and now.deke_kind == Dekes.Kind.TOE_DRAG:
		_drag_toe(now, t)
	elif _deked > 0.01 and now.deke_kind == Dekes.Kind.ONE_HAND:
		_reach_round(now, tip)
	elif _deked > 0.01:
		var spins: bool = now.deke_kind == Dekes.Kind.SPIN
		_pose.hip.y -= (0.13 if spins else 0.09) * _deked
		_pose.chest.x += (0.22 if spins else 0.12) * _deked
		_pose.chest.z -= 0.22 * now.deke_side * _deked
		_pose.pelvis.y -= (0.0 if spins else 0.25) * now.deke_side * _deked
		_pose.grip = _pose.grip.lerp(Vector3(-0.10, -0.16, -0.36), _deked)

	# Reaching for a poke: down low, one long arm.
	if _poke > 0.01:
		_pose.free = lerpf(_pose.free, 1.0, _poke)
		_pose.palm = _pose.palm.lerp(Vector3(0.50, -0.10, 0.22), _poke)
		var way: Vector3 = Vector3(tip.x, 0, tip.z).normalized()
		_pose.grip = _pose.grip.lerp(way * 0.52 + Vector3(-0.06, -0.24, 0), _poke)
		_pose.chest = _pose.chest.lerp(Vector3(1.05, -0.35 - stick * 0.5, 0), _poke)
		_pose.hip += Vector3(0, -0.10, -0.12) * _poke
	# Lining up a hit: shoulder first, stick tucked in.
	if _lunge > 0.01:
		_pose.chest = _pose.chest.lerp(Vector3(0.95, 0.75, 0.12), _lunge * 0.9)
		_pose.tip = _pose.tip.lerp(Vector3(-0.35, 0.45, -1.0), _lunge * 0.85)
		_pose.grip = _pose.grip.lerp(Vector3(-0.05, -0.15, -0.30), _lunge)
		_pose.hip.z -= 0.10 * _lunge
	# Wound up for a slap shot or a one-timer.
	if _charge > 0.01:
		# Round him in an arc: back low past his skates first, and then up.
		var low := Vector3(1.10, 0.18, 0.20)
		_pose.tip = _pose.tip.lerp(low, _charge).lerp(low.lerp(Vector3(0.62, 1.72, 0.98), _charge), _charge)
		_pose.grip = _pose.grip.lerp(Vector3(-0.04, -0.10, -0.42), _charge)
	if _coil > 0.01:
		# Side on to the net: front shoulder at it, weight on the back leg.
		_pose.chest = _pose.chest.lerp(Vector3(0.42, -1.25, -0.06), _coil)
		_pose.pelvis = _pose.pelvis.lerp(Vector3(0.20, -0.95, 0.0), _coil)
		_pose.hip = _pose.hip.lerp(Vector3(0.02, 0.90, 0.13), _coil)
		_pose.foot_l = _pose.foot_l.lerp(Vector3(-0.06, 0.0, -0.33), _coil)
		_pose.foot_r = _pose.foot_r.lerp(Vector3(0.08, 0.0, 0.30), _coil)
		_pose.skate_l = _pose.skate_l.lerp(Vector3(0.0, -0.35, 0.0), _coil)
		_pose.skate_r = _pose.skate_r.lerp(Vector3(0.0, -0.75, 0.0), _coil)
		_pose.knee_l = _pose.knee_l.lerp(Vector3(0.55, 0.0, -0.85), _coil)
		_pose.knee_r = _pose.knee_r.lerp(Vector3(0.95, 0.0, -0.45), _coil)
	# Gathering for a wrist shot or a pass: weight on the back leg, hands and
	# shoulders turned away from where it is going.
	if _load > 0.01:
		var turned: float = 0.34 if now.windup > 0.0 else 0.22
		_pose.chest.y -= turned * _load
		_pose.chest.x += 0.10 * _load
		_pose.pelvis.y -= turned * 0.6 * _load
		_pose.hip += Vector3(0.05, -0.05, 0.05) * _load
		_pose.grip = _pose.grip.lerp(Vector3(-0.16, -0.16, -0.42), _load)


## A stick has weight and takes up room: it is never swung faster than arms can, and
## it stays out of the boards and of other men.
func _calm_stick(now: SkaterState, dt: float, scene: Scene) -> void:
	if _swung.is_finite() and _tip_settled:
		var old: Vector3 = basis.inverse() * _swung
		_pose.tip = _swing_round(old, _pose.tip, SWING_FASTEST * dt) if _cheering < 0.01 else old + (_pose.tip - old).limit_length(SWING_FASTEST * dt)
	_swung = basis * _pose.tip
	if now.place != SkaterState.Place.ICE or scene.rink == null:
		return
	var tip: Vector3 = _pose.tip
	if scene.carrier != now.id and _poke < 0.1:
		for i: int in scene.bodies.size():
			if i == now.id or scene.bodies[i].distance_to(now.pos) > STICK_MINDS:
				continue
			var him: Vector3 = transform.affine_inverse() * Vector3(scene.bodies[i].x, 0.0, scene.bodies[i].y)
			var at := Vector2(him.x, him.z)
			var end := Vector2(tip.x, tip.z)
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, Vector2.ZERO, end)
			var share: float = near.length() / maxf(end.length(), 0.1)
			var gap: Vector2 = near - at
			if share > 0.3 and gap.length() < STICK_CLEAR:
				var aside: Vector2 = gap.normalized() if gap.length() > 0.02 else end.orthogonal().normalized()
				end += aside * (STICK_CLEAR - gap.length()) / share
				tip = Vector3(end.x, tip.y, end.y)
	var there: Vector3 = transform * tip
	var past: float = scene.rink.boards_distance(Vector2(there.x, there.z)) + (BOARDS_CLEAR * 0.5 if scene.carrier == now.id else BOARDS_CLEAR)
	if past > 0.0:
		var out: Vector2 = scene.rink.boards_normal(Vector2(there.x, there.z))
		tip -= basis.inverse() * Vector3(out.x, 0.0, out.y) * past
	_aside = _aside.lerp(basis * (tip - _pose.tip), 1.0 - exp(-ASIDE_EASE * dt))
	_pose.tip += basis.inverse() * _aside
	# Whatever happens, never through the boards.
	there = transform * _pose.tip
	past = scene.rink.boards_distance(Vector2(there.x, there.z)) + 0.05
	if past > 0.0:
		var out: Vector2 = scene.rink.boards_normal(Vector2(there.x, there.z))
		_pose.tip -= basis.inverse() * Vector3(out.x, 0.0, out.y) * past


## A little way from one place to another, round him and not through him.
static func _swing_round(from: Vector3, to: Vector3, most: float) -> Vector3:
	if from.distance_to(to) <= most:
		return to
	var near := Vector2(from.x, from.z)
	var far := Vector2(to.x, to.z)
	if near.length() < 0.3 or far.length() < 0.3:
		return from + (to - from).limit_length(most)
	var turn: float = near.angle_to(far)
	# Behind him it always comes back round on the side of his stick.
	if near.y > 0.0 and near.x > 0.0 and turn > 0.0:
		turn -= TAU
	var long: float = absf(turn) * (near.length() + far.length()) * 0.5
	long = Vector2(long, from.y - to.y).length()
	var share: float = minf(most / maxf(long, 0.01), 1.0)
	var flat: Vector2 = near.normalized().rotated(turn * share) * lerpf(near.length(), far.length(), share)
	return Vector3(flat.x, lerpf(from.y, to.y, minf(share * (DOWN_FIRST if to.y < from.y else 1.0), 1.0)), flat.y)


## In a captured movement the hand decides where the stick is. Near the boards it is
## swung in round that hand until the blade is inside them.
func _keep_in_rink(rink: RinkSpec) -> void:
	for pass_number: int in 3:
		var up: Vector3 = _shaft.transform.basis.y.normalized()
		var hold: Vector3 = _shaft.position + up * (SHAFT_LENGTH - 0.12)
		var toe: Vector3 = transform * (_blade.transform * Vector3(0.0, 0.0, -0.28))
		var heel: Vector3 = transform * _shaft.position
		var worst: Vector3 = toe if rink.boards_distance(Vector2(toe.x, toe.z)) > rink.boards_distance(Vector2(heel.x, heel.z)) else heel
		var past: float = rink.boards_distance(Vector2(worst.x, worst.z)) + 0.02
		if past <= 0.0:
			return
		var out: Vector2 = rink.boards_normal(Vector2(worst.x, worst.z))
		var from: Vector3 = _shaft.position - hold
		var to: Vector3 = from - basis.inverse() * Vector3(out.x, 0.0, out.y) * past * 1.15
		if from.length() < 0.2 or to.length() < 0.2:
			return
		var turn := Transform3D(Basis(Quaternion(from.normalized(), to.normalized())), Vector3.ZERO)
		var round: Transform3D = Transform3D(Basis.IDENTITY, hold) * turn * Transform3D(Basis.IDENTITY, -hold)
		_shaft.transform = round * _shaft.transform
		_blade.transform = round * _blade.transform


## Which way the toe turns off the shaft. Up is along the shaft to its butt end. A man
## holds his stick so that the toe is up when he lifts it, in front of him or behind.
static func toe_across(up: Vector3, before: Vector3) -> Vector3:
	var across: Vector3 = Vector3.UP - up * up.y
	# Straight up or down there is no such side, so it stays as it was.
	across += (before - up * before.dot(up)) * 0.25 * smoothstep(0.75, 1.0, absf(up.y))
	return across.normalized() if across.length() > 0.001 else up.cross(Vector3.RIGHT).normalized()


## Three beats: he leans out over the puck on one side, pulls it in to his feet
## with the toe of the blade, and pushes off past his man on the other side.
## One long arm on the stick, the other one out to keep the man off, leaning away from the puck.
func _reach_round(now: SkaterState, tip: Vector3) -> void:
	var side: float = now.deke_side
	var way: Vector3 = Vector3(tip.x, 0, tip.z).normalized()
	_pose.free = lerpf(_pose.free, 1.0, _deked)
	_pose.palm = _pose.palm.lerp(Vector3(0.56, -0.40, -0.02), _deked)
	_pose.grip = _pose.grip.lerp(way * 0.46 + Vector3(-0.08, -0.22, 0.0), _deked)
	_pose.hip.y -= 0.13 * _deked
	_pose.hip.x -= 0.10 * side * _deked
	_pose.chest.x += 0.30 * _deked
	_pose.chest.y -= 0.45 * side * _deked
	_pose.chest.z -= 0.16 * side * _deked


func _drag_toe(now: SkaterState, t: SimTuning) -> void:
	var done: float = Dekes.progress(now, t) if now.deke_left > 0.0 else 1.0
	var side: float = now.deke_side
	var over: float = lerpf(-1.0, 1.0, smoothstep(0.30, 0.80, done)) * side
	var pull: float = smoothstep(0.24, 0.54, done) * smoothstep(1.0, 0.74, done)
	_pose.hip.y -= (0.13 + 0.05 * pull) * _deked
	_pose.hip.x += 0.17 * over * _deked
	_pose.chest.x += (0.24 - 0.16 * pull) * _deked
	_pose.chest.z -= 0.40 * over * _deked
	_pose.chest.y += 0.34 * over * _deked
	_pose.pelvis.y -= 0.36 * over * _deked
	_pose.head.z += 0.22 * over * _deked
	# The top hand goes up and out in front as the puck comes in under him.
	_pose.grip = _pose.grip.lerp(Vector3(-0.06, -0.20, -0.40).lerp(Vector3(-0.02, -0.02, -0.54), pull), _deked)
	_pose.hands_apart = lerpf(_pose.hands_apart, 0.36, _deked)


func _bare_hands(on: bool) -> void:
	_dropped.clear()
	_rig.paint.set_shader_parameter("skin_colour", PlayerRig.TONES[_rig.face])
	_rig.paint.set_shader_parameter("bare_hands", 1.0 if on else 0.0)
	if on:
		_drop_stick()


## The stick is thrown aside, flat on the ice.
func _drop_stick() -> void:
	var turn := Basis(Vector3.UP, -0.9) * Basis(Vector3.RIGHT, PI * 0.5)
	var heel: Vector3 = transform * Vector3(1.0, 0.03, 0.5)
	_dropped = [Transform3D((basis.orthonormalized() * turn).scaled_local(Vector3(1, SHAFT_LENGTH, 1)), heel),
		Transform3D(basis.orthonormalized() * Basis(Vector3.UP, -0.9) * Basis(Vector3.UP, PI) * Basis(Vector3.BACK, PI * 0.5), heel)]


## Gloves off: the guard, and whatever he is throwing.
func _put_up_fists(now: SkaterState, dt: float, scene: Scene) -> void:
	var side: int = scene.fight.side_of(now.id) if scene.fight != null else -1
	var on: bool = side >= 0 and scene.fight.stage == Fight.Stage.FIGHT
	if on and _dropped.is_empty():
		_bare_hands(true)
		# Helmets stay on: the last punch may send one flying.
		_punch_land = _tuning.punch_land
		_grab_land = _tuning.grab_land
	elif not on and not _dropped.is_empty() and (scene.faceoff or now.place != SkaterState.Place.ICE):
		_bare_hands(false)
	_fists = _ease(_fists, 1.0 if on else 0.0, 12.0, dt)
	if _fists < 0.01 or not on:
		return
	var m: Fight.Man = scene.fight.men[side]
	var left: Vector3 = FIST_L
	var right: Vector3 = FIST_R
	var chest := Vector3(0.28, -0.25, 0.0)
	var head := Vector3(-0.05, 0.0, 0.0)
	var hip := Vector3(0.0, 0.84, 0.10)
	var quick: float = 16.0
	match m.act:
		Fight.Act.PUNCH:
			quick = 30.0
			if not m.landed and m.clock < 0.11:
				right = Vector3(0.40, 0.14, 0.14)
				chest = Vector3(0.20, -0.75, 0.05)
			elif m.clock < 0.32:
				right = Vector3(-0.06, 0.30, -0.66)
				chest = Vector3(0.42, 0.60, -0.05)
				hip.z = 0.0
		Fight.Act.BLOCK:
			left = Vector3(-0.09, 0.32, -0.26)
			right = Vector3(0.09, 0.30, -0.24)
			chest = Vector3(0.50, 0.0, 0.0)
			head = Vector3(0.35, 0.0, 0.0)
		Fight.Act.GRAB:
			quick = 24.0
			left = Vector3(-0.20, 0.24, -0.60)
			right = Vector3(0.20, 0.24, -0.60)
			chest = Vector3(0.50, 0.0, 0.0)
			hip.z = 0.0
	if m.held_left > 0.0:
		# Sweater over his head.
		chest = chest.lerp(Vector3(1.05, 0.1, 0.0), 0.8)
		head = Vector3(0.5, 0.2, 0.0)
	if m.hurt_left > 0.0:
		var jolt: float = smoothstep(0.0, 0.12, m.hurt_left)
		head += Vector3(-0.55, 0.45, 0.15) * jolt
		chest += Vector3(-0.35, 0.30, 0.0) * jolt
	_fist_l = _fist_l.lerp(left, 1.0 - exp(-quick * dt))
	_fist_r = _fist_r.lerp(right, 1.0 - exp(-quick * dt))
	_brace = _brace.lerp(chest, 1.0 - exp(-quick * dt))
	_nod = _nod.lerp(head, 1.0 - exp(-20.0 * dt))
	_pose.pull(&"chest", _brace, _fists)
	_pose.pull(&"head", _nod, _fists)
	_pose.pull(&"hip", hip, _fists)
	_pose.pull(&"pelvis", Vector3(0.12, _brace.y * 0.4, 0.0), _fists)
	_pose.pull(&"foot_l", Vector3(-0.21, 0.0, -0.20), _fists)
	_pose.pull(&"foot_r", Vector3(0.23, 0.0, 0.20), _fists)
	_pose.pull(&"skate_l", Vector3(0, 0.1, 0), _fists)
	_pose.pull(&"skate_r", Vector3(0, -0.5, 0), _fists)
	_gaze = Vector2.ZERO


func _lay_moves(now: SkaterState, t: SimTuning, dt: float) -> void:
	if _move != null:
		_move.lay_over(_pose, _move_time, 1.0, _move_aim)
		_move_time += dt
		if _move_time >= _move.length:
			_move = null
			_glide.stir(0.16)
	_cheering = move_toward(_cheering, 0.0 if _cheer == null or now.down else 1.0, dt * 4.0)
	if _cheer != null:
		_cheer.lay_over(_pose, fmod(_cheer_time, 2.0) if _cheer_time > 2.0 else _cheer_time, _cheering)
		if _cheer_time > 2.0:
			_cheer.lay_over(_pose, 2.0, _cheering * (1.0 - smoothstep(2.0, 2.4, _cheer_time)))
		_cheer_time += dt
	if _fall != null:
		_world_tilt *= exp(-10.0 * dt)
		if now.down:
			# The sim decides how long he is down, so getting up always fits.
			_fall_time = maxf(minf(t.down_time - now.stun_left, t.down_time), _fall_time)
		else:
			_fall_time = maxf(_fall_time, t.down_time)
		_fall.lay_over(_pose, _fall_time, 1.0)
		var turned: float = _fall_turn * smoothstep(0.05, 0.3, _fall_time) * (1.0 - smoothstep(0.95, 1.45, _fall_time))
		_turn_pose(turned)
		_fall_time += dt
		if _fall_time >= _fall.length:
			_fall = null


## Back over the boards: hands on top, up, one leg after the other, and down.
func _climb(now: SkaterState, scene: Scene) -> void:
	var climbs: bool = now.place == SkaterState.Place.OVER and not now.down and _doll == null
	if climbs != _climbs:
		_climbs = climbs
		_rink = scene.rink
		_glide.stir(0.3)
	if not climbs:
		return
	var past: float = scene.rink.boards_distance(now.pos)
	_world_tilt = Vector2.ZERO
	_tilt = Vector2.ZERO
	var done: float = clampf(inverse_lerp(Smash.CLIMB_REACH, -_tuning.skater_radius, past), 0.0, 1.0)
	SkaterMoves.get_move(&"climb").lay_over(_pose, done, smoothstep(1.0, 0.6, past))


## Turns the whole pose on the spot.
func _turn_pose(angle: float) -> void:
	for part: StringName in [&"hip", &"foot_l", &"foot_r", &"tip", &"knee_l", &"knee_r", &"grip", &"palm"]:
		_pose.set(part, (_pose.get(part) as Vector3).rotated(Vector3.UP, angle))
	_pose.pelvis.y += angle
	_pose.chest.y += angle
	_pose.skate_l.y += angle
	_pose.skate_r.y += angle


func _bend_body() -> void:
	var tilt := Basis.IDENTITY
	if _tilt.length() > 0.001:
		tilt = Basis(Vector3(_tilt.y, 0, -_tilt.x).normalized(), _tilt.length())
	_pose.hip = tilt * _pose.hip
	_keep_feet_on_ice()
	var pelvis: Basis = tilt * SkaterPose.turned(_pose.pelvis)
	var ribs: Basis = tilt * SkaterPose.turned(_pose.chest)
	var waist := Basis(pelvis.get_rotation_quaternion().slerp(ribs.get_rotation_quaternion(), 0.55))
	_rig.set_bone(&"hips", pelvis, _pose.hip)
	var at: Vector3 = _pose.hip + pelvis * _rig.offset(&"hips", &"spine")
	_rig.set_bone(&"spine", waist, at)
	at += waist * _rig.offset(&"spine", &"chest")
	_rig.set_bone(&"chest", ribs, at)
	_chest = Transform3D(ribs, at)
	at += ribs * _rig.offset(&"chest", &"neck")
	# Eyes on the puck, however bent over he is. Flat on the ice the head goes with the body.
	var flat: float = smoothstep(0.7, 0.2, ribs.y.y)
	var level: Basis = Basis(Vector3.UP, _gaze.x) * Basis(Vector3.RIGHT, -_gaze.y * 0.75)
	var facing := Basis(level.get_rotation_quaternion().slerp(ribs.get_rotation_quaternion(), flat))
	var look: Basis = facing * SkaterPose.turned(_pose.head)
	var neck := Basis(ribs.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), 0.4))
	_rig.set_bone(&"neck", neck, at)
	at += neck * _rig.offset(&"neck", &"head")
	_rig.set_bone(&"head", look, at)


## Drops the hips just enough for a leg at full stretch to still reach the ice.
func _keep_feet_on_ice() -> void:
	var pelvis: Basis = SkaterPose.turned(_pose.pelvis)
	var drop: float = 0.0
	for i: int in 2:
		var foot: Vector3 = _pose.foot_l if i == 0 else _pose.foot_r
		var top: Vector3 = _pose.hip + pelvis * _rig.offset(&"hips", &"thigh_L" if i == 0 else &"thigh_R")
		var flat: float = Vector2(foot.x - top.x, foot.z - top.z).length()
		var highest: float = SKATE_HEIGHT + sqrt(maxf(LEG_REACH * LEG_REACH - flat * flat, 0.04))
		# A skate on its way down asks for less, so the hips never drop all at once.
		highest += foot.y * 5.0
		drop = maxf(drop, top.y - highest)
	_dip = _ease(_dip, drop, 28.0, _dt)
	_pose.hip.y -= _dip


func _bend_legs() -> void:
	var hips: Transform3D = Transform3D(_rig.pose_of(&"hips"), _pose.hip)
	for i: int in 2:
		var word: String = "_L" if i == 0 else "_R"
		var foot: Vector3 = _pose.foot_l if i == 0 else _pose.foot_r
		var turn: Vector3 = _pose.skate_l if i == 0 else _pose.skate_r
		var pole: Vector3 = _pose.knee_l if i == 0 else _pose.knee_r
		# Skates roll onto their edges as he leans.
		var right := Vector2(cos(turn.y), -sin(turn.y))
		var skate: Basis = SkaterPose.turned(turn + Vector3(0, 0, -_tilt.dot(right) * 0.75))
		var ankle: Vector3 = foot + skate * Vector3(0, SKATE_HEIGHT, 0.03)
		var top: Vector3 = hips * _rig.offset(&"hips", StringName("thigh" + word))
		ankle = top + (ankle - top).limit_length(0.878)
		if hips.basis.y.y < 0.75:
			# Lying down, knees follow the hips instead of the way he faces.
			pole = pole.lerp(hips.basis * Vector3(pole.x, 0, -1), smoothstep(0.75, 0.4, hips.basis.y.y))
		pole = pole.lerp(skate * Vector3.FORWARD, 0.3)
		_rig.pose_limb(StringName("thigh" + word), StringName("shin" + word), StringName("foot" + word), top, ankle, pole, Vector3.FORWARD)
		_rig.set_bone(StringName("foot" + word), skate, ankle)


func _bend_arms() -> void:
	var tip: Vector3 = _pose.tip
	var top: Vector3 = _chest.origin + _pose.grip.rotated(Vector3.UP, _pose.chest.y * 0.6)
	# With the blade close in, the top hand goes out past his hip, so the end of
	# the stick passes beside him and not through his shoulder.
	for pass_number: int in 2:
		var spare: float = clampf(SHAFT_LENGTH - 0.02 - top.distance_to(tip), 0.0, 0.2)
		top += SPARE_WAY.rotated(Vector3.UP, _pose.chest.y * 0.6) * spare * (1.0 - _cheering)
	# And round a raised knee, not through it.
	var out := Vector3(tip.x - top.x, 0, tip.z - top.z).normalized()
	var foot: Vector3 = tip - out * (BLADE_HALF + 0.09) * clampf(1.2 - tip.y * 4.0, 0.0, 1.0) + Vector3.UP * 0.135
	# Both arms have to reach it, and the end of it sticks out past his hand, so that
	# has to miss him too. One spoils the other a little, so they take turns.
	var goal: Vector3 = top
	for pass_number: int in TURNS:
		goal = _both_can_reach(foot, goal, lerpf(_pose.hands_apart, minf(_pose.hands_apart, HANDS_CLOSEST), float(pass_number) / (TURNS - 1)))
		var end: Vector3 = foot + (goal - foot).normalized() * SHAFT_LENGTH
		goal += StickRoom.way_round(_rig, foot, end, Vector3.FORWARD) * minf(foot.distance_to(goal) / SHAFT_LENGTH, 1.0)
		goal = StickRoom.off_belly(_rig, goal)
	_round_him = _round_him.lerp(goal - top, 1.0 - exp(-ROUND_EASE * _dt))
	top += _round_him
	var flat: Vector3 = Vector3(tip.x - top.x, 0, tip.z - top.z).normalized()
	if absf(_hook) > 0.01:
		# Turned over, round the far side of the puck.
		flat = flat.rotated(Vector3.UP, -1.35 * _hook)
	var air: float = clampf(tip.y * 4.0 - 0.2, 0.0, 1.0)
	var heel: Vector3 = tip - flat * BLADE_HALF * (1.0 - air)
	var up: Vector3 = (top - heel).normalized()
	# On the ice the blade lies flat. In the air it follows the shaft.
	var toe: Vector3 = flat
	if air > 0.0:
		_toe_was = toe_across(up, _toe_was)
		toe = flat.slerp((_toe_was - up).normalized(), air)
	else:
		_toe_was = flat
	var blade_side: Vector3 = toe.cross(Vector3.UP.slerp(up, air)).normalized()
	_blade.transform = Transform3D(Basis(blade_side, blade_side.cross(toe), -toe), heel)
	var start: Vector3 = _blade.transform * BLADE_JOINT
	up = (top - start).normalized()
	_shaft.transform = Transform3D(Basis(up.cross(blade_side.cross(up)), up * SHAFT_LENGTH, -blade_side.cross(up)).orthonormalized().scaled_local(Vector3(1, SHAFT_LENGTH, 1)), start)
	var high: float = _reachable(0, start, up, minf(start.distance_to(top), SHAFT_LENGTH - 0.07))
	_rig.hold(0, _chest, start + up * high, -up)
	var low: Vector3 = start + up * _reachable(1, start, up, high - _pose.hands_apart)
	var wrist: Transform3D = _rig.grip(1, _chest, low, -up)
	wrist.origin = wrist.origin.lerp(_chest.origin + _pose.palm.rotated(Vector3.UP, _pose.chest.y * 0.6), _pose.free)
	_rig.pose_arm(1, _chest, wrist, _pose.free)
	# An elbow that would push his forearm into his belly goes out to the side.
	for i: int in 2:
		var deep: float = StickRoom.arm_depth(_rig, i)
		_elbows[i] = clampf(_elbows[i] + (deep * 6.0 - 0.05) * _dt * 60.0 * 0.35, 0.0, 1.0)
		_rig.elbow_out[i] = _elbows[i]
	if _fists > 0.01:
		for i: int in 2:
			var hand: StringName = &"hand_L" if i == 0 else &"hand_R"
			var fist: Vector3 = _chest.origin + (_fist_l if i == 0 else _fist_r).rotated(Vector3.UP, _pose.chest.y * 0.6)
			_rig.pose_arm(i, _chest, Transform3D(_rig.pose_of(hand), _rig.place_of(hand).lerp(fist, _fists)), _fists)
	if _empty > 0.01:
		_swing_arms()
	if _climbs:
		_lean_on_boards()
	if not _dropped.is_empty():
		_shaft.transform = transform.affine_inverse() * _dropped[0]
		_blade.transform = transform.affine_inverse() * _dropped[1]


## Climbing back, both hands are flat on top of the boards for as long as he can reach them.
func _lean_on_boards() -> void:
	var here := Vector2(position.x, position.z)
	var out: Vector2 = _rink.boards_normal(here)
	var edge: Vector2 = here - out * (_rink.boards_distance(here) - 0.06)
	# He is lifted onto the boards after he is posed, so his arms have to count on it.
	var up: float = SkaterMoves.at_height(_rink.boards_distance(here))
	var top: Vector3 = transform.affine_inverse() * Vector3(edge.x, _rink.board_height + 0.04 - up, edge.y)
	for i: int in 2:
		var at: Vector3 = top + Vector3(-0.30 if i == 0 else 0.30, 0.0, 0.0)
		var shoulder: Vector3 = _chest * _rig.offset(&"chest", &"upper_arm_L" if i == 0 else &"upper_arm_R")
		var on: float = smoothstep(0.92, 0.70, shoulder.distance_to(at)) * smoothstep(-0.30, -0.14, _rink.boards_distance(here))
		# Out of reach they are out beside him for balance. His stick is not in them.
		var was: Vector3 = _chest * Vector3(-0.42 if i == 0 else 0.42, -0.30, -0.22)
		_rig.open_hand(i, _chest, was.lerp(at, on), Vector3.DOWN, Vector3(0.0, 0.1, -1.0))


## Moves the top hand until the lower one gets to its own place on the shaft too.
## Without this the lower hand slides up the stick and into the other glove.
func _both_can_reach(start: Vector3, top: Vector3, apart: float) -> Vector3:
	var left: Vector3 = _chest * _rig.offset(&"chest", &"upper_arm_L")
	var right: Vector3 = _chest * _rig.offset(&"chest", &"upper_arm_R")
	var goal: Vector3 = top
	for pass_number: int in 12:
		var long: float = maxf(start.distance_to(goal), 0.3)
		var high: float = minf(long, SHAFT_LENGTH - 0.07)
		var low: float = maxf(high - apart, 0.25)
		var off: Vector3 = start + (goal - start) / long * low - right
		goal -= off.normalized() * maxf(off.length() - ARM_REACH, 0.0) * long / low
		goal = left + (goal - left).limit_length(ARM_REACH)
	return top.lerp(goal, 1.0 - _pose.free)


## Slides a hand along the shaft from the wanted spot to one his arm can reach.
func _reachable(i: int, start: Vector3, up: Vector3, wanted: float) -> float:
	var shoulder: Vector3 = _chest * _rig.offset(&"chest", &"upper_arm_L" if i == 0 else &"upper_arm_R")
	var nearest: float = (shoulder - start).dot(up)
	var off: float = shoulder.distance_to(start + up * nearest)
	var room: float = sqrt(maxf(ARM_REACH * ARM_REACH - off * off, 0.0))
	return clampf(wanted, maxf(nearest - room, 0.25), minf(nearest + room, SHAFT_LENGTH - 0.05))


static func _ease(value: float, target: float, rate: float, dt: float) -> float:
	return lerpf(value, target, 1.0 - exp(-rate * dt))
