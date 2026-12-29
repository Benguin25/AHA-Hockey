class_name ReplayRoom
extends CanvasLayer
## Instant replay: the last half a minute or a goal, as fast or slow as you like, from wherever
## you like. It says which moment to show and where the camera is. Main draws it.

signal left

enum View { FREE, FOLLOW, HIGH }

const VIEW_NAMES: Array[String] = ["Free camera", "Follow", "High camera"]
const SPEEDS: Array[float] = [0.1, 0.25, 0.5, 1.0, 1.5, 2.0, 3.0]
const BAR := Rect2(70, 828, 1780, 140)
const LINE := Rect2(34, 104, 1712, 12)
const FOOT: float = 996.0
const HIT_MARK := Color(1.0, 0.76, 0.27)
const GOAL_MARK := Color(0.95, 0.33, 0.27)
## Metres and turns a second, and how much closer the mouse turns it.
const FLY: float = 7.0
const TURN: float = 2.4
const MOUSE_TURN: float = 0.0032
const REST: float = 0.18
## Winding with the trigger all the way in, or with a key, in times real speed.
const WIND: float = 2.5
const LENS: float = 50.0
const FOLLOW_REACH: float = 4.2
const LOWEST: float = 0.35
const HIGHEST: float = 14.0

var camera := Camera3D.new()
var at: float = 0.0
var going: bool = true
var view: View = View.FREE
var speed: int = 1
## Who the camera follows, by skater, or -1.
var man: int = -1
## Going back or being pulled about: nothing that happens is acted out.
var winding: float = 0.0
var _reels: Array[Replay.Reel] = []
var _reel: int = 0
var _yaw: float = 0.0
var _pitch: float = -0.2
var _spot := Vector3.ZERO
var _look := Vector3.ZERO
var _hidden: bool = false
var _dragging: bool = false
var _device: int = 0
var _moved := Vector2.ZERO
var _half := Vector2(20, 36)

var _all: Control
var _what: Label
var _speed: Label
var _view: Label
var _clock: Label
var _full: Panel
var _knob: Panel
var _marks: Control
var _line: Control
var _foot: Control
var _stage: Control
var _play: Polygon2D
var _stop: Control


