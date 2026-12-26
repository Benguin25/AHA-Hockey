class_name ControlsPage
extends Control
## Every key and what it does: on a keyboard and mouse, with the puck or
## without it, or as one simple list.

signal back_pressed
signal clicked

enum View { WITH_PUCK, WITHOUT_PUCK, LIST }

const TABS: Array[String] = ["With the puck", "Without the puck", "Simple list"]
const DULL := Color(0.12, 0.15, 0.20, 0.92)
const KEY := Color(0.95, 0.96, 0.98)
const EMPTY_KEY := Color(0.11, 0.14, 0.20, 0.95)
const HELP := Color(0.14, 0.27, 0.44)
const STEP := Vector2(197, 166)
const HIGH: float = 151.0
## Name, column, row, how many keys wide, and what it does with and without the puck.
const KEYS: Array[Array] = [
	["Esc", 0, 0, 1, "Pause", "Pause"],
	["1", 1, 0, 1, "Celly:\nfist pump", "Celly:\nfist pump"], ["2", 2, 0, 1, "Celly:\nair guitar", "Celly:\nair guitar"],
	["3", 3, 0, 1, "Celly:\ndance", "Celly:\ndance"], ["4", 4, 0, 1, "Celly:\nflip", "Celly:\nflip"],
	["Q", 1, 1, 1, "Toe drag", ""], ["W", 2, 1, 1, "Skate", "Skate"], ["E", 3, 1, 1, "Saucer pass", "Stick lift"],
	["R", 4, 1, 1, "New puck,\nin practice", "New puck,\nin practice"],
	["A", 1, 2, 1, "Skate", "Skate"], ["S", 2, 2, 1, "Skate", "Skate"], ["D", 3, 2, 1, "Skate", "Skate"],
	["F", 4, 2, 1, "Protect\nthe puck", "Accept\na fight"],
	["Shift", 0, 3, 1, "Sprint", "Sprint"], ["Z", 1, 3, 1, "", ""], ["X", 2, 3, 1, "", ""], ["C", 3, 3, 1, "Spin move", ""], ["V", 4, 3, 1, "", ""],
	["Ctrl", 0, 4, 1, "Skate\nbackwards", "Skate\nbackwards"], ["Space", 1, 4, 4, "Deke to the side you steer", "Poke check"]]
const NOTES: Array[String] = [
	"When a pass is coming: hold left click for a one-timer,\nright click for a one-touch pass.\nYour goalie has it: right click to pass, or he covers it.",
	"Faceoff: click right after the puck drops."]
const LIST: Array[Array] = [
	["", "With the puck", "Without the puck"],
	["W A S D", "Skate", "Skate"],
	["Shift", "Sprint", "Sprint"],
	["Ctrl", "Hold to skate backwards", "Hold to skate backwards"],
	["Mouse", "Aim shots and passes", "Aim checks"],
	["Left click", "Wrist shot. Hold for a slap shot", "Body check"],
	["Right click", "Pass. Hold for harder", "Switch player"],
	["Space", "Deke to the side you steer", "Poke check"],
	["Q", "Toe drag", ""],
	["C", "Spin move", ""],
	["E", "Saucer pass", "Stick lift"],
	["F", "Protect the puck", "Accept a fight"],
	["One-timer", "Hold left click while a pass is on its way to you", ""],
	["One-touch pass", "Right click while a pass is on its way to you", ""],
	["Goalie has it", "Right click to pass it on, or he covers it", ""],
	["1 2 3 4", "After you score: pick your celly", ""],
	["Faceoff", "Click right after the puck drops", ""],
	["R", "Practice only: get a puck", ""],
	["Esc", "Pause, or skip a camera shot", ""],
	["F11 and F1", "Fullscreen on or off, and the tuning sliders", ""]]
const ROW: float = 43.0

var view: View = View.WITH_PUCK
var _tabs: Array[Button] = []
var _sheets: Array[Control] = []


