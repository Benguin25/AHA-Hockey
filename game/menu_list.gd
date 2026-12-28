class_name MenuList
extends Control
## Settings as one list down the left, over a full-screen picture of the setting
## you are on. Up and down moves, left and right changes it.

signal clicked
## The last line was pressed: start the game, or go back.
signal finished
signal back_pressed

const PICTURES := "res://assets/menu/"
const LEFT: float = 101.0
const WIDE: float = 744.0
const TOP: float = 219.0
const ROW: float = 101.0
## Room for the value.
const VALUE: float = 260.0
## All the lines together never take more than this.
const TALL: float = 640.0
## The arrows never move, so you can click one again and again. The value stands between them.
const ON_AT: float = LEFT + WIDE - 60.0
const ARROW: float = 60.0
const FADE_TIME: float = 0.4
const DIM := Color(0.82, 0.82, 0.82)
const RESTING := Color(1, 1, 1, 0.55)
const OFF := Color(0.6, 0.65, 0.75, 0.30)


class Row:
	extends RefCounted
	var words: String
	var help: String
	var picture: String
	## What it is set to now, as text. Empty for a line that opens something.
	var value: Callable
	## Changes it, one step this way. A line that opens something ignores the way.
	var turn: Callable
	## Whether it counts right now. Greyed out and skipped when not. Always does if empty.
	var usable: Callable

	func _init(p_words: String, p_picture: String, p_help: String, p_value: Callable, p_turn: Callable) -> void:
		words = p_words
		picture = p_picture
		help = p_help
		value = p_value
		turn = p_turn

	func works() -> bool:
		return not usable.is_valid() or usable.call()


## The same as rows.size() on the last line.
var line: int = 0
## Somebody else sets these: nothing to click but the last line, and the list goes
## to whatever he changes.
var watching: bool = false
var _rows: Array[Row] = []
var _names: Array[Label] = []
var _values: Array[Label] = []
var _photos: Array[TextureRect] = []
var _arrows: Array[Label] = []
var _arrow_buttons: Array[Button] = []
var _last: Label
var _big: Label
var _help: Label
var _fade: Tween
var _opened_at: int = 0
var _row: float = ROW
var _back_at: float = 0.0
## Only on a list whose last line goes on instead of back.
var _back_key: Label


