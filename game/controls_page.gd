class_name ControlsPage
extends Control
## Every key and what it does, on one page: three short lists.

signal back_pressed

const WITH: Array[Array] = [
	["Left click", "Shoot, hold for a slap shot"], ["Right click", "Pass, hold for harder"], ["Space", "Deke to the side you steer"],
	["Q", "Toe drag"], ["C", "Spin move"], ["E", "Saucer pass"], ["F", "Protect the puck"]]
const WITHOUT: Array[Array] = [
	["Left click", "Body check"], ["Right click", "Switch player"], ["Space", "Poke check"], ["E", "Stick lift"], ["F", "Accept a fight"]]
const ALWAYS: Array[Array] = [
	["W A S D", "Skate"], ["Shift", "Sprint"], ["Ctrl", "Skate backwards"], ["Mouse", "Aim"], ["1 2 3 4", "Celly after a goal"],
	["R", "New practice puck"], ["Esc", "Pause"]]
const NOTES: String = "Pass coming to you: hold left click for a one-timer, right click for a one-touch pass.\nFaceoff: click right after the puck drops.   Your goalie has it: right click to pass, or he covers it.\nBe a Pro: right click without the puck calls for a pass, R sends you to the bench, Space skips to your next shift."
const TOP: float = 310.0
const ROW: float = 82.0
const CAP: float = 58.0
const CAP_FACE := Color(0.95, 0.96, 0.98)
const CAP_EDGE := Color(0.55, 0.60, 0.69)


func build() -> void:
	UiKit.cover(self, Color8(11, 15, 23))
	UiKit.backdrop(self).texture = load(PictureBox.PICTURES + "penalties.jpg") as Texture2D
	UiKit.cover(self, Color(UiKit.NIGHT, 0.84))
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Controls", 101, Rect2(67, 53, 600, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	var back: Button = UiKit.pill(stage, "Back", 43, Rect2(1713, 68, 140, 72), Color(0.12, 0.15, 0.20, 0.92), Color.WHITE)
	back.pressed.connect(func() -> void: back_pressed.emit())
	_list(stage, "With the puck", WITH, 67, 222)
	_list(stage, "Without it", WITHOUT, 757, 222)
	_list(stage, "Always", ALWAYS, 1262, 288)
	var notes: Label = UiKit.placed(stage, NOTES, 38, Rect2(67, 890, 1786, 150), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	notes.vertical_alignment = VERTICAL_ALIGNMENT_TOP


## Words start this far in, past the widest key.
func _list(stage: Control, title: String, rows: Array[Array], x: float, words_in: float) -> void:
	UiKit.placed(stage, title, 65, Rect2(x, TOP - 100, 600, 80), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in rows.size():
		var keys: String = rows[i][0]
		var at := Vector2(x, TOP + i * ROW)
		# "W A S D" is four keys, "Left click" is one.
		var each: PackedStringArray = keys.split(" ") if keys.length() == 7 and keys[1] == " " else PackedStringArray([keys])
		for key: String in each:
			var wide: float = maxf(CAP, 32.0 + (load(UiKit.HEAVY) as Font).get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x)
			var edge: Panel = UiKit.plate(stage, Rect2(at + Vector2(0, 5), Vector2(wide, CAP)), CAP_EDGE, 0.0)
			var face: Panel = UiKit.plate(stage, Rect2(at, Vector2(wide, CAP)), CAP_FACE, 0.0)
			for part: Panel in [edge, face]:
				(part.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(11)
			UiKit.placed(stage, key, 38, Rect2(at, Vector2(wide, CAP)), UiKit.INK, UiKit.HEAVY)
			at.x += wide + 9.0
		UiKit.placed(stage, rows[i][1], 42, Rect2(x + words_in, at.y, 640, CAP), Color.WHITE, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)


func steer(_way: Vector2i) -> void:
	pass


func accept() -> void:
	back_pressed.emit()
