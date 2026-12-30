class_name LocalInput
extends Node
## Reads keyboard and mouse, or a controller, into a SkaterInput. The only place that
## knows about devices. Which key is which is up to Keys, and which button to Pad.

## He picked up the controller, or went back to the keyboard and mouse.
signal device_changed

## Held for as long as they are down, but only if they were pressed in the game
## and not on something in front of it.
const PRESSES: Array[StringName] = [&"shoot", &"pass_puck", &"stick_move", &"stick_lift", &"toe_drag", &"spin", &"one_hand"]
## Held whenever they are down.
const HOLDS: Array[StringName] = [&"skate_up", &"skate_left", &"skate_down", &"skate_right", &"sprint", &"backwards", &"protect",
	&"call_puck", &"pull_goalie", &"power", &"celly_1", &"celly_2", &"celly_3", &"celly_4"]
const PAD_FILE: String = "res://tuning/pad.tres"
## What only can be, besides the number of one controller.
const ANY: int = -2
const KEYS: int = -1
const NOTHING: int = -3
## The mouse has to move this many pixels at once to count, and a stick this far.
const MOUSE_WAKES: float = 3.0
const STICK_WAKES: float = 0.5

## Cursor in view coordinates, tracked from mouse events.
var cursor := Vector2.ZERO
## What the right stick means now. Set before every read.
var play: SkillStick.Play = SkillStick.Play.PUCK
## He attacks down the screen, so a shot is up and then down. Set before every read.
var down_ice: bool = false
## What the four celly keys do.
var cellies: Array[int] = [1, 2, 3, 4]

## With two people here each has one thing to play with, and never hears the other's.
var only: int = ANY:
	set(value):
		if value == only:
			return
		only = value
		_axes.clear()
		_pulled.clear()
		_running = false
		forget()
## Whether the screen names the keys of what this one touches last. Not in the middle of a
## game for two.
var tells: bool = true

var _down: Dictionary[StringName, bool] = {}
## Remembers a press so quick it starts and ends between two ticks, on any key.
var _tapped: Dictionary[StringName, bool] = {}
var _switch_pressed: bool = false
## Which of the four chirps was asked for, or -1.
var _chirp: int = -1
var _tuning: PadTuning = load(PAD_FILE) as PadTuning
var _skill := SkillStick.new(_tuning)
var _device: int = -1
var _axes: Dictionary[int, float] = {}
## Triggers that are down: they tell about every bit they move.
var _pulled: Dictionary[int, bool] = {}
## The left stick is pushed in. He sprints for exactly that long.
var _running: bool = false
## Seconds backwards has been held, and ticks a spin is still asked for.
var _back_for: float = 0.0
var _spin_ticks: int = 0


func _ready() -> void:
	cursor = get_viewport().get_mouse_position()
	Input.joy_connection_changed.connect(_on_pad_plugged)


func _on_pad_plugged(device: int, connected: bool) -> void:
	if connected or device != (only if only >= 0 else _device):
		return
	_axes.clear()
	_pulled.clear()
	_down.clear()
	_running = false
	if only == ANY:
		_use_pad(false)


## What this one is, in words.
func holds() -> String:
	if only == NOTHING:
		return "PLUG IN A CONTROLLER"
	if only == KEYS:
		return "KEYBOARD AND MOUSE"
	return "%s CONTROLLER" % ["XBOX", "PLAYSTATION"][Pad.make_of(only)]


func on_pad() -> bool:
	return Pad.on if only == ANY else only != KEYS


## The controller touched last, or -1.
func last_pad() -> int:
	return _device if Pad.on else -1


func _is_mine(event: InputEvent) -> bool:
	if only == ANY:
		return true
	var pad: bool = event is InputEventJoypadButton or event is InputEventJoypadMotion
	return event.device == only if pad else only == KEYS


static func _counts(event: InputEvent) -> bool:
	return event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventJoypadMotion


func _unhandled_input(event: InputEvent) -> void:
	if not _counts(event) or not _is_mine(event):
		return
	var pull := event as InputEventJoypadMotion
	if pull != null and _pulled.get(pull.axis, false):
		# Still the same press.
		return
	var pressed: bool = event.is_pressed() if pull == null else pull.axis_value >= Pad.TRIGGER_AT
	if pull != null and pressed:
		_pulled[pull.axis] = true
	if not pressed:
		return
	for action: StringName in PRESSES + HOLDS:
		if event.is_action_pressed(action):
			_tapped[action] = true
			_down[action] = true
			_switch_pressed = _switch_pressed or action == &"pass_puck"
	var button := event as InputEventJoypadButton
	if button != null and button.button_index == Pad.SPRINT:
		_running = true


func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		cursor = motion.position
		if motion.relative.length() > MOUSE_WAKES:
			_use_pad(false)
	if not _counts(event):
		return
	_notice_device(event)
	if not _is_mine(event):
		return
	var pull := event as InputEventJoypadMotion
	if pull != null:
		if only >= 0 or pull.device == _device or _device < 0:
			_axes[pull.axis] = pull.axis_value
		if pull.axis_value < Pad.TRIGGER_AT:
			_pulled.erase(pull.axis)
	var button := event as InputEventJoypadButton
	if button != null and button.button_index == Pad.SPRINT and not button.pressed:
		_running = false
	# Releases are caught here so letting go over the tuning panel still counts.
	for action: StringName in PRESSES:
		if event.is_action_released(action):
			_down.erase(action)


