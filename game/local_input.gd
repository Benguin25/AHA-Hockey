class_name LocalInput
extends Node
## Reads keyboard and mouse into a SkaterInput. The only place that knows about
## devices. Which key is which is up to Keys.

## Held for as long as they are down, but only if they were pressed in the game
## and not on something in front of it.
const PRESSES: Array[StringName] = [&"shoot", &"pass_puck", &"stick_move", &"stick_lift", &"toe_drag", &"spin"]
## Held whenever they are down.
const HOLDS: Array[StringName] = [&"skate_up", &"skate_left", &"skate_down", &"skate_right", &"sprint", &"backwards", &"protect",
	&"call_puck", &"celly_1", &"celly_2", &"celly_3", &"celly_4"]

## Cursor in view coordinates, tracked from mouse events.
var cursor := Vector2.ZERO

var _down: Dictionary[StringName, bool] = {}
## Remembers a press so quick it starts and ends between two ticks, on any key.
var _tapped: Dictionary[StringName, bool] = {}
var _switch_pressed: bool = false


func _ready() -> void:
	cursor = get_viewport().get_mouse_position()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	for action: StringName in PRESSES + HOLDS:
		if event.is_action_pressed(action):
			_tapped[action] = true
			_down[action] = true
			_switch_pressed = _switch_pressed or action == &"pass_puck"


func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		cursor = motion.position
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	# Releases are caught here so letting go over the tuning panel still counts.
	for action: StringName in PRESSES:
		if event.is_action_released(action):
			_down.erase(action)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_down.clear()


## Drops what was pressed in the menu, so it does not become a shot or a pass.
func forget() -> void:
	_down.clear()
	_tapped.clear()
	_switch_pressed = false


## True once per press of the switch button.
func take_switch() -> bool:
	var pressed: bool = _switch_pressed
	_switch_pressed = false
	return pressed


func _is_on(action: StringName) -> bool:
	return _tapped.has(action) or (_down.has(action) if action in PRESSES else Input.is_action_pressed(action))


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
	input.backward = _is_on(&"backwards")
	input.saucer = _is_on(&"stick_lift")
	input.protect = _is_on(&"protect")
	# Once a press, however long it is held.
	input.call_puck = _tapped.has(&"call_puck")
	for i: int in Celly.COUNT:
		if _is_on("celly_%d" % (i + 1)):
			input.celly = i + 1
	_tapped.clear()
	return input
