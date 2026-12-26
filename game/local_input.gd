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
	&"stick_move": [KEY_SPACE],
	&"toe_drag": [KEY_Q],
	&"spin": [KEY_C],
	&"backwards": [KEY_CTRL],
	&"stick_lift": [KEY_E],
	&"protect": [KEY_F],
	&"call_puck": [KEY_R],
	&"celly_1": [KEY_1],
	&"celly_2": [KEY_2],
	&"celly_3": [KEY_3],
	&"celly_4": [KEY_4],
	&"skip_lesson": [KEY_TAB],
	&"tuning_panel": [KEY_F1],
	&"fullscreen": [KEY_F11],
	&"pause": [KEY_ESCAPE],
}

## Cursor in view coordinates, tracked from mouse events.
var cursor := Vector2.ZERO

var _shoot_down: bool = false
## Remembers a click so quick it starts and ends between two ticks.
var _shoot_pressed: bool = false
var _call_pressed: bool = false
var _pass_down: bool = false
var _pass_pressed: bool = false
var _move_pressed: bool = false
var _lift_pressed: bool = false
var _toe_pressed: bool = false
var _spin_pressed: bool = false
var _switch_pressed: bool = false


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
	elif click != null and click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
		_pass_down = true
		_pass_pressed = true
		_switch_pressed = true
	elif event.is_action_pressed(&"call_puck"):
		_call_pressed = true
	elif event.is_action_pressed(&"stick_move"):
		_move_pressed = true
	elif event.is_action_pressed(&"stick_lift"):
		_lift_pressed = true
	elif event.is_action_pressed(&"toe_drag"):
		_toe_pressed = true
	elif event.is_action_pressed(&"spin"):
		_spin_pressed = true


func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		cursor = motion.position
	# Releases are caught here so letting go over the tuning panel still counts.
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		_shoot_down = false
	if click != null and click.button_index == MOUSE_BUTTON_RIGHT and not click.pressed:
		_pass_down = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_shoot_down = false
		_pass_down = false


## Drops clicks made in the menu, so they do not become a shot or a pass.
func forget() -> void:
	_shoot_down = false
	_shoot_pressed = false
	_pass_down = false
	_pass_pressed = false
	_move_pressed = false
	_lift_pressed = false
	_toe_pressed = false
	_spin_pressed = false
	_switch_pressed = false
	_call_pressed = false


## True once per press of the switch button.
func take_switch() -> bool:
	var pressed: bool = _switch_pressed
	_switch_pressed = false
	return pressed


## Keys are relative to the attack direction, so W always skates up the screen.
func read(aim: Vector3, attack_dir: float) -> SkaterInput:
	var input := SkaterInput.new()
	var keys: Vector2 = Input.get_vector(&"skate_left", &"skate_right", &"skate_up", &"skate_down")
	input.move = keys * -attack_dir
	input.aim = aim
	input.sprint = Input.is_action_pressed(&"sprint")
	input.shoot = _shoot_down or _shoot_pressed
	input.pass_puck = _pass_down or _pass_pressed
	input.deke = Input.is_action_pressed(&"stick_move") or _move_pressed
	input.toe_drag = Input.is_action_pressed(&"toe_drag") or _toe_pressed
	input.spin = Input.is_action_pressed(&"spin") or _spin_pressed
	input.backward = Input.is_action_pressed(&"backwards")
	input.saucer = Input.is_action_pressed(&"stick_lift") or _lift_pressed
	input.protect = Input.is_action_pressed(&"protect")
	input.call_puck = _call_pressed
	for i: int in Celly.COUNT:
		if Input.is_action_pressed("celly_%d" % (i + 1)):
			input.celly = i + 1
	_pass_pressed = false
	_move_pressed = false
	_lift_pressed = false
	_toe_pressed = false
	_spin_pressed = false
	_shoot_pressed = false
	_call_pressed = false
	return input