func build(title: String, rows: Array[Row], last_words: String, value_wide: float = VALUE) -> void:
	_rows = rows
	_back_at = ON_AT - value_wide - ARROW
	_row = minf(ROW, TALL / rows.size())
	UiKit.cover(self, Color8(11, 15, 23))
	for row: Row in rows:
		var photo: TextureRect = UiKit.backdrop(self)
		photo.modulate = Color(DIM, 0.0)
		_photos.append(photo)
	var dark: Color = UiKit.NIGHT
	UiKit.fade(self, Rect2(), Vector2.RIGHT, Vector2(0.30, 0), Color(dark, 0.94), Color(dark, 0.10), Vector2(0.78, 0))
	UiKit.fade(self, Rect2(), Vector2.DOWN, Vector2(0, 0.6), Color(dark, 0.0), Color(dark, 0.8))
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, title, 101, Rect2(LEFT, 77, 1000, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in rows.size():
		var box := Rect2(LEFT, TOP + i * _row, WIDE, _row)
		_names.append(UiKit.placed(stage, rows[i].words, 65, box, Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
		_values.append(UiKit.placed(stage, "", 65, Rect2(_back_at + ARROW, box.position.y, value_wide, _row), Color.WHITE, UiKit.HEAVY))
		var button: Button = UiKit.clear_button(stage, rows[i].words, box.grow_individual(20, 0, 20, 0))
		button.mouse_entered.connect(_hover.bind(i))
		button.pressed.connect(func() -> void:
			if not watching and rows[i].works():
				_go_to(i)
				accept())
	for i: int in 2:
		var spot := Rect2(_back_at if i == 0 else ON_AT, TOP, ARROW, _row)
		_arrows.append(UiKit.placed(stage, "\u2039" if i == 0 else "\u203a", 65, spot, Color.WHITE, UiKit.HEAVY))
		# On top of the line's own button, which always goes forward.
		var button: Button = UiKit.clear_button(stage, "Back" if i == 0 else "Forward", spot)
		button.pressed.connect(func() -> void: steer(Vector2i(-1 if i == 0 else 1, 0)))
		_arrow_buttons.append(button)
	var below: float = TOP + rows.size() * _row + 40
	_last = UiKit.placed(stage, last_words, 96, Rect2(LEFT, below, 400, 110), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_last.pivot_offset = Vector2(0, 55)
	var last_button: Button = UiKit.clear_button(stage, last_words, Rect2(LEFT - 20, below, 440, 110))
	last_button.mouse_entered.connect(_hover.bind(rows.size()))
	last_button.pressed.connect(func() -> void:
		if watching:
			clicked.emit()
			finished.emit()
			return
		_go_to(rows.size())
		accept())
	if last_words not in ["Back", "Leave"]:
		var back: Button = UiKit.pill(stage, "Back", 43, Rect2(1713, 68, 140, 72), Color(0.12, 0.15, 0.20, 0.92), Color.WHITE)
		back.pressed.connect(func() -> void: back_pressed.emit())
		_back_key = UiKit.placed(stage, "", 38, Rect2(1553, 68, 150, 72), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		name_keys()
	_big = UiKit.placed(stage, "", 180, Rect2(819, 766, 1000, 180), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	_help = UiKit.placed(stage, "", 46, Rect2(619, 950, 1200, 60), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func open(p_line: int) -> void:
	line = p_line
	_opened_at = Time.get_ticks_msec()
	for i: int in _rows.size():
		_photos[i].texture = load(PICTURES + _rows[i].picture + ".jpg") as Texture2D
		_photos[i].modulate.a = 1.0 if i == mini(line, _rows.size() - 1) else 0.0
	refresh()


## The controller was picked up, or put down.
func name_keys() -> void:
	if _back_key != null:
		_back_key.text = Pad.back_name()


func close() -> void:
	for photo: TextureRect in _photos:
		photo.texture = null


func refresh() -> void:
	var moved: bool = false
	for i: int in _rows.size():
		var before: String = _values[i].text
		_values[i].text = _rows[i].value.call()
		# A preset changes several lines at once. The first one says it all.
		if watching and not moved and before != "" and _values[i].text != before:
			moved = true
			if i != line:
				_go_to.call_deferred(i)
		_names[i].modulate = OFF if not _rows[i].works() else Color.WHITE if i == line else RESTING
		_values[i].modulate = _names[i].modulate
	var on_row: bool = line < _rows.size()
	var chosen: String = _values[line].text if on_row else ""
	for i: int in 2:
		_arrows[i].visible = chosen != "" and not watching and _rows[line].works()
		_arrow_buttons[i].visible = _arrows[i].visible
		if on_row:
			_arrows[i].position.y = TOP + line * _row
			_arrow_buttons[i].position.y = TOP + line * _row
	_last.modulate = RESTING if on_row and not watching else Color.WHITE
	_last.scale = Vector2.ONE * (1.0 if on_row else 1.08)
	_big.text = chosen
	_help.text = _rows[line].help if on_row else ""


## A mouse that was already lying there when the screen opened picks nothing.
func _hover(to: int) -> void:
	if not watching and Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC and (to >= _rows.size() or _rows[to].works()):
		_go_to(to)


func _go_to(to: int) -> void:
	if to == line:
		return
	line = to
	UiKit.tick()
	refresh()
	if line >= _rows.size():
		return
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_parallel()
	for i: int in _photos.size():
		_fade.tween_property(_photos[i], "modulate:a", 1.0 if i == line else 0.0, FADE_TIME)


func steer(way: Vector2i) -> void:
	if watching:
		return
	if way.y != 0:
		var to: int = posmod(line + way.y, _rows.size() + 1)
		while to < _rows.size() and not _rows[to].works():
			to = posmod(to + way.y, _rows.size() + 1)
		_go_to(to)
	elif line < _rows.size() and _values[line].text != "":
		UiKit.tick()
		_rows[line].turn.call(way.x)


func accept() -> void:
	if watching:
		return
	# A line with a value only turns it. The others open something.
	if line < _rows.size() and _values[line].text != "":
		UiKit.tick()
	else:
		clicked.emit()
	if line < _rows.size():
		_rows[line].turn.call(1)
	else:
		finished.emit()
