class_name MenuList
extends Control
## Settings as one list down the left, over a full-screen picture of the setting
## you are on. Up and down moves, left and right changes it.

signal clicked
## The last line was pressed: start the game, or go back.
signal finished

const PICTURES := "res://assets/menu/"
const LEFT: float = 101.0
const WIDE: float = 744.0
const TOP: float = 219.0
const ROW: float = 101.0
## All the lines together never take more than this.
const TALL: float = 640.0
const FADE_TIME: float = 0.4
const DIM := Color(0.82, 0.82, 0.82)
const RESTING := Color(1, 1, 1, 0.55)


class Row:
	extends RefCounted
	var words: String
	var help: String
	var picture: String
	## What it is set to now, as text. Empty for a line that opens something.
	var value: Callable
	## Changes it, one step this way. A line that opens something ignores the way.
	var turn: Callable

	func _init(p_words: String, p_picture: String, p_help: String, p_value: Callable, p_turn: Callable) -> void:
		words = p_words
		picture = p_picture
		help = p_help
		value = p_value
		turn = p_turn


## The same as rows.size() on the last line.
var line: int = 0
var _rows: Array[Row] = []
var _names: Array[Label] = []
var _values: Array[Label] = []
var _photos: Array[TextureRect] = []
var _arrows: Array[Label] = []
var _last: Label
var _big: Label
var _help: Label
var _fade: Tween
var _opened_at: int = 0
var _row: float = ROW


func build(title: String, rows: Array[Row], last_words: String) -> void:
	_rows = rows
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
		_values.append(UiKit.placed(stage, "", 65, Rect2(box.position, Vector2(WIDE - 48, _row)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT))
		var button: Button = UiKit.clear_button(stage, rows[i].words, box.grow_individual(20, 0, 20, 0))
		button.mouse_entered.connect(_hover.bind(i))
		button.pressed.connect(func() -> void:
			_go_to(i)
			accept())
	for mark: String in ["\u2039", "\u203a"]:
		_arrows.append(UiKit.placed(stage, mark, 65, Rect2(0, 0, 40, _row), Color.WHITE, UiKit.HEAVY))
	var below: float = TOP + rows.size() * _row + 40
	_last = UiKit.placed(stage, last_words, 96, Rect2(LEFT, below, 400, 110), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_last.pivot_offset = Vector2(0, 55)
	var last_button: Button = UiKit.clear_button(stage, last_words, Rect2(LEFT - 20, below, 440, 110))
	last_button.mouse_entered.connect(_hover.bind(rows.size()))
	last_button.pressed.connect(func() -> void:
		_go_to(rows.size())
		accept())
	_big = UiKit.placed(stage, "", 180, Rect2(819, 766, 1000, 180), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	_help = UiKit.placed(stage, "", 46, Rect2(619, 950, 1200, 60), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)


func open(p_line: int) -> void:
	line = p_line
	_opened_at = Time.get_ticks_msec()
	for i: int in _rows.size():
		_photos[i].texture = load(PICTURES + _rows[i].picture + ".jpg") as Texture2D
		_photos[i].modulate.a = 1.0 if i == mini(line, _rows.size() - 1) else 0.0
	refresh()


func close() -> void:
	for photo: TextureRect in _photos:
		photo.texture = null


func refresh() -> void:
	for i: int in _rows.size():
		_values[i].text = _rows[i].value.call()
		_names[i].modulate = Color.WHITE if i == line else RESTING
		_values[i].modulate = _names[i].modulate
	var on_row: bool = line < _rows.size()
	var chosen: String = _values[line].text if on_row else ""
	for i: int in 2:
		_arrows[i].visible = chosen != ""
	if chosen != "":
		var wide: float = _values[line].get_theme_font("font").get_string_size(chosen, HORIZONTAL_ALIGNMENT_LEFT, -1, 65).x
		var y: float = TOP + line * _row
		_arrows[0].position = Vector2(LEFT + WIDE - 48 - wide - 48, y)
		_arrows[1].position = Vector2(LEFT + WIDE - 40, y)
	_last.modulate = RESTING if on_row else Color.WHITE
	_last.scale = Vector2.ONE * (1.0 if on_row else 1.08)
	_big.text = chosen
	_help.text = _rows[line].help if on_row else ""


## A mouse that was already lying there when the screen opened picks nothing.
func _hover(to: int) -> void:
	if Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC:
		_go_to(to)


func _go_to(to: int) -> void:
	if to == line:
		return
	line = to
	refresh()
	if line >= _rows.size():
		return
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_parallel()
	for i: int in _photos.size():
		_fade.tween_property(_photos[i], "modulate:a", 1.0 if i == line else 0.0, FADE_TIME)


func steer(way: Vector2i) -> void:
	if way.y != 0:
		_go_to(posmod(line + way.y, _rows.size() + 1))
	elif line < _rows.size() and _values[line].text != "":
		clicked.emit()
		_rows[line].turn.call(way.x)


func accept() -> void:
	clicked.emit()
	if line < _rows.size():
		_rows[line].turn.call(1)
	else:
		finished.emit()
