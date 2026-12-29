class_name SkipCard
extends CanvasLayer
## The button that skips whatever is on: an intro, a goal, a replay, a stop. Online it also
## says who wants to go on and who everybody waits for.

## With a list of people, and what the word needs next to the button without one.
const WIDE: float = 470.0
const WORD: float = 150.0
const HEAD: float = 88.0
const ROW: float = 48.0
const RIGHT: float = 1850.0
## Where its foot is: the bottom of the screen, or above whatever is written there.
const LOW: float = 1040.0
const RAISED: float = 800.0
const PULSE: float = 1.6

## Everybody else in this match, and whether he wants to go on.
var _names: PackedStringArray = []
var _done: Array[bool] = []
var _mine: bool = false
var _head: String = ""
var _foot: float = 0.0
var _root: Control
var _stage: Control
var _key: Control
var _age: float = 0.0


func build() -> void:
	visible = false
	layer = 5
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_stage = UiKit.stage(_root)


## On every frame that something can be skipped. names is empty when it is up to you alone.
func offer(raised: bool, names: PackedStringArray, done: Array[bool], mine: bool, delta: float) -> void:
	visible = true
	_age += delta
	var foot: float = RAISED if raised else LOW
	var key: String = Keys.fill("{skip}")
	if key != _head or foot != _foot or names != _names or done != _done or mine != _mine or _key == null:
		_head = key
		_foot = foot
		_names = names.duplicate()
		_done = done.duplicate()
		_mine = mine
		_draw_card()
	_key.modulate.a = 1.0 if mine else 0.72 + 0.28 * cos(_age * TAU / PULSE)


func hide_card() -> void:
	visible = false
	_age = 0.0


func _draw_card() -> void:
	for child: Node in _stage.get_children():
		child.queue_free()
	var rows: int = 0 if _names.is_empty() else _names.size() + 1
	var tall: float = HEAD + (rows * ROW + 14.0 if rows > 0 else 0.0)
	var drawn: bool = _head.unicode_at(0) >= Pad.FIRST_PICTURE
	var button: float = 64.0 if drawn else (load(UiKit.HEAVY) as Font).get_string_size(_head, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 32.0
	var wide: float = WIDE if rows > 0 else button + WORD
	var at := Vector2(RIGHT - wide, _foot - tall)
	UiKit.round_off(UiKit.plate(_stage, Rect2(at, Vector2(wide, tall)), UiKit.DARK, 0.0), 10)
	UiKit.round_off(UiKit.plate(_stage, Rect2(at, Vector2(8, tall)), UiKit.GREEN if _mine else UiKit.GOLD, 0.0), 4)
	_key = Control.new()
	_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_key)
	var x: float = at.x + 28.0
	if not _mine:
		if not drawn:
			UiKit.round_off(UiKit.plate(_key, Rect2(x, at.y + 16, button, 56), Color.WHITE, 0.0), 8)
		UiKit.placed(_key, _head, 60 if drawn else 40, Rect2(x, at.y + 16, button, 56), Color.WHITE if drawn else UiKit.INK, UiKit.HEAVY)
		x += button + 18.0
	UiKit.placed(_stage, "Waiting to skip" if _mine else "Skip", 50, Rect2(x, at.y + 12, 320, 64), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	if rows == 0:
		return
	var ready: int = _done.count(true) + int(_mine)
	UiKit.placed(_stage, "%d/%d" % [ready, rows], 50, Rect2(at.x + WIDE - 124, at.y + 12, 100, 64), UiKit.GOLD, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	_row(at + Vector2(28, HEAD), "You", _mine)
	for i: int in _names.size():
		_row(at + Vector2(28, HEAD + (i + 1) * ROW), _names[i], _done[i])


func _row(at: Vector2, who: String, done: bool) -> void:
	UiKit.shrink(UiKit.placed(_stage, who, 34, Rect2(at, Vector2(250, 42)), Color.WHITE, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT), 250, 34)
	UiKit.placed(_stage, "Skip" if done else "Not yet", 32, Rect2(at + Vector2(256, 0), Vector2(162, 42)), UiKit.GREEN if done else UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
