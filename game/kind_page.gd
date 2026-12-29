class_name KindPage
extends Control
## What do you want to play: a match, one against one, the shootout or the pond. Four big pictures.

signal chosen(kind: GameSettings.Kind)
signal back_chosen

const PICTURES: Array[String] = ["match", "duel", "shootout", "pond"]
const HELP: Array[String] = ["Three periods, full rules.", "Take turns on offense.", "Pick your shooters.", "First to five, no rules."]
const WIDE: float = 428.0
const GAP: float = 24.7

## Which picture, or PICTURES.size() for the way back.
var _at: int = 0
var _tiles: Array[PictureBox] = []
var _back: Button


func build() -> void:
	UiKit.cover(self, MenuBoxes.BACK)
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Play", 101, Rect2(67, 48, 600, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in PICTURES.size():
		var tile := PictureBox.new()
		stage.add_child(tile)
		tile.build(GameSettings.KIND_NAMES[i], PICTURES[i], Rect2(67 + i * (WIDE + GAP), 204, WIDE, 809), 76, HELP[i])
		tile.pointed.connect(_point_at.bind(i))
		tile.pressed.connect(func() -> void:
			_point_at(i)
			accept())
		_tiles.append(tile)
	_back = UiKit.pill(stage, "Back", 43, Rect2(1713, 68, 140, 72), MenuBoxes.QUIET, Color.WHITE)
	_back.mouse_entered.connect(_point_at.bind(PICTURES.size()))
	_back.pressed.connect(func() -> void: back_chosen.emit())


func open(kind: GameSettings.Kind) -> void:
	_at = mini(kind, PICTURES.size() - 1)
	_show(true)


func steer(way: Vector2i) -> void:
	if way.y < 0:
		_point_at(PICTURES.size())
	elif _at == PICTURES.size():
		_point_at(PICTURES.size() - 1)
	elif way.x != 0:
		_point_at(clampi(_at + way.x, 0, PICTURES.size() - 1))


func accept() -> void:
	if _at == PICTURES.size():
		back_chosen.emit()
	else:
		chosen.emit(_at as GameSettings.Kind)


func _point_at(to: int) -> void:
	if to != _at:
		_at = to
		UiKit.tick()
		_show()


func _show(at_once: bool = false) -> void:
	for i: int in _tiles.size():
		_tiles[i].light(i == _at, at_once)
	var on: bool = _at == PICTURES.size()
	UiKit.tint(_back, Color.WHITE if on else MenuBoxes.QUIET, UiKit.INK if on else Color.WHITE, 40)