func _notice_device(event: InputEvent) -> void:
	if not tells:
		return
	var stick := event as InputEventJoypadMotion
	if stick != null and absf(stick.axis_value) < STICK_WAKES:
		return
	if event is InputEventJoypadButton or stick != null:
		if event.device != _device:
			_device = event.device
			if only == ANY:
				_axes.clear()
			Pad.make = Pad.make_of(_device)
			if Pad.on:
				device_changed.emit()
		_use_pad(true)
	elif event.is_pressed():
		_use_pad(false)


func _use_pad(on: bool) -> void:
	if Pad.on == on or not tells:
		return
	Pad.on = on
	device_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_down.clear()
		_running = false


## Drops what was pressed in the menu, so it does not become a shot or a pass.
func forget() -> void:
	_down.clear()
	_tapped.clear()
	_switch_pressed = false
	_chirp = -1
	_skill.forget()


## True once per press of the switch button.
func take_switch() -> bool:
	var pressed: bool = _switch_pressed
	_switch_pressed = false
	return pressed


## The same for the four chirps: 0 to 3, or -1.
func take_chirp() -> int:
	var pressed: int = _chirp
	_chirp = -1
	return pressed


func _is_on(action: StringName) -> bool:
	return _tapped.has(action) or (_down.has(action) if action in PRESSES else _is_held(action))


func _is_held(action: StringName) -> bool:
	if only == ANY:
		return Input.is_action_pressed(action)
	if only == KEYS:
		for code: int in Keys.now[action]:
			if Input.is_mouse_button_pressed(-code as MouseButton) if code < 0 else Input.is_physical_key_pressed(code as Key):
				return true
		return false
	var code: int = Pad.BUTTONS.get(action, -1)
	if code >= Pad.TRIGGER:
		return Input.get_joy_axis(only, (code - Pad.TRIGGER) as JoyAxis) >= Pad.TRIGGER_AT
	return code >= 0 and Input.is_joy_button_pressed(only, code as JoyButton)


## Where the left stick points on the screen, 0 to 1 long.
func left_stick() -> Vector2:
	var at := Vector2(_axes.get(JOY_AXIS_LEFT_X, 0.0), _axes.get(JOY_AXIS_LEFT_Y, 0.0))
	if at.length() < _tuning.dead:
		return Vector2.ZERO
	return at.normalized() * minf((at.length() - _tuning.dead) / (1.0 - _tuning.dead), 1.0)


func pad_tuning() -> PadTuning:
	return _tuning


## Keys are relative to the attack direction, so up always skates up the screen.
func read(aim: Vector3, attack_dir: float) -> SkaterInput:
	var input := SkaterInput.new()
	var keys := Vector2(int(_is_on(&"skate_right")) - int(_is_on(&"skate_left")), int(_is_on(&"skate_down")) - int(_is_on(&"skate_up")))
	input.move = keys.limit_length(1.0) * -attack_dir
	input.aim = aim
	input.sprint = _is_on(&"sprint")
	input.shoot = _is_on(&"shoot")
	input.pass_puck = _is_on(&"pass_puck")
	input.deke = _is_on(&"stick_move")
	input.toe_drag = _is_on(&"toe_drag")
	input.spin = _is_on(&"spin")
	input.one_hand = _is_on(&"one_hand")
	input.backward = _is_on(&"backwards")
	input.saucer = _is_on(&"stick_lift")
	input.protect = _is_on(&"protect")
	# Once a press, however long it is held.
	input.call_puck = _tapped.has(&"call_puck")
	input.pull_goalie = _is_on(&"pull_goalie") or on_pad() and _pulls()
	input.power = _is_on(&"power")
	# That was not for the puck.
	input.toe_drag = input.toe_drag and not input.pull_goalie
	for i: int in cellies.size():
		if _is_on("celly_%d" % (i + 1)):
			input.celly = cellies[i]
		if _tapped.has("celly_%d" % (i + 1)):
			_chirp = i
	if on_pad():
		_add_sticks(input, attack_dir)
	_tapped.clear()
	return input


## Both buttons at once, like in Chel.
func _pulls() -> bool:
	var pad: int = only if only >= 0 else _device
	if pad < 0 or not Input.is_joy_button_pressed(pad, Pad.BUTTONS[&"toe_drag"] as JoyButton):
		return false
	for button: JoyButton in Pad.PULL:
		if Input.is_joy_button_pressed(pad, button):
			return true
	return false


## Let go of backwards quickly enough with the puck and it was a spin.
func _tap_to_spin(input: SkaterInput) -> void:
	if input.backward:
		_back_for += MatchSim.DT
	elif _back_for > 0.0:
		if _back_for <= _tuning.spin_tap and play == SkillStick.Play.PUCK:
			_spin_ticks = _tuning.flick_ticks
		_back_for = 0.0
	input.spin = input.spin or _spin_ticks > 0
	_spin_ticks = maxi(_spin_ticks - 1, 0)


func _add_sticks(input: SkaterInput, attack_dir: float) -> void:
	var left: Vector2 = left_stick()
	if input.move == Vector2.ZERO:
		input.move = left * -attack_dir
	_tap_to_spin(input)
	input.sprint = input.sprint or _running
	_skill.read(Vector2(_axes.get(JOY_AXIS_RIGHT_X, 0.0), _axes.get(JOY_AXIS_RIGHT_Y, 0.0)), play, MatchSim.DT, down_ice)
	input.shoot = input.shoot or _skill.shoot
	input.keep_puck = _skill.keep
	if play == SkillStick.Play.PUCK:
		# He dekes by hand with the stick, so this button is free for a saucer pass.
		input.saucer = input.saucer or input.deke
		input.deke = false
		# Left and right of the screen, until LocalPlayer knows which way he faces.
		input.hands = _skill.across