func build() -> void:
	UiKit.cover(self, Color8(11, 15, 23))
	UiKit.backdrop(self).texture = load(PictureBox.PICTURES + "controls.jpg") as Texture2D
	UiKit.cover(self, Color(UiKit.NIGHT, 0.86))
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Controls", 101, Rect2(67, 48, 600, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	var x: float = 640.0
	for i: int in TABS.size():
		var wide: float = [262.0, 304.0, 224.0][i]
		var tab: Button = UiKit.pill(stage, TABS[i], 41, Rect2(x, 68, wide, 72), DULL, Color.WHITE)
		tab.pressed.connect(func() -> void:
			clicked.emit()
			_turn_to(i))
		_tabs.append(tab)
		x += wide + 14.0
		var sheet := Control.new()
		sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(sheet)
		_sheets.append(sheet)
	var back: Button = UiKit.pill(stage, "Back", 43, Rect2(1713, 68, 140, 72), DULL, Color.WHITE)
	back.pressed.connect(func() -> void: back_pressed.emit())
	_draw_board(_sheets[0], 0)
	_draw_board(_sheets[1], 1)
	_draw_list(_sheets[2])
	_turn_to(View.WITH_PUCK)


func _turn_to(which: int) -> void:
	view = which as View
	for i: int in _tabs.size():
		var on: bool = i == which
		_sheets[i].visible = on
		UiKit.tint(_tabs[i], Color.WHITE if on else DULL, UiKit.INK if on else Color.WHITE, 40)


## Keyboard on the left, mouse on the right.
func _draw_board(sheet: Control, without: int) -> void:
	for key: Array in KEYS:
		var at := Vector2(67, 192) + Vector2(key[1], key[2]) * STEP
		_key(sheet, Rect2(at, Vector2(key[3] * STEP.x - 14.0, HIGH)), key[0], key[4 + without], [14, 14, 14, 14])
	var left: String = ["Shoot, hold\nto slap", "Body check"][without]
	var right: String = ["Pass, hold\nfor harder", "Switch\nplayer"][without]
	_key(sheet, Rect2(1152, 192, 228, 288), "Left", left, [114, 0, 0, 0], 120.0)
	_key(sheet, Rect2(1387, 192, 228, 288), "Right", right, [0, 114, 0, 0], 120.0)
	_key(sheet, Rect2(1152, 487, 463, 228), "Move the mouse", ["Aim shots and passes", "Aim checks"][without], [0, 0, 114, 114], 50.0, HORIZONTAL_ALIGNMENT_CENTER)
	var note: Label = UiKit.placed(sheet, NOTES[without], 38, Rect2(1152, 768, 710, 200), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	note.vertical_alignment = VERTICAL_ALIGNMENT_TOP


## Corners from the top left round to the bottom left.
func _key(sheet: Control, box: Rect2, name: String, help: String, corners: Array, down: float = 6.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var does: bool = help != ""
	var plate: StyleBoxFlat = UiKit.plate(sheet, box, KEY if does else EMPTY_KEY, 0.0).get_theme_stylebox("panel") as StyleBoxFlat
	plate.corner_radius_top_left = corners[0]
	plate.corner_radius_top_right = corners[1]
	plate.corner_radius_bottom_right = corners[2]
	plate.corner_radius_bottom_left = corners[3]
	var inside := Rect2(box.position + Vector2(16, down), Vector2(box.size.x - 24, 52))
	if down > 100.0:
		inside.position.x += 14.0
		inside.size.x -= 14.0
	UiKit.placed(sheet, name, 44, inside, UiKit.INK if does else Color(0.43, 0.48, 0.57), UiKit.HEAVY, align)
	if does:
		var words: Label = UiKit.placed(sheet, help, 32, Rect2(inside.position + Vector2(0, 54), Vector2(inside.size.x, 80)), HELP, UiKit.BOLD, align)
		words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		words.add_theme_constant_override("line_spacing", -5)


func _draw_list(sheet: Control) -> void:
	for i: int in LIST.size():
		var y: float = 180.0 + i * ROW
		if i % 2 == 1:
			UiKit.plate(sheet, Rect2(67, y, 1786, ROW), Color(1, 1, 1, 0.05), 0.0)
		for k: int in 3:
			UiKit.placed(sheet, LIST[i][k], 34, Rect2([87.0, 420.0, 1180.0][k], y, 760, ROW), UiKit.SOFT if i == 0 else Color.WHITE,
				UiKit.HEAVY if k == 0 else UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)


func steer(way: Vector2i) -> void:
	if way.x != 0:
		clicked.emit()
		_turn_to(posmod(view + way.x, TABS.size()))


func accept() -> void:
	back_pressed.emit()
