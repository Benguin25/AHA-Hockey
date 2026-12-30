class_name Keys
extends RefCounted
## Which key or mouse button does what, and what to call it on the screen. The
## player can change all of it except Escape. The sim never hears about any of this.

## A code is a Key, or a MouseButton with a minus in front. The first one of an
## action is the one that is shown and changed. The arrow keys come along until
## something else takes them.
const USUAL: Dictionary[StringName, Array] = {
	&"skate_up": [KEY_W, KEY_UP],
	&"skate_left": [KEY_A, KEY_LEFT],
	&"skate_down": [KEY_S, KEY_DOWN],
	&"skate_right": [KEY_D, KEY_RIGHT],
	&"sprint": [KEY_SHIFT],
	&"backwards": [KEY_CTRL],
	&"shoot": [-MOUSE_BUTTON_LEFT],
	&"pass_puck": [-MOUSE_BUTTON_RIGHT],
	&"stick_move": [KEY_SPACE],
	&"toe_drag": [KEY_Q],
	&"spin": [KEY_C],
	&"one_hand": [KEY_X],
	&"stick_lift": [KEY_E],
	&"protect": [KEY_F],
	&"call_puck": [KEY_R],
	&"pull_goalie": [KEY_G],
	&"power": [KEY_T],
	&"celly_1": [KEY_1],
	&"celly_2": [KEY_2],
	&"celly_3": [KEY_3],
	&"celly_4": [KEY_4],
	&"skip_lesson": [KEY_TAB],
	&"next_song": [KEY_N],
}
const WORDS: Dictionary[StringName, String] = {
	&"skate_up": "Skate up", &"skate_left": "Skate left", &"skate_down": "Skate down", &"skate_right": "Skate right",
	&"sprint": "Sprint", &"backwards": "Skate backwards", &"shoot": "Shoot and body check", &"pass_puck": "Pass and switch player",
	&"stick_move": "Deke and poke check", &"toe_drag": "Toe drag", &"spin": "Spin move", &"one_hand": "One-hand reach", &"stick_lift": "Saucer pass and stick lift",
	&"protect": "Protect the puck and accept a fight", &"call_puck": "New practice puck and go to the bench", &"pull_goalie": "Pull the goalie", &"power": "Use a powerup",
	&"celly_1": "Celly 1", &"celly_2": "Celly 2", &"celly_3": "Celly 3", &"celly_4": "Celly 4",
	&"skip_lesson": "Skip a lesson", &"next_song": "Next song",
}
const SKATE: Array[StringName] = [&"skate_up", &"skate_left", &"skate_down", &"skate_right"]
## Only the menus listen to this one, so it never gets in the way of the others.
const IN_MENUS: StringName = &"next_song"
## These always do the same thing, so nobody can lock himself out.
const FIXED: Dictionary[StringName, Key] = {&"pause": KEY_ESCAPE, &"tuning_panel": KEY_F1, &"fullscreen": KEY_F11}
const FIXED_WORDS: Dictionary[int, String] = {
	KEY_ESCAPE: "Esc always opens the pause.", KEY_F1: "F1 is taken by the tuning panel.", KEY_F11: "F11 is taken by full screen.",
	KEY_META: "Windows keeps that key for itself."}