func build() -> void:
	visible = false
	layer = 6
	add_child(camera)
	camera.near = 0.1
	camera.far = 200.0
	_all = Control.new()
	_all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_all)
	var foot := ColorRect.new()
	foot.color = Color(UiKit.NIGHT, 0.9)
	foot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foot.anchor_top = FOOT / 1080.0
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_all.add_child(foot)
	_stage = UiKit.stage(_all)
	UiKit.round_off(UiKit.plate(_stage, Rect2(70, 44, 700, 72), Color(UiKit.NIGHT, 0.86), 0.0), 8)
	_what = UiKit.placed(_stage, "", 44, Rect2(96, 44, 660, 72), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_line = UiKit.round_off(UiKit.plate(_stage, BAR, Color(UiKit.NIGHT, 0.86), 0.0), 10)
	_line.mouse_filter = Control.MOUSE_FILTER_STOP
	_line.gui_input.connect(_on_line)
	_stop = Control.new()
	_stop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.add_child(_stop)
	for x: float in [44.0, 82.0]:
		UiKit.plate(_stop, Rect2(x, 36, 16, 44), Color.WHITE, 0.0)
	_play = Polygon2D.new()
	_play.polygon = PackedVector2Array([Vector2(46, 34), Vector2(92, 58), Vector2(46, 82)])
	_line.add_child(_play)
	_speed = UiKit.placed(_line, "", 46, Rect2(125, 28, 300, 60), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_view = UiKit.placed(_line, "", 36, Rect2(440, 28, 900, 60), UiKit.SOFT)
	_clock = UiKit.placed(_line, "", 46, Rect2(1346, 28, 400, 60), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	UiKit.round_off(UiKit.plate(_line, LINE, Color(1, 1, 1, 0.22), 0.0), 6)
	_full = UiKit.round_off(UiKit.plate(_line, LINE, UiKit.ICE, 0.0), 6)
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.add_child(_marks)
	_knob = UiKit.round_off(UiKit.plate(_line, Rect2(LINE.position - Vector2(0, 9), Vector2(12, 30)), Color.WHITE, 0.0), 3)
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_foot)


## start is what the camera points at first.
func open(reels: Array[Replay.Reel], half: Vector2) -> void:
	_reels = reels
	_half = half
	_hidden = false
	_all.visible = true
	speed = SPEEDS.find(1.0)
	man = -1
	view = View.HIGH
	visible = true
	camera.current = true
	name_keys()
	_open_reel(0)


func close() -> void:
	visible = false
	camera.current = false
	_reels = []


func frames() -> Array[Replay.Frame]:
	return _reels[_reel].frames


func _open_reel(which: int) -> void:
	_reel = which
	at = 0.0
	going = true
	winding = 0.0
	_what.text = "Instant replay: " + _reels[_reel].title
	UiKit.shrink(_what, 660, 44)
	for child: Node in _marks.get_children():
		child.queue_free()
	for i: int in frames().size():
		for e: SimEvent in frames()[i].events:
			var big: bool = e.type == SimEvent.HIT and e.flattened()
			if e.type == SimEvent.GOAL or big:
				var x: float = LINE.position.x + LINE.size.x * i / maxf(frames().size() - 1, 1.0)
				UiKit.plate(_marks, Rect2(x - 3, LINE.position.y - 6, 6, 24), GOAL_MARK if e.type == SimEvent.GOAL else HIT_MARK, 0.0)
	var puck: Vector3 = frames()[0].puck.pos
	_look = puck
	_spot = Vector3(-_half.x * 0.5, 4.0, puck.z)
	show_now()


## Moves the time on. delta is in real seconds.
func advance(delta: float) -> void:
	_read_sticks(delta)
	var last: float = frames().size() - 1.001
	if winding != 0.0:
		at = clampf(at + winding * WIND * delta * MatchSim.TICKS_PER_SECOND, 0.0, last)
	elif going:
		at = minf(at + SPEEDS[speed] * delta * MatchSim.TICKS_PER_SECOND, last)
		if at >= last:
			going = false
	show_now()


func pace() -> float:
	return SPEEDS[speed] if going and winding == 0.0 else 0.0


func show_now() -> void:
	var part: float = at / maxf(frames().size() - 1, 1.0)
	_full.size.x = maxf(LINE.size.x * part, 1.0)
	_knob.position.x = LINE.position.x + LINE.size.x * part - 6.0
	_stop.visible = going
	_play.visible = not going
	_speed.text = "%sx" % String.num(SPEEDS[speed]) if winding == 0.0 else "Rewind" if winding < 0.0 else "Forward"
	var now: int = roundi(at / MatchSim.TICKS_PER_SECOND)
	var all: int = roundi(frames().size() / float(MatchSim.TICKS_PER_SECOND))
	_clock.text = "0:%02d / 0:%02d" % [now, all]
	_view.text = VIEW_NAMES[view] if view != View.FOLLOW or man < 0 else "Following " + _name_of(man)


func _name_of(id: int) -> String:
	var s: SkaterState = frames()[int(at)].skaters[id]
	return League.team(s.team).player_names[s.man]


## Where the camera is now. target is the man it follows, puck where the puck is drawn.
func aim(target: Vector3, puck: Vector3, delta: float) -> void:
	camera.fov = LENS
	var way := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	match view:
		View.HIGH:
			_look = _look.lerp(puck, 1.0 - exp(-5.0 * delta))
			_spot = Vector3(-_half.x - 3.0, 9.0, _look.z * 0.85)
			camera.fov = 38.0
			camera.look_at_from_position(_spot, _look + Vector3(0, 0.3, 0))
			_face(_look - _spot)
		View.FOLLOW:
			var chest: Vector3 = target + Vector3(0, 1.1, 0)
			_spot = chest - way * FOLLOW_REACH
			_spot.y = maxf(_spot.y, LOWEST)
			camera.look_at_from_position(_spot, chest)
		View.FREE:
			camera.look_at_from_position(_spot, _spot + way)


func _face(way: Vector3) -> void:
	_yaw = atan2(way.x, way.z)
	_pitch = clampf(asin(way.normalized().y), -1.4, 1.4)


## Both sticks and the triggers, or the keys that are held.
func _read_sticks(delta: float) -> void:
	var move := Vector2(_axis(JOY_AXIS_LEFT_X), _axis(JOY_AXIS_LEFT_Y))
	var turn := Vector2(_axis(JOY_AXIS_RIGHT_X), _axis(JOY_AXIS_RIGHT_Y)) * TURN * delta
	var wind: float = Input.get_joy_axis(_device, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(_device, JOY_AXIS_TRIGGER_LEFT)
	move.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	move.y += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	wind += float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT))
	turn += _moved * MOUSE_TURN
	_moved = Vector2.ZERO
	winding = 0.0 if absf(wind) < REST else clampf(wind, -1.0, 1.0)
	fly(move, turn, delta)


func _axis(which: JoyAxis) -> float:
	var value: float = Input.get_joy_axis(_device, which)
	return 0.0 if absf(value) < REST else value


## move is across and back, turn is in radians.
func fly(move: Vector2, turn: Vector2, delta: float) -> void:
	if view == View.HIGH and (move != Vector2.ZERO or turn != Vector2.ZERO):
		view = View.FREE
	_yaw -= turn.x
	_pitch = clampf(_pitch - turn.y, -1.4, 1.4)
	if view != View.FREE or move == Vector2.ZERO:
		return
	var ahead := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	var across := Vector3(-cos(_yaw), 0.0, sin(_yaw))
	_spot += (ahead * -move.y + across * move.x).limit_length(1.0) * FLY * delta
	_spot = _spot.clamp(Vector3(-_half.x - 6.0, LOWEST, -_half.y - 6.0), Vector3(_half.x + 6.0, HIGHEST, _half.y + 6.0))


func next_view() -> void:
	view = ((view + 1) % View.size()) as View
	if view == View.FOLLOW and man < 0:
		_find_man(1)


## The next man who is on the ice.
func follow(way: int) -> void:
	_find_man(way)
	view = View.FOLLOW


func _find_man(way: int) -> void:
	var all: Array[SkaterState] = frames()[int(at)].skaters
	for i: int in all.size():
		man = posmod(man + way, all.size()) if man >= 0 else 0 if way > 0 else all.size() - 1
		if all[man].place == SkaterState.Place.ICE:
			return


func play_or_stop() -> void:
	if not going and at >= frames().size() - 1.01:
		at = 0.0
	going = not going


func hide_words() -> void:
	_hidden = not _hidden
	_all.visible = not _hidden


func next_reel() -> void:
	if _reels.size() > 1:
		_open_reel((_reel + 1) % _reels.size())


func _on_line(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_dragging = click.pressed
	if _dragging and event is InputEventMouse:
		going = false
		at = clampf(((event as InputEventMouse).position.x - LINE.position.x) / LINE.size.x, 0.0, 1.0) * (frames().size() - 1.001)


func name_keys() -> void:
	for child: Node in _foot.get_children():
		child.queue_free()
	var pad: bool = Pad.on
	var x: float = 70.0
	var hints: Array[Array] = [
		["%s %s" % [Pad.name_of(Pad.TRIGGER + JOY_AXIS_TRIGGER_LEFT), Pad.name_of(Pad.TRIGGER + JOY_AXIS_TRIGGER_RIGHT)], "\u2190 \u2192", "Wind"],
		[Pad.name_of(Pad.ACCEPT), "Space", "Play"], ["\u2191 \u2193", "\u2191 \u2193", "Speed"],
		["L", "WASD", "Fly"], ["R", "Mouse", "Look"],
		["%s %s" % [Pad.name_of(JOY_BUTTON_LEFT_SHOULDER), Pad.name_of(JOY_BUTTON_RIGHT_SHOULDER)], "Q / E", "Player"],
		[Pad.name_of(JOY_BUTTON_X), "C", "Camera"], [Pad.name_of(JOY_BUTTON_Y), "H", "Hide"]]
	if _reels.size() > 1:
		hints.append([Pad.name_of(JOY_BUTTON_RIGHT_STICK), "Tab", "Next clip"])
	hints.append([Pad.back_name(), Pad.back_name(), "Exit"])
	for one: Array in hints:
		x = UiKit.hint(_foot, FOOT, x, one[0 if pad else 1], one[2]) - 18.0


## True if it was for the replay. Everything is, while it is open.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		if not _dragging and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_moved += motion.relative
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5:
		_device = event.device
	var button := event as InputEventJoypadButton
	var key := event as InputEventKey
	if button != null and button.pressed:
		_press(button.button_index, KEY_NONE)
	elif key != null and key.pressed and not key.echo:
		_press(JOY_BUTTON_INVALID, key.physical_keycode)
	if button != null or key != null:
		get_viewport().set_input_as_handled()


func _press(button: JoyButton, key: Key) -> void:
	if button == Pad.ACCEPT or key == KEY_SPACE or key == KEY_ENTER:
		play_or_stop()
	elif button == Pad.BACK or button == JOY_BUTTON_START or key == KEY_ESCAPE:
		left.emit()
		return
	elif button == JOY_BUTTON_DPAD_UP or key == KEY_UP:
		speed = mini(speed + 1, SPEEDS.size() - 1)
	elif button == JOY_BUTTON_DPAD_DOWN or key == KEY_DOWN:
		speed = maxi(speed - 1, 0)
	elif button == JOY_BUTTON_DPAD_LEFT or button == JOY_BUTTON_DPAD_RIGHT:
		# One moment at a time.
		going = false
		at = clampf(floorf(at) + (1.0 if button == JOY_BUTTON_DPAD_RIGHT else -1.0), 0.0, frames().size() - 1.001)
	elif button == JOY_BUTTON_LEFT_SHOULDER or key == KEY_Q:
		follow(-1)
	elif button == JOY_BUTTON_RIGHT_SHOULDER or key == KEY_E:
		follow(1)
	elif button == JOY_BUTTON_X or key == KEY_C:
		next_view()
	elif button == JOY_BUTTON_Y or key == KEY_H:
		hide_words()
	elif button == JOY_BUTTON_RIGHT_STICK or key == KEY_TAB:
		next_reel()
	UiKit.tick()
	show_now()
