class_name ControlsPage
extends Control
## Every key and what it does, on one page: three short lists. Pick one and press
## what it should be instead.

signal back_pressed
signal clicked
## Some key does something else now.
signal changed

const WITH: Array[Array] = [
	[[&"shoot"], "Shoot, hold for a slap shot"], [[&"pass_puck"], "Pass, hold for harder"], [[&"stick_move"], "Deke to the side you steer"],
	[[&"toe_drag"], "Toe drag"], [[&"spin"], "Spin move"], [[&"one_hand"], "One-hand reach"], [[&"stick_lift"], "Saucer pass"], [[&"protect"], "Protect the puck"], [[AIM], "Aim"]]
const WITHOUT: Array[Array] = [
	[[&"shoot"], "Body check"], [[&"pass_puck"], "Switch player"], [[&"stick_move"], "Poke check"], [[&"stick_lift"], "Stick lift"], [[&"protect"], "Accept a fight"]]
const ALWAYS: Array[Array] = [
	[[&"skate_up", &"skate_left", &"skate_down", &"skate_right"], "Skate"], [[&"sprint"], "Sprint"], [[&"backwards"], "Skate backwards"],
	[[&"celly_1", &"celly_2", &"celly_3", &"celly_4"], "Chirp, or a celly after a goal"], [[&"call_puck"], "New practice puck"], [[&"pull_goalie"], "Pull the goalie"], [[&"power"], "Use a powerup"],
	[[&"skip_lesson"], "Skip a lesson"], [[&"next_song"], "Next song in the menus"], [[&"pause"], "Pause"]]
## The same three lists for a controller. These stay as they are.
const PAD_WITH: Array[Array] = [
	["Right stick back, then forward", "Slap shot"], ["Right stick up", "Wrist shot"], ["Right stick left or right", "Carry the puck side to side"],
	["{pass_puck}", "Pass, hold for harder"], ["{saucer}", "Saucer pass, hold for harder"], ["{toe_drag}", "Toe drag"], ["{spin}", "Spin move"], ["{one_hand}", "One-hand reach"], ["{protect}", "Protect the puck"]]
const PAD_WITHOUT: Array[Array] = [
	["Right stick", "Body check"], ["{stick_move}", "Poke check"], ["{stick_lift}", "Stick lift"], ["{pass_puck}", "Switch player"], ["{protect}", "Accept a fight"]]
const PAD_ALWAYS: Array[Array] = [
	["Left stick", "Skate and aim"], ["{sprint}", "Hold it in to sprint"], ["{backwards}", "Skate backwards"], ["D-pad", "Chirp, or a celly after a goal"],
	["{call_puck}", "New practice puck"], ["{pull_goalie}", "Pull the goalie"], ["{power}", "Use a powerup"], ["{skip_lesson}", "Skip a lesson"], ["{next_song}", "Next song in the menus"], ["{pause}", "Pause"]]
const PAD_NOTES: String = "Pass coming to you: hold the right stick back for a one-timer, {pass_puck} for a one-touch pass.   Let go of the stick without pushing it to keep the puck.\nFaceoff: flick the right stick right after the puck drops.   Fight: right stick to punch, {pass_puck} to block, {stick_move} to grab.\nBe a Pro: {pass_puck} without the puck calls for a pass, {call_puck} sends you to the bench, {stick_move} skips to your next shift."
const NOTES: String = "Pass coming to you: hold {shoot} for a one-timer, {pass_puck} for a one-touch pass.\nFaceoff: {shoot} right after the puck drops.   Your goalie has it: {pass_puck} to pass, or he covers it.\nBe a Pro: {pass_puck} without the puck calls for a pass, {call_puck} sends you to the bench, {stick_move} skips to your next shift."
## Not keys, so they never change.
const AIM: StringName = &"aim"
const RESET: StringName = &"reset"
const BACK: StringName = &"back"
const TOP: float = 312.0
const ROW: float = 62.0
const CAP: float = 48.0
## Four keys in a row have to share this much each.
const SMALL_CAP: float = 62.0
const LETTERS: int = 33
## A button of a controller needs no key round it.
const PICTURE: int = 46
const PAD_WORDS_IN: float = 150.0
const CAP_FACE := Color(0.95, 0.96, 0.98)
const CAP_EDGE := Color(0.55, 0.60, 0.69)
const CAP_FIXED := Color(0.42, 0.47, 0.56)


