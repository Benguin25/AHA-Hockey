class_name InvitePage
extends Control
## One box in the middle: the invite to send if you host, or a place to paste
## one if you join. The host also waits here until his friend is in.

signal main_pressed
signal other_pressed
signal next_pressed
signal back_pressed

var _title: Label
var _field: Label
var _main: Button
var _next: Button
var _status: Label
var _other: Button
var _ring: ButtonRing


func build(picture: String) -> void:
	UiKit.cover(self, Color8(11, 15, 23))
	UiKit.backdrop(self).texture = load(PictureBox.PICTURES + picture + ".jpg") as Texture2D
	UiKit.cover(self, Color(UiKit.NIGHT, 0.68))
	var stage: Control = UiKit.stage(self)
	_title = UiKit.placed(stage, "", 125, Rect2(160, 262, 1600, 140), Color.WHITE, UiKit.HEAVY)
	_field = UiKit.placed(stage, "", 48, Rect2(408, 468, 792, 120), UiKit.SOFT)
	var line: StyleBoxFlat = UiKit.panel(Color(0.04, 0.06, 0.10, 0.88))
	line.set_border_width_all(5)
	line.border_color = Color.WHITE
	_field.add_theme_stylebox_override("normal", line)
	_main = UiKit.pill(stage, "", 67, Rect2(1220, 468, 292, 120), Color.WHITE, UiKit.INK, 0)
	_next = UiKit.pill(stage, "Next", 80, Rect2(810, 468, 300, 120), Color.WHITE, UiKit.INK, 0)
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
	_main.pressed.connect(func() -> void: main_pressed.emit())
	_next.pressed.connect(func() -> void: next_pressed.emit())
	_other.pressed.connect(func() -> void: other_pressed.emit())
	back.pressed.connect(func() -> void: back_pressed.emit())


## No words for a button leave it out. With the friend in there is only Next.
func say(title: String, field: String, button: String, can_press: bool, other: String, status: String, is_in: bool = false) -> void:
	_title.text = title
	_field.text = field
	_status.text = status
	_main.text = button
	_main.disabled = not can_press
	_main.modulate.a = 1.0 if can_press else 0.4
	_other.text = other
	_field.visible = not is_in
	_main.visible = not is_in
	_next.visible = is_in
	_other.visible = other != "" and not is_in
	_ring.refresh(_next if is_in else _main)


func open() -> void:
	_ring.open(_next if _next.visible else _main)


func steer(way: Vector2i) -> void:
	_ring.steer(way)


func accept() -> void:
	_ring.accept()
