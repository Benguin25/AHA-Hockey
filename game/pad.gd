class_name Pad
extends RefCounted
## A controller: what its buttons do and what they are called. Whatever was touched last,
## it or the keyboard and mouse, is what the screen talks about.

enum Make { XBOX, PLAYSTATION }

## A trigger is written as this plus its axis.
const TRIGGER: int = 100
## A trigger counts as pressed from here.
const TRIGGER_AT: float = 0.4
const SONY: int = 0x054c
const SONY_NAMES: Array[String] = ["ps3", "ps4", "ps5", "sony", "playstation", "dualsense", "dualshock"]
const ACCEPT: JoyButton = JOY_BUTTON_A
## With the toe drag button held. The touchpad, or View where there is none.
const PULL: Array[JoyButton] = [JOY_BUTTON_TOUCHPAD, JOY_BUTTON_BACK]
const BACK: JoyButton = JOY_BUTTON_B
const SPRINT: JoyButton = JOY_BUTTON_LEFT_STICK

## Skating, sprinting, aiming, shooting and dekes are on the sticks: see LocalInput.
const BUTTONS: Dictionary[StringName, int] = {
	&"pass_puck": TRIGGER + JOY_AXIS_TRIGGER_RIGHT,
	&"backwards": TRIGGER + JOY_AXIS_TRIGGER_LEFT,
	&"stick_move": JOY_BUTTON_RIGHT_SHOULDER,
	&"toe_drag": JOY_BUTTON_LEFT_SHOULDER,
	&"stick_lift": JOY_BUTTON_A,
	&"one_hand": JOY_BUTTON_B,
	&"call_puck": JOY_BUTTON_X,
	&"protect": JOY_BUTTON_Y,
	&"power": JOY_BUTTON_RIGHT_STICK,
	&"celly_1": JOY_BUTTON_DPAD_LEFT,
	&"celly_2": JOY_BUTTON_DPAD_UP,
	&"celly_3": JOY_BUTTON_DPAD_DOWN,
	&"celly_4": JOY_BUTTON_DPAD_RIGHT,
	&"skip_lesson": JOY_BUTTON_BACK,
	&"next_song": JOY_BUTTON_Y,
	&"pause": JOY_BUTTON_START,
}
const STICKS: Dictionary[StringName, String] = {
	&"skate": "Left stick", &"skate_up": "Left stick up", &"skate_left": "left", &"skate_down": "Left stick down", &"skate_right": "right",
	&"aim": "Left stick", &"shoot": "Right stick", &"deke": "Right stick"}
## In words. The pictures in assets/fonts/Buttons.ttf (tools/make_button_font.py) are in the same order.
const NAMES: Dictionary[int, Array] = {
	JOY_BUTTON_A: ["A", "X"], JOY_BUTTON_B: ["B", "Circle"], JOY_BUTTON_X: ["X", "Square"], JOY_BUTTON_Y: ["Y", "Triangle"],
	JOY_BUTTON_BACK: ["View", "Create"], JOY_BUTTON_START: ["Menu", "Options"],
	JOY_BUTTON_LEFT_STICK: ["LS click", "L3"], JOY_BUTTON_RIGHT_STICK: ["RS click", "R3"],
	JOY_BUTTON_LEFT_SHOULDER: ["LB", "L1"], JOY_BUTTON_RIGHT_SHOULDER: ["RB", "R1"],
	JOY_BUTTON_DPAD_UP: ["Up", "Up"], JOY_BUTTON_DPAD_DOWN: ["Down", "Down"], JOY_BUTTON_DPAD_LEFT: ["Left", "Left"], JOY_BUTTON_DPAD_RIGHT: ["Right", "Right"],
	TRIGGER + JOY_AXIS_TRIGGER_LEFT: ["LT", "L2"], TRIGGER + JOY_AXIS_TRIGGER_RIGHT: ["RT", "R2"]}

const FIRST_PICTURE: int = 0xE100
const PICTURES_EACH: int = 32

## He is playing with it right now.
static var on: bool = false
static var make: Make = Make.XBOX


static func event_of(code: int) -> InputEvent:
	if code >= TRIGGER:
		var pull := InputEventJoypadMotion.new()
		pull.device = -1
		pull.axis = (code - TRIGGER) as JoyAxis
		pull.axis_value = 1.0
		return pull
	var button := InputEventJoypadButton.new()
	button.device = -1
	button.button_index = code as JoyButton
	return button


## Every controller there is right now.
static func plugged() -> Array[int]:
	var found: Array[int] = []
	for device: int in Input.get_connected_joypads():
		if Input.is_joy_known(device):
			found.append(device)
	return found


static func make_of(device: int) -> Make:
	return make_from(Input.get_joy_name(device), int(Input.get_joy_info(device).get("vendor_id", 0)))


static func make_from(name: String, vendor: int) -> Make:
	if vendor == SONY:
		return Make.PLAYSTATION
	for word: String in SONY_NAMES:
		if word in name.to_lower():
			return Make.PLAYSTATION
	return Make.XBOX


## A picture of the button, as one letter: UiKit puts the font with them behind all others.
static func name_of(code: int) -> String:
	return String.chr(FIRST_PICTURE + make * PICTURES_EACH + NAMES.keys().find(code))


## Nothing but a picture.
static func is_picture(words: String) -> bool:
	return words.length() == 1 and words.unicode_at(0) >= FIRST_PICTURE and words.unicode_at(0) < FIRST_PICTURE + PICTURES_EACH * Make.size()


## The same with the names of the buttons, for tests and anything that is read out.
static func in_words(words: String) -> String:
	for i: int in NAMES.size():
		for which: int in Make.size():
			words = words.replace(String.chr(FIRST_PICTURE + which * PICTURES_EACH + i), NAMES.values()[i][which])
	return words


## What goes one step back in the menus.
static func back_name() -> String:
	return name_of(BACK) if on else "Esc"


## What does this, or nothing if a controller cannot.
static func named(action: StringName) -> String:
	if STICKS.has(action):
		return STICKS[action]
	if action == &"sprint":
		return name_of(SPRINT)
	if action == &"spin":
		# A quick one. Held down he skates backwards.
		return "Tap " + name_of(BUTTONS[&"backwards"])
	if action == &"accept":
		return name_of(ACCEPT)
	if action == &"pull_goalie":
		return "%s + %s" % [name_of(BUTTONS[&"toe_drag"]), ["View", "Touchpad"][make]]
	if action == &"saucer":
		return name_of(BUTTONS[&"stick_move"])
	return name_of(BUTTONS[action]) if BUTTONS.has(action) else ""
