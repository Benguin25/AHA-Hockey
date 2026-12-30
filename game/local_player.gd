class_name LocalPlayer
extends RefCounted
## Somebody at this PC: who they play, what they hold, and what they point at. Up to four of them
## share the screen.

const MOST: int = 4
## Each one's colour on the screen, and the darker one of his ring on the ice.
const COLOURS: Array[Color] = [UiKit.ICE, UiKit.GREEN, UiKit.GOLD, Color(1.0, 0.48, 0.72)]
const RINGS: Array[Color] = [SkaterView.YOUR_RING, SkaterView.FRIEND_RINGS[0], SkaterView.FRIEND_RINGS[3], SkaterView.FRIEND_RINGS[2]]

var seat: HumanSeat
var keys: LocalInput
var preview: AimPreview
## Round his stick when it lies somewhere.
var ring: FaceoffRing
## 0 for the first.
var number: int = 0
## Which of COLOURS and RINGS is his: the one his controller had on team select.
var colour: int = 0
## Only their own skater, and never the goalie: Be a Pro.
var one_man: bool = false
## He has just chirped, and says nothing more until then (ms).
var quiet_until: int = 0
var _sim: MatchSim
var _camera: Camera3D
var _view: CameraTuning
## He faced down the screen when he began to carry the puck across, so his right is the left of it.
var _faces_down: bool = false
## To which side of the screen the right stick is.
var _carries: float = 0.0


func _init(p_number: int, p_keys: LocalInput, p_preview: AimPreview) -> void:
	number = p_number
	colour = p_number
	keys = p_keys
	preview = p_preview


func use(sim: MatchSim, camera: Camera3D, view: CameraTuning) -> void:
	_sim = sim
	_camera = camera
	_view = view


func title() -> String:
	return "PLAYER %d" % (number + 1)


func me() -> SkaterState:
	return _sim.skaters[seat.skater]


## The way their team attacks. Up is the way that is up on the screen, which may be the other.
func way() -> float:
	return MatchSim.attack_dir(seat.team)


func read(up: float) -> SkaterInput:
	keys.play = _stick_means()
	keys.down_ice = way() != up
	var input: SkaterInput = keys.read(aim_point(up), up)
	if signf(input.hands) != _carries:
		# Only then, so the puck does not jump across while he turns round.
		_carries = signf(input.hands)
		_faces_down = me().facing_dir().y * up < 0.0
	if _faces_down:
		input.hands = -input.hands
	if _is_one_timer(input.shoot) or _is_shooting(input.shoot):
		input.aim = net_point(up)
		input.assist = true
	return input


func _stick_means() -> SkillStick.Play:
	if _sim.fight != null or _sim.phase == MatchSim.Phase.FACEOFF:
		return SkillStick.Play.ANY_FLICK
	if _sim.puck.carrier == seat.skater:
		return SkillStick.Play.PUCK
	return SkillStick.Play.PASS_COMING if _sim.pass_coming_to(me()) else SkillStick.Play.LOOSE


func aim_point(up: float) -> Vector3:
	return _stick_point(up) if keys.on_pad() else Aiming.ice_point(_camera, keys.cursor, _sim.rink)


## A controller points with the left stick, from him or from your goalie. Without the puck he
## goes for it.
func _stick_point(up: float) -> Vector3:
	var man: SkaterState = me()
	var from: Vector2 = man.pos
	var but: int = man.id
	if _sim.held_by == seat.team and not one_man:
		from = _sim.goalies[seat.team].pos
		but = PuckState.NOBODY
	elif _sim.puck.carrier != man.id and not _sim.pass_coming_to(man):
		return Vector3(_sim.puck.pos.x, 0.0, _sim.puck.pos.z)
	var points: Vector2 = keys.left_stick() * -up
	if points == Vector2.ZERO:
		points = man.facing_dir() if but == man.id else Vector2(0.0, way())
	return Aiming.stick_point(_sim, from, seat.team, but, points.normalized(), keys.pad_tuning(), man.windup == 0.0)


func net_point(up: float) -> Vector3:
	if keys.on_pad():
		return Aiming.net_spot(keys.left_stick() / keys.pad_tuning().corner, way(), _sim.rink, _view, up)
	var net: Rect2 = Aiming.net_on_screen(_camera, _camera.get_viewport().get_visible_rect().size, way(), _sim.rink, _view)
	return Aiming.net_point(keys.cursor, net, way(), _sim.rink, _view, up)


## A mark on the net for a shot, and a line on the ice for a pass. While he does
## one of them, only that one shows.
func show_aim(up: float, puck_at: Vector3) -> void:
	var man: SkaterState = me()
	var has_puck: bool = _sim.puck.carrier == man.id
	var shoots: bool = _is_one_timer(false) or _is_shooting(false)
	var passes: bool = has_puck and (man.pass_charge > 0.0 or man.saucer_charge > 0.0)
	var near: bool = has_puck and Aiming.near_net(man.pos, way(), _sim.rink)
	preview.show_shot(shoots or near and not passes, net_point(up), shoots)
	var ice: Vector3 = aim_point(up)
	var mate: SkaterState = Passing.pick_receiver(_sim, man, ice) if has_puck else null
	# Near the net a line to nobody would look like a shot going wide.
	preview.show_pass(has_puck and not shoots and (mate != null or passes or not near), puck_at, ice if mate == null else Vector3(mate.pos.x, 0.0, mate.pos.y))
	# Near the net the red mark follows the mouse, so this would only be in the way.
	preview.show_spot(not keys.on_pad() and not shoots and (not near or mate == null and passes), ice)


## Who a pass would go to right now, from him or from the goalie. Null for nobody.
func pass_target(up: float) -> SkaterState:
	if _sim.puck.carrier == seat.skater:
		return Passing.pick_receiver(_sim, me(), aim_point(up))
	if _sim.held_by == seat.team and not one_man and _sim.phase == MatchSim.Phase.PLAY:
		return Passing.pick(_sim, _sim.goalies[seat.team].pos, seat.team, PuckState.NOBODY, aim_point(up))
	return null


## Shoot is pressed, or was a moment ago, with a pass on its way to you near their net.
func _is_one_timer(shooting: bool) -> bool:
	var man: SkaterState = me()
	return (shooting or man.one_timer_ready) and _sim.pass_coming_to(man) and Aiming.near_net(man.pos, way(), _sim.rink)


## Winding up or letting go of a shot of his own near their net. From further out
## it goes where he points, to clear it or dump it in.
func _is_shooting(shooting: bool) -> bool:
	var man: SkaterState = me()
	return (_sim.puck.carrier == man.id and (man.windup > 0.0 or shooting and not man.shoot_was_down)
		and Aiming.near_net(man.pos, way(), _sim.rink))