## Something to pick: a key in one of the lists, or a button at the top.
class Spot:
	extends RefCounted
	var action: StringName
	var box: Rect2


enum Asking { NOTHING, KEY, SWAP, RESET }

var asking: Asking = Asking.NOTHING
var _stage: Control
## Everything that is drawn again when a key changes.
var _keys: Control
var _spots: Array[Spot] = []
var _at: int = 0
var _ring: Panel
var _reset: Button
var _how: Label
var _question: Control
var _title: Label
var _words: Label
var _hint: Label
var _yes: Button
var _no: Button
var _answer: int = 0
var _action: StringName
## What he pressed that is already used.
var _code: int = 0


func build() -> void:
	UiKit.cover(self, Color8(11, 15, 23))
	UiKit.backdrop(self).texture = load(PictureBox.PICTURES + "penalties.jpg") as Texture2D
	UiKit.cover(self, Color(UiKit.NIGHT, 0.84))
	_stage = UiKit.stage(self)
	UiKit.placed(_stage, "Controls", 101, Rect2(67, 53, 600, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_how = UiKit.placed(_stage, "", 40, Rect2(400, 92, 600, 50), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_reset = UiKit.pill(_stage, "Reset to defaults", 43, Rect2(757, 680, 330, 72), Color(0.12, 0.15, 0.20, 0.92), Color.WHITE)
	_reset.pressed.connect(_choose.bind(RESET))
	var back: Button = UiKit.pill(_stage, "Back", 43, Rect2(1713, 68, 140, 72), Color(0.12, 0.15, 0.20, 0.92), Color.WHITE)
	back.pressed.connect(_choose.bind(BACK))
	_keys = Control.new()
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_keys)
	_ring = UiKit.plate(_stage, Rect2(), Color.TRANSPARENT, 0.0)
	var line: StyleBoxFlat = _ring.get_theme_stylebox("panel")
	line.draw_center = false
	line.set_border_width_all(5)
	line.set_corner_radius_all(15)
	line.border_color = UiKit.ICE
	_build_question()
	refresh()


func _build_question() -> void:
	_question = Control.new()
	_question.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_question)
	UiKit.cover(_question, Color(UiKit.NIGHT, 0.86))
	var stage: Control = UiKit.stage(_question)
	UiKit.plate(stage, Rect2(410, 330, 1100, 400), UiKit.RAISED, 0.0)
	UiKit.plate(stage, Rect2(410, 330, 10, 400), UiKit.ICE, 0.0)
	_title = UiKit.placed(stage, "", 62, Rect2(450, 360, 1020, 80), Color.WHITE, UiKit.HEAVY)
	_words = UiKit.placed(stage, "", 44, Rect2(450, 446, 1020, 130), UiKit.GOLD, UiKit.BOLD)
	_hint = UiKit.placed(stage, "Esc to cancel", 36, Rect2(450, 620, 1020, 60), UiKit.SOFT, UiKit.BOLD)
	_yes = UiKit.pill(stage, "", 44, Rect2(640, 610, 300, 76), Color.WHITE, UiKit.INK)
	_no = UiKit.pill(stage, "Cancel", 44, Rect2(980, 610, 300, 76), Color.WHITE, UiKit.INK)
	_yes.pressed.connect(_say_yes)
	_no.pressed.connect(cancel)
	_question.visible = false


## Draws the keys as they are now.
func refresh() -> void:
	for child: Node in _keys.get_children():
		_keys.remove_child(child)
		child.queue_free()
	_spots.clear()
	_reset.visible = not Pad.on
	_how.text = "Any key shows the keyboard" if Pad.on else "Click a key to change it"
	if Pad.on:
		if asking != Asking.NOTHING:
			cancel()
		_pad_list("With the puck", PAD_WITH, 67)
		_pad_list("Without it", PAD_WITHOUT, 757)
		_pad_list("Always", PAD_ALWAYS, 1262)
		var pad_notes: Label = UiKit.placed(_keys, Keys.fill(PAD_NOTES), 34, Rect2(67, 905, 1786, 150), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
		pad_notes.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_add_spot(BACK, Rect2(1713, 68, 140, 72))
		_move_ring()
		return
	_list("With the puck", WITH, 67, 222)
	_list("Without it", WITHOUT, 757, 222)
	_list("Always", ALWAYS, 1262, 288)
	var notes: Label = UiKit.placed(_keys, Keys.fill(NOTES), 36, Rect2(67, 905, 1786, 150), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	notes.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_add_spot(RESET, Rect2(_reset.position, _reset.size))
	_add_spot(BACK, Rect2(1713, 68, 140, 72))
	_move_ring()


func _pad_list(title: String, rows: Array[Array], x: float) -> void:
	UiKit.placed(_keys, title, 65, Rect2(x, TOP - 96, 600, 80), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in rows.size():
		var words: String = Keys.fill(rows[i][0])
		var wide: float = maxf(CAP, 28.0 + (load(UiKit.HEAVY) as Font).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x)
		var at := Vector2(x, TOP + i * ROW)
		if Pad.is_picture(words):
			UiKit.placed(_keys, words, PICTURE, Rect2(at, Vector2(wide, CAP)), Color.WHITE, UiKit.HEAVY)
		else:
			_draw_cap(words, at, wide, CAP_FACE)
		UiKit.placed(_keys, rows[i][1], 38, Rect2(at.x + maxf(wide + 18.0, PAD_WORDS_IN), at.y, 640, CAP), Color.WHITE, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)


func _draw_cap(words: String, at: Vector2, wide: float, tint: Color) -> void:
	var edge: Panel = UiKit.plate(_keys, Rect2(at + Vector2(0, 5), Vector2(wide, CAP)), CAP_EDGE, 0.0)
	var face: Panel = UiKit.plate(_keys, Rect2(at, Vector2(wide, CAP)), tint, 0.0)
	for part: Panel in [edge, face]:
		(part.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(11)
	Hud._fit(UiKit.placed(_keys, words, LETTERS, Rect2(at, Vector2(wide, CAP)), UiKit.INK, UiKit.HEAVY), wide - 10.0)


## Words start this far in, or past the widest key if that is further.
func _list(title: String, rows: Array[Array], x: float, words_in: float) -> void:
	UiKit.placed(_keys, title, 65, Rect2(x, TOP - 96, 600, 80), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in rows.size():
		var actions: Array = rows[i][0]
		var at := Vector2(x, TOP + i * ROW)
		for action: StringName in actions:
			at.x += _cap(action, at, actions.size() > 1) + 9.0
		var words: String = rows[i][1]
		if actions.size() > 1 and actions[0] == &"skate_up" and Keys.arrows_skate():
			words += ", arrows too"
		UiKit.placed(_keys, words, 38, Rect2(maxf(x + words_in, at.x + 8.0), at.y, 640, CAP), Color.WHITE, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)


## Draws one key and says how wide it is.
func _cap(action: StringName, at: Vector2, small: bool) -> float:
	var words: String = "Mouse" if action == AIM else Keys.named(action)
	var needs: float = 28.0 + (load(UiKit.HEAVY) as Font).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x
	var wide: float = maxf(CAP, minf(needs, SMALL_CAP if small else 210.0))
	var fixed: bool = action in [AIM, &"pause"]
	_draw_cap(words, at, wide, CAP_FIXED if fixed else CAP_FACE)
	if not fixed:
		var box := Rect2(at, Vector2(wide, CAP))
		var button: Button = UiKit.clear_button(_keys, "%s: %s" % [Keys.WORDS[action], words], box)
		var which: int = _spots.size()
		button.pressed.connect(_choose.bind(action, which))
		button.mouse_entered.connect(_point_at.bind(which))
		_add_spot(action, box)
	return wide


func _add_spot(action: StringName, box: Rect2) -> void:
	var spot := Spot.new()
	spot.action = action
	spot.box = box
	_spots.append(spot)


func _point_at(which: int) -> void:
	if which != _at and asking == Asking.NOTHING:
		_at = which
		_move_ring()
		UiKit.tick()


func _move_ring() -> void:
	_at = clampi(_at, 0, _spots.size() - 1)
	var box: Rect2 = _spots[_at].box.grow(7.0)
	_ring.position = box.position
	_ring.size = box.size
	(_ring.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(40 if _spots[_at].action in [RESET, BACK] else 15)


# ---- changing one ----

func _choose(action: StringName, which: int = -1) -> void:
	if asking != Asking.NOTHING:
		return
	if which >= 0:
		_at = which
		_move_ring()
	if action == BACK:
		back_pressed.emit()
		return
	clicked.emit()
	if action == RESET:
		_ask(Asking.RESET, "Reset to defaults?", "Every key goes back to what it was at first.", "Reset")
		return
	_action = action
	_ask(Asking.KEY, "Press a key or mouse button", "for: %s" % Keys.WORDS[action])


func _ask(what: Asking, title: String, words: String, yes: String = "") -> void:
	asking = what
	_question.visible = true
	_title.text = title
	_words.text = words
	Hud._fit(_words, 1000.0, 44)
	_hint.visible = yes == ""
	_yes.visible = yes != ""
	_no.visible = yes != ""
	_yes.text = yes
	_answer = 0
	_show_answer()


func _show_answer() -> void:
	UiKit.tint(_yes, Color.WHITE if _answer == 0 else Color(0.18, 0.22, 0.29), UiKit.INK if _answer == 0 else Color.WHITE, 40)
	UiKit.tint(_no, Color.WHITE if _answer == 1 else Color(0.18, 0.22, 0.29), UiKit.INK if _answer == 1 else Color.WHITE, 40)


func _say_yes() -> void:
	clicked.emit()
	if asking == Asking.RESET:
		Keys.reset()
	else:
		Keys.put(_action, _code)
	_done()


func _done() -> void:
	asking = Asking.NOTHING
	_question.visible = false
	refresh()
	changed.emit()


## True if there was a question to take back.
func cancel() -> bool:
	if asking == Asking.NOTHING:
		return false
	asking = Asking.NOTHING
	_question.visible = false
	return true


## Whatever he presses next is the new key, before anything else can take it.
func _input(event: InputEvent) -> void:
	if asking != Asking.KEY or not is_visible_in_tree():
		return
	if event is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	var code: int = Keys.code_of(event)
	if code != 0:
		take(code)


func take(code: int) -> void:
	if code == KEY_ESCAPE:
		cancel()
		return
	var why: String = Keys.refusal(_action, code)
	if why != "":
		_words.text = why + "\nTry another."
		Hud._fit(_words, 1000.0, 44)
		return
	var other: StringName = Keys.owner_of(_action, code)
	if other != &"":
		_code = code
		_ask(Asking.SWAP, "%s is already used" % Keys.name_of(code),
			"It is on: %s.\nSwap, and that one gets %s." % [Keys.WORDS[other], Keys.named(_action)], "Swap")
		return
	Keys.put(_action, code)
	clicked.emit()
	_done()


# ---- arrow keys ----

func steer(way: Vector2i) -> void:
	if asking != Asking.NOTHING:
		if way.x != 0 and _yes.visible:
			_answer = 1 if way.x > 0 else 0
			_show_answer()
			UiKit.tick()
		return
	var from: Vector2 = _spots[_at].box.get_center()
	var best: int = -1
	var least: float = INF
	for i: int in _spots.size():
		var gap: Vector2 = _spots[i].box.get_center() - from
		var ahead: float = gap.dot(Vector2(way))
		if i == _at or ahead < 4.0:
			continue
		# Straight ahead before nearby.
		var off: float = ahead + absf(gap.dot(Vector2(way.y, way.x))) * 3.0
		if off < least:
			least = off
			best = i
	if best >= 0:
		_point_at(best)


func accept() -> void:
	if asking == Asking.NOTHING:
		_choose(_spots[_at].action, _at)
	elif asking != Asking.KEY:
		if _answer == 0:
			_say_yes()
		else:
			clicked.emit()
			cancel()
