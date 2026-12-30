class_name NameBox
extends Control
## Asks for a name on top of whatever is on the screen. Type it, or turn left and right
## through a few ideas, which is all a controller needs.

signal clicked
signal named(words: String)
signal removed
signal closed

const WIDE: float = 900.0
const TALL: float = 470.0
const FIELD: float = 92.0
const GREY := Color(1, 1, 1, 0.12)

enum Spot { FIELD, SAVE, REMOVE, CANCEL }

var _title: Label
var _help: Label
var _field: LineEdit
var _buttons: Dictionary[Spot, Button] = {}
var _ideas: PackedStringArray = []
var _idea: int = -1
var _at: Spot = Spot.FIELD
var _opened_at: int = 0


func build(letters: int) -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.cover(self, Color(UiKit.NIGHT, 0.82))
	var stage: Control = UiKit.stage(self)
	var at := Vector2(960.0 - WIDE * 0.5, 540.0 - TALL * 0.5)
	var back: Panel = UiKit.plate(stage, Rect2(at, Vector2(WIDE, TALL)), Color8(16, 23, 38), 0.0)
	(back.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(14)
	_title = UiKit.placed(stage, "", 66, Rect2(at + Vector2(50, 28), Vector2(WIDE - 100, 80)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_help = UiKit.placed(stage, "", 32, Rect2(at + Vector2(50, 106), Vector2(WIDE - 100, 76)), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_field = LineEdit.new()
	_field.position = at + Vector2(130, 200)
	_field.size = Vector2(WIDE - 260, FIELD)
	_field.max_length = letters
	_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.focus_mode = Control.FOCUS_CLICK
	_field.add_theme_font_override("font", load(UiKit.HEAVY) as Font)
	_field.add_theme_font_size_override("font_size", 54)
	_field.text_submitted.connect(func(_words: String) -> void: _save())
	_field.focus_entered.connect(func() -> void: _go_to(Spot.FIELD))
	stage.add_child(_field)
	for way: int in [-1, 1]:
		var box := Rect2(at + Vector2(50 if way < 0 else WIDE - 120, 200), Vector2(70, FIELD))
		UiKit.placed(stage, "\u2039" if way < 0 else "\u203a", 70, box, Color.WHITE, UiKit.HEAVY)
		UiKit.clear_button(stage, "Another idea", box).pressed.connect(func() -> void: _turn(way))
	for which: Spot in [Spot.SAVE, Spot.REMOVE, Spot.CANCEL]:
		var button: Button = UiKit.pill(stage, "", 42, Rect2(0, at.y + 352, 240, 80), GREY, Color.WHITE, 8)
		button.mouse_entered.connect(func() -> void:
			if Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC:
				_go_to(which))
		button.pressed.connect(func() -> void:
			_go_to(which)
			accept())
		_buttons[which] = button


## remove is what the button that deletes says, or nothing.
func ask(title: String, help: String, words: String, ideas: PackedStringArray, save: String, remove: String = "", cancel: String = "Cancel") -> void:
	_title.text = title
	_help.text = help
	_field.text = words
	_ideas = ideas
	_idea = -1
	_buttons[Spot.SAVE].text = save
	_buttons[Spot.REMOVE].text = remove
	_buttons[Spot.CANCEL].text = cancel
	_buttons[Spot.REMOVE].visible = remove != ""
	var x: float = 960.0 - WIDE * 0.5 + 50.0
	for which: Spot in [Spot.SAVE, Spot.REMOVE, Spot.CANCEL]:
		if _buttons[which].visible:
			_buttons[which].position.x = x
			x += 256.0
	_opened_at = Time.get_ticks_msec()
	visible = true
	_at = Spot.FIELD
	_refresh()
	if not Pad.on and is_inside_tree():
		_field.grab_focus()
		_field.select_all()


## Longer lines need smaller letters.
func take_letters(most: int, size_of_them: int) -> void:
	_field.max_length = most
	_field.add_theme_font_size_override("font_size", size_of_them)


func say(help: String) -> void:
	_help.text = help


func _refresh() -> void:
	for which: Spot in _buttons:
		UiKit.tint(_buttons[which], Color.WHITE if which == _at else GREY, UiKit.INK if which == _at else Color.WHITE, 8)
	var box: StyleBoxFlat = UiKit.panel(Color(1, 1, 1, 0.08), 0.0, 8.0)
	box.set_corner_radius_all(8)
	box.set_border_width_all(4 if _at == Spot.FIELD else 0)
	box.border_color = UiKit.ICE
	for state: String in ["normal", "focus"]:
		_field.add_theme_stylebox_override(state, box)


func _go_to(which: Spot) -> void:
	if which == _at:
		return
	_at = which
	if _at != Spot.FIELD and _field.has_focus():
		_field.release_focus()
	UiKit.tick()
	_refresh()


func _turn(way: int) -> void:
	if _ideas.is_empty():
		return
	_idea = posmod(_idea + way, _ideas.size()) if _idea >= 0 else 0 if way > 0 else _ideas.size() - 1
	_field.text = _ideas[_idea]
	UiKit.tick()


func _save() -> void:
	clicked.emit()
	if _field.has_focus():
		_field.release_focus()
	named.emit(_field.text)


func steer(way: Vector2i) -> void:
	if _at == Spot.FIELD:
		if way.x != 0:
			_turn(way.x)
		else:
			_go_to(Spot.SAVE)
	elif way.y != 0:
		_go_to(Spot.FIELD)
	else:
		var there: Array[Spot] = []
		for which: Spot in _buttons:
			if _buttons[which].visible:
				there.append(which)
		_go_to(there[posmod(there.find(_at) + way.x, there.size())])


func accept() -> void:
	match _at:
		Spot.FIELD, Spot.SAVE:
			_save()
		Spot.REMOVE:
			clicked.emit()
			removed.emit()
		Spot.CANCEL:
			clicked.emit()
			cancel()


## True if it was open.
func cancel() -> bool:
	if not visible:
		return false
	shut()
	closed.emit()
	return true


func shut() -> void:
	if _field.has_focus():
		_field.release_focus()
	visible = false