## What moves around the menus.
const MENU_KEYS: Array[int] = [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
const MOUSE: Dictionary[int, String] = {
	MOUSE_BUTTON_LEFT: "Left click", MOUSE_BUTTON_RIGHT: "Right click", MOUSE_BUTTON_MIDDLE: "Middle click",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5"}
const SIGNS: Dictionary[int, String] = {
	KEY_QUOTELEFT: "`", KEY_MINUS: "-", KEY_EQUAL: "=", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_BACKSLASH: "\\",
	KEY_SEMICOLON: ";", KEY_APOSTROPHE: "'", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_KP_ENTER: "Num Enter"}
const LAST_LETTER: int = 0xffff
const SECTION: String = "keys"

static var now: Dictionary[StringName, Array] = _usual()


static func _usual() -> Dictionary[StringName, Array]:
	return USUAL.duplicate(true)


## Nobody took an arrow key for something else.
static func arrows_skate() -> bool:
	for action: StringName in SKATE:
		if USUAL[action][1] not in now[action]:
			return false
	return true


## Tells Godot. Call after anything changes.
static func use() -> void:
	for action: StringName in FIXED:
		_listen(action, [FIXED[action]])
	for action: StringName in now:
		_listen(action, now[action])


static func _listen(action: StringName, codes: Array) -> void:
	if InputMap.has_action(action):
		# Or a key that is down right now would never count as let go.
		Input.action_release(action)
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action, Pad.TRIGGER_AT)
	for code: int in codes:
		InputMap.action_add_event(action, _event(code))
	if Pad.BUTTONS.has(action):
		InputMap.action_add_event(action, Pad.event_of(Pad.BUTTONS[action]))


static func _event(code: int) -> InputEvent:
	if code < 0:
		var click := InputEventMouseButton.new()
		click.button_index = -code as MouseButton
		return click
	var key := InputEventKey.new()
	key.physical_keycode = code as Key
	return key


static func reset() -> void:
	now = _usual()
	use()


static func is_usual() -> bool:
	return now == USUAL


## What was just pressed, or 0 for anything else.
static func code_of(event: InputEvent) -> int:
	var click := event as InputEventMouseButton
	if click != null:
		return -click.button_index if click.pressed else 0
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return 0
	return key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode


## Why this key cannot be used for that, or nothing.
static func refusal(action: StringName, code: int) -> String:
	if FIXED_WORDS.has(code):
		return FIXED_WORDS[code]
	if code < 0 and not MOUSE.has(-code):
		return "The wheel can't be held down, so it can't be used."
	if code == 0 or code == KEY_UNKNOWN:
		return "The game doesn't know that key."
	if action == IN_MENUS and (code < 0 or code in MENU_KEYS):
		return "%s already does something in the menus." % name_of(code)
	return ""


## What else this key does, or nothing.
static func owner_of(action: StringName, code: int) -> StringName:
	for other: StringName in now:
		if other != action and (other == IN_MENUS) == (action == IN_MENUS) and code in now[other]:
			return other
	return &""


## Puts an action on this key. Whatever was there gets the old one.
static func put(action: StringName, code: int) -> void:
	var mine: Array = now[action]
	var old: int = mine[0]
	var other: StringName = owner_of(action, code)
	if other != &"":
		now[other][now[other].find(code)] = old
	elif code in mine:
		mine[mine.find(code)] = old
	mine[0] = code
	use()


# ---- on the screen ----

static func name_of(code: int) -> String:
	if code < 0:
		return MOUSE.get(-code, "Mouse %d" % -code)
	# What is printed on this keyboard in that place.
	var printed: Key = code as Key
	if DisplayServer.get_name() != "headless":
		printed = DisplayServer.keyboard_get_label_from_physical(printed)
	var words: String = SIGNS.get(int(printed), OS.get_keycode_string(printed))
	return words.replace("Kp ", "Num ") if words != "" else "Key %d" % code


## The same move on a different button of the keyboard, or none of its own there.
const SAME: Dictionary[StringName, StringName] = {&"deke": &"stick_move", &"saucer": &"stick_lift"}


static func named(action: StringName) -> String:
	if Pad.on:
		return Pad.named(action)
	return "Esc" if action == &"pause" else name_of(now[action][0])


## Puts the names of the keys in: "{shoot} to shoot" gives "Left click to shoot".
## {skate} is all four at once.
static func fill(words: String) -> String:
	var skate: PackedStringArray = []
	for action: StringName in SKATE:
		skate.append(named(action))
	words = words.replace("{skate}", Pad.named(&"skate") if Pad.on else " ".join(skate)).replace("{pause}", named(&"pause"))
	words = words.replace("{hold_shoot}", "Hold the right stick back" if Pad.on else "Hold {shoot}")
	words = words.replace("{hold_sprint}", "Hold it in" if Pad.on else "Hold {sprint}")
	words = words.replace("{press_draw}", "Flick the right stick or press {pass_puck}" if Pad.on else "Press {shoot} or {pass_puck}")
	words = words.replace("{press_shoot}", "Push the right stick" if Pad.on else "Press {shoot}")
	words = words.replace("{aim}", Pad.named(&"aim") if Pad.on else "Mouse").replace("{skip}", Pad.named(&"accept") if Pad.on else "Click")
	for move: StringName in SAME:
		words = words.replace("{%s}" % move, Pad.named(move) if Pad.on else "{%s}" % SAME[move])
	for action: StringName in now:
		var mark: String = "{%s}" % action
		var at: int = words.find(mark)
		while at >= 0:
			var name: String = named(action)
			var before: String = words.left(at).strip_edges(false)
			# In the middle of a sentence it is "left click".
			if (Pad.STICKS.has(action) if Pad.on else now[action][0] < 0) and before != "" and before.right(1) not in [".", "!", "?"] and words[at - 1] != "\n":
				name = name.to_lower()
			words = words.left(at) + name + words.substr(at + mark.length())
			at = words.find(mark)
	return words


# ---- kept ----

static func write(file: ConfigFile) -> void:
	for action: StringName in now:
		file.set_value(SECTION, action, now[action])


## Anything that makes no sense and all of it goes back to how it was at first.
static func read(file: ConfigFile) -> void:
	now = _usual()
	for action: StringName in USUAL:
		if not file.has_section_key(SECTION, action):
			continue
		var kept: Variant = file.get_value(SECTION, action)
		if not _good(action, kept):
			now = _usual()
			break
		now[action] = (kept as Array).duplicate()
	for action: StringName in now:
		for code: int in now[action]:
			if owner_of(action, code) != &"":
				now = _usual()
				use()
				return
	use()


static func _good(action: StringName, kept: Variant) -> bool:
	if not kept is Array or (kept as Array).size() != USUAL[action].size():
		return false
	var seen: Array[int] = []
	for code: Variant in kept as Array:
		if not code is int or int(code) in seen or refusal(action, int(code)) != "":
			return false
		# Letters are below the first, and keys like Shift are between the other two.
		if int(code) > LAST_LETTER and (int(code) < KEY_SPECIAL or int(code) >= KEY_SPECIAL * 2):
			return false
		seen.append(int(code))
	return true
