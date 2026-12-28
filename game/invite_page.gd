class_name InvitePage
extends Control
## The invite to copy and send if you host, or a box to type or paste one into if
## you join. The host also waits here until his first friend is in. The same invite is for all of them.

signal main_pressed
## What is in the box, once he wants to join with it.
signal entered(words: String)
signal other_pressed
signal next_pressed
signal back_pressed

var _title: Label
var _field: Label
var _box: LineEdit
var _main: Button
var _next: Button
var _status: Label
var _other: Button
var _ring: ButtonRing
var _was_in: bool = false
## The last invite he tried.
var _tried: String = ""


func build(picture: String) -> void:
	UiKit.cover(self, Color8(11, 15, 23))
	UiKit.backdrop(self).texture = load(PictureBox.PICTURES + picture + ".jpg") as Texture2D
	UiKit.cover(self, Color(UiKit.NIGHT, 0.68))
	var stage: Control = UiKit.stage(self)
	_title = UiKit.placed(stage, "", 125, Rect2(160, 262, 1600, 140), Color.WHITE, UiKit.HEAVY)
	_field = UiKit.placed(stage, "", 48, Rect2(408, 468, 772, 120), Color.WHITE, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_build_box(stage)
	_main = UiKit.pill(stage, "", 67, Rect2(1220, 468, 292, 120), Color.WHITE, UiKit.INK, 0)
	_next = UiKit.pill(stage, "Next", 80, Rect2(1536, 468, 240, 120), Color.WHITE, UiKit.INK, 0)
	_status = UiKit.placed(stage, "", 43, Rect2(260, 622, 1400, 160), UiKit.SOFT)
	_status.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_other = UiKit.pill(stage, "", 41, Rect2(610, 812, 700, 72), Color(0.12, 0.15, 0.20, 0.92), Color.WHITE)
	var back: Button = UiKit.pill(stage, "Back", 41, Rect2(67, 955, 150, 72), Color(0.12, 0.15, 0.20, 0.92), Color.WHITE)
	_ring = ButtonRing.new(stage)
	_ring.add(_main)
	_ring.add(_next)
	_ring.add(_other, 40)
	_ring.add(back, 40)
	_main.pressed.connect(_press_main)
	_next.pressed.connect(func() -> void: next_pressed.emit())
	_other.pressed.connect(func() -> void: other_pressed.emit())
	back.pressed.connect(func() -> void: back_pressed.emit())


func _build_box(stage: Control) -> void:
	_box = LineEdit.new()
	_box.position = Vector2(408, 468)
	_box.size = Vector2(792, 120)
	_box.focus_mode = Control.FOCUS_CLICK
	# A click takes hold of all of it, so that pasting replaces an old one.
	_box.select_all_on_focus = true
	_box.clear_button_enabled = true
	_box.add_theme_font_override("font", load(UiKit.BOLD) as Font)
	_box.add_theme_font_size_override("font_size", 48)
	_box.add_theme_color_override("font_placeholder_color", UiKit.SOFT)
	for state: String in ["normal", "focus"]:
		var line: StyleBoxFlat = UiKit.panel(Color(0.04, 0.06, 0.10, 0.88), 0.0, 28.0)
		line.set_border_width_all(5)
		line.border_color = Color.WHITE if state == "normal" else UiKit.ICE
		_box.add_theme_stylebox_override(state, line)
	_box.text_changed.connect(func(_words: String) -> void: _name_main())
	_box.text_submitted.connect(func(_words: String) -> void: _press_main())
	_box.visible = false
	stage.add_child(_box)


## An empty box is filled with what he copied first.
func _press_main() -> void:
	if not _box.visible:
		main_pressed.emit()
		return
	if _wants_paste():
		_fill_box()
	_box.release_focus()
	_tried = _box.text
	entered.emit(_box.text)


func _fill_box() -> void:
	_box.text = DisplayServer.clipboard_get().strip_edges()
	_name_main()


## A controller cannot empty the box, so after a try it pastes again.
func _wants_paste() -> bool:
	return _box.text.strip_edges() == "" or Pad.on and _box.text == _tried


func _name_main() -> void:
	_main.text = "Paste" if _wants_paste() else "Join"


## The controller was picked up, or put down.
func name_keys() -> void:
	if _box.visible:
		_name_main()


## Ctrl+V works without a click in the box first.
func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and _box.visible and event.is_action_pressed(&"ui_paste"):
		_fill_box()
		get_viewport().set_input_as_handled()


## A box for an invite, instead of one to copy.
func ask(title: String, hint: String, other: String, status: String) -> void:
	_box.placeholder_text = hint
	say(title, "", "", true, other, status, false, true)
	_name_main()


## No words for a button leave it out. With a friend in there is Next too, and room for more.
func say(title: String, field: String, button: String, can_press: bool, other: String, status: String, is_in: bool = false, asks: bool = false) -> void:
	_title.text = title
	_field.text = field
	_status.text = status
	_main.text = button
	_main.disabled = not can_press
	_main.modulate.a = 1.0 if can_press else 0.4
	_other.text = other
	_field.visible = not asks
	# Hidden for a moment it would lose the cursor while he types.
	_box.visible = asks
	_main.visible = true
	_next.visible = is_in
	_other.visible = other != ""
	if is_in and not _was_in and is_visible_in_tree():
		_ring.open(_next)
	else:
		_ring.refresh(_next if is_in else _main)
	_was_in = is_in


func open() -> void:
	_ring.open(_next if _next.visible else _main)


func steer(way: Vector2i) -> void:
	_ring.steer(way)


func accept() -> void:
	_ring.accept()
