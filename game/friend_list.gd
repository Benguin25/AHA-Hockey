class_name FriendList
extends Control
## Your friends under each other: the crest, the name, what he is doing and one button.

signal pressed(who: Friend)
signal pointed(row: int)

const HIGH: float = 96.0
const BUTTON := Vector2(150, 60)
const GREY := Color(1, 1, 1, 0.12)
const OFF := Color(0.36, 0.40, 0.47)


## One line of it.
class Line:
	extends RefCounted
	var who: Friend
	var words: String
	var dot: Color
	## What pressing it does, or nothing.
	var button: String
	var bright: bool
	var spins: bool

	func _init(p_who: Friend, p_button: String = "", p_bright: bool = false) -> void:
		who = p_who
		words = who.words()
		button = p_button
		bright = p_bright
		dot = OFF if not who.is_on() else UiKit.GOLD if who.doing in [Friend.Doing.PLAYING, Friend.Doing.GUEST] else UiKit.GREEN


class Drawn:
	extends RefCounted
	var box: Control
	var back: Panel
	var crest: TextureRect
	var name: Label
	var dot: Panel
	var words: Label
	var button: Button
	var spinner: Spinner


var lines: Array[Line] = []
## Which one Enter would press. -1 for none.
var at: int = -1
var _drawn: Array[Drawn] = []
var _first: int = 0
var _more: Label


func build(box: Rect2, rows: int) -> void:
	position = box.position
	size = box.size
	mouse_filter = Control.MOUSE_FILTER_PASS
	for i: int in rows:
		_drawn.append(_build_line(i))
	_more = UiKit.placed(self, "", 26, Rect2(28, rows * HIGH + 4, box.size.x - 56, 34), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)


func _build_line(i: int) -> Drawn:
	var line := Drawn.new()
	line.box = Control.new()
	line.box.position.y = i * HIGH
	line.box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line.box)
	line.back = UiKit.round_off(UiKit.plate(line.box, Rect2(8, 4, size.x - 16, HIGH - 8), Color(1, 1, 1, 0.10), 0.0), 10)
	line.crest = UiKit.picture(line.box, null, Rect2(24, 16, 64, 64))
	line.name = UiKit.placed(line.box, "", 38, Rect2(108, 10, 0, 44), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	line.dot = UiKit.round_off(UiKit.plate(line.box, Rect2(108, 64, 14, 14), Color.WHITE, 0.0), 7)
	line.words = UiKit.placed(line.box, "", 27, Rect2(132, 54, 0, 34), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	line.button = UiKit.pill(line.box, "", 32, Rect2(size.x - BUTTON.x - 24, 18, BUTTON.x, BUTTON.y), GREY, Color.WHITE, 8)
	line.button.mouse_entered.connect(func() -> void: pointed.emit(_first + i))
	line.button.pressed.connect(func() -> void:
		pointed.emit(_first + i)
		press())
	line.spinner = Spinner.put(line.box, Vector2(size.x - BUTTON.x - 56, 48), 36)
	return line


func fill(p_lines: Array[Line]) -> void:
	# He stays on the same friend when others come and go.
	var chosen: Friend = lines[at].who if at >= 0 and at < lines.size() else null
	lines = p_lines
	if chosen != null:
		at = mini(at, lines.size() - 1)
		for i: int in lines.size():
			if lines[i].who == chosen:
				at = i
	_show()


func go_to(row: int) -> void:
	at = clampi(row, -1, lines.size() - 1)
	_show()


func chosen() -> Friend:
	return lines[at].who if at >= 0 and at < lines.size() else null


func press() -> void:
	if at >= 0 and at < lines.size() and lines[at].button != "":
		pressed.emit(lines[at].who)


func _show() -> void:
	var rows: int = _drawn.size()
	if at >= 0:
		_first = clampi(_first, at - rows + 1, at)
	_first = clampi(_first, 0, maxi(lines.size() - rows, 0))
	for i: int in rows:
		var line: Drawn = _drawn[i]
		var from: Line = lines[_first + i] if _first + i < lines.size() else null
		line.box.visible = from != null
		if from == null:
			continue
		var on: bool = _first + i == at
		line.back.visible = on
		line.crest.texture = League.club(from.who.club).crest
		line.crest.modulate.a = 1.0 if from.who.is_on() else 0.4
		line.name.text = from.who.name
		line.name.modulate.a = 1.0 if from.who.is_on() else 0.6
		line.words.text = from.words
		var room: float = size.x - 132.0 - 24.0 - (BUTTON.x + 12.0 if from.button != "" else 0.0) - (50.0 if from.spins else 0.0)
		UiKit.shrink(line.words, room, 27)
		(line.dot.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = from.dot
		line.button.visible = from.button != ""
		line.button.text = from.button
		var bright: bool = on or from.bright
		UiKit.tint(line.button, Color.WHITE if bright else GREY, UiKit.INK if bright else Color.WHITE, 8)
		line.spinner.visible = from.spins
	var hidden: int = lines.size() - rows
	_more.text = "and %d more" % hidden if hidden > 0 and _first == 0 else ""


## The wheel moves the list.
func roll(way: int) -> void:
	at = -1
	_first = clampi(_first + way, 0, maxi(lines.size() - _drawn.size(), 0))
	_show()
