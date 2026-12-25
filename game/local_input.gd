class_name LocalInput
extends Node
## Reads keyboard and mouse into a SkaterInput. The only place that knows about
## devices. Bindings are data so they can be changed later.

const BINDINGS: Dictionary[StringName, Array] = {
	&"skate_up": [KEY_W, KEY_UP],
	&"skate_down": [KEY_S, KEY_DOWN],
	&"skate_left": [KEY_A, KEY_LEFT],
	&"skate_right": [KEY_D, KEY_RIGHT],
	&"sprint": [KEY_SHIFT],
	&"call_puck": [KEY_R],
	&"tuning_panel": [KEY_F1],
	&"fullscreen": [KEY_F11],
	&"free_mouse": [KEY_ESCAPE],
}

## Cursor in view coordinates, tracked from mouse events.
var cursor := Vector2.ZERO

var _shoot_down: bool = false
## Remembers a click so quick it starts and ends between two ticks.
var _shoot_pressed: bool = false
var _call_pressed: bool = false


func _ready() -> void:
	cursor = get_viewport().get_mouse_position()


static func register_bindings() -> void:
	for action: StringName in BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in BINDINGS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
		_shoot_down = true
		_shoot_pressed = true
	elif event.is_action_pressed(&"call_puck"):
		_call_pressed = true


func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		cursor = motion.position
	# Releases are caught here so letting go over the tuning panel still counts.
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		_shoot_down = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_shoot_down = false


## Keys are relative to the attack direction, so W always skates up the screen.
func read(aim: Vector3, attack_dir: float) -> SkaterInput:
	var input := SkaterInput.new()
	var keys: Vector2 = Input.get_vector(&"skate_left", &"skate_right", &"skate_up", &"skate_down")
	input.move = keys * -attack_dir
	input.aim = aim
	input.sprint = Input.is_action_pressed(&"sprint")
	input.shoot = _shoot_down or _shoot_pressed
	input.call_puck = _call_pressed
	_shoot_pressed = false
	_call_pressed = false
	return input
