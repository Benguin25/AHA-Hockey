class_name PlayPage
extends Control
## Everything there is to play, on one screen: a picture for each. The one you are on pops out
## and asks who plays: only you, friends at this PC, or friends online.

signal chosen(mode: Mode, who: Who)
signal back_chosen

enum Mode { GAME, CUP, SEASON, PRO, REF, DUEL, SHOOTOUT, POND }
enum Who { SOLO, HERE, ONLINE }

const WHO: Array[String] = ["Solo", "Same PC", "Online"]
const NAMES: Array[String] = ["Play Now", "Tournament", "Season", "Be a Pro", "Be a Ref", "1 v 1", "Shootout", "Pond"]
const HELP: Array[String] = ["One game. Any two teams.", "Pick a team. Win the bracket.", "10 to 82 games, then the playoffs.", "One player, a whole career.", "You make the calls.", "", "", ""]
const PICTURES: Array[String] = ["play", "roster", "season", "pro", "referee", "duel", "shootout", "pond"]
## Who can play what.
const CAN: Array[Array] = [[Who.SOLO, Who.HERE, Who.ONLINE], [Who.SOLO, Who.HERE, Who.ONLINE], [Who.SOLO, Who.HERE, Who.ONLINE], [Who.SOLO], [Who.SOLO],
	[Who.SOLO, Who.HERE, Who.ONLINE], [Who.SOLO, Who.HERE, Who.ONLINE], [Who.SOLO, Who.HERE, Who.ONLINE]]
## Which of them a kind of game is.
const KINDS: Dictionary[Mode, GameSettings.Kind] = {Mode.GAME: GameSettings.Kind.MATCH, Mode.DUEL: GameSettings.Kind.DUEL,
	Mode.SHOOTOUT: GameSettings.Kind.SHOOTOUT, Mode.POND: GameSettings.Kind.POND}
const BIG := Vector2(560, 484)
const WIDE := Vector2(432, 290)
const SMALL := Vector2(282, 290)
const TOP: float = 162.0
const LOW: float = 682.0
const LEFT: float = 67.0
## The first of the bottom row.
const UNDER: int = Mode.PRO
const FOOT: float = 1000.0
const NOWHERE: int = -1


class Tile:
	extends RefCounted
	var box: PictureBox
	var pills: Control
	var buttons: Array[Button] = []


## Which picture, or NOWHERE for the way back.
var _at: int = Mode.GAME
var _who: Who = Who.SOLO
var _tiles: Array[Tile] = []
var _back: Button
var _foot: Control


func build() -> void:
	UiKit.cover(self, MenuBoxes.BACK)
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Play", 101, Rect2(LEFT, 26, 600, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in NAMES.size():
		_add(stage, i, _box_of(i))
	# The best part of a tall picture for a wide box.
	_tiles[Mode.PRO].box.show_from(0.27)
	_tiles[Mode.CUP].box.show_from(0.12)
	_back = UiKit.pill(stage, "Back", 43, Rect2(1713, 60, 140, 72), MenuBoxes.QUIET, Color.WHITE)
	_back.mouse_entered.connect(_point_at.bind(NOWHERE))
	_back.pressed.connect(func() -> void: back_chosen.emit())
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_foot)
	name_keys()


static func _box_of(i: int) -> Rect2:
	if i < UNDER:
		return Rect2(Vector2(LEFT + i * 613.0, TOP), BIG)
	if i < Mode.DUEL:
		return Rect2(Vector2(LEFT + (i - UNDER) * 451.0, LOW), WIDE)
	return Rect2(Vector2(969 + (i - Mode.DUEL) * 301.0, LOW), SMALL)


func _add(stage: Control, i: int, at: Rect2) -> void:
	var tile := Tile.new()
	var letters: int = 96 if i < UNDER else 68 if i < Mode.DUEL else 56
	tile.box = PictureBox.new()
	stage.add_child(tile.box)
	tile.box.build(NAMES[i], PICTURES[i], at, letters, HELP[i])
	tile.box.pointed.connect(_point_at.bind(i))
	tile.box.pressed.connect(func() -> void:
		_point_at(i)
		accept())
	tile.pills = Control.new()
	tile.pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.box.add_child(tile.pills)
	var small: bool = i >= Mode.DUEL
	var text: int = 23 if small else 34
	var x: float = 16.0 if small else 28.0
	var tall: float = 42.0 if small else 56.0
	for who: Who in CAN[i] as Array:
		var wide: float = (load(UiKit.HEAVY) as Font).get_string_size(WHO[who], HORIZONTAL_ALIGNMENT_LEFT, -1, text).x + (20.0 if small else 44.0)
		var button: Button = UiKit.pill(tile.pills, WHO[who], text, Rect2(x, at.size.y - tall - 20.0, wide, tall), MenuBoxes.QUIET, Color.WHITE, 0)
		button.mouse_entered.connect(_point_at.bind(i))
		button.pressed.connect(func() -> void:
			_who = who
			_show()
			accept())
		tile.buttons.append(button)
		x += wide + (6.0 if small else 10.0)
	_tiles.append(tile)


func open(mode: Mode) -> void:
	_at = mode
	_show(true)


## Which one of them this picture is on: what you had before, if it can be played like that.
func _who_at(mode: int) -> Who:
	return _who if _who in CAN[mode] else CAN[mode][0]


func steer(way: Vector2i) -> void:
	if _at == NOWHERE:
		if way.y > 0:
			_point_at(Mode.SEASON)
		return
	if way.x != 0:
		var last: bool = _at in [Mode.SEASON, Mode.POND]
		var first: bool = _at in [Mode.GAME, Mode.PRO]
		if way.x > 0 and not last or way.x < 0 and not first:
			_point_at(_at + way.x)
	elif way.y < 0:
		_point_at(NOWHERE if _at < UNDER else _nearest(_at, 0, UNDER))
	elif _at < UNDER:
		_point_at(_nearest(_at, UNDER, NAMES.size()))


## The picture in another row that is closest to this one.
static func _nearest(from: int, first: int, end: int) -> int:
	var best: int = first
	for i: int in range(first, end):
		if absf(_box_of(i).get_center().x - _box_of(from).get_center().x) < absf(_box_of(best).get_center().x - _box_of(from).get_center().x):
			best = i
	return best


## The shoulder buttons, or Q and E: who plays.
func change(way: int) -> void:
	if _at == NOWHERE or CAN[_at].size() < 2:
		return
	var all: Array = CAN[_at]
	_who = all[posmod(all.find(_who_at(_at)) + way, all.size())]
	UiKit.tick()
	_show()


func accept() -> void:
	if _at == NOWHERE:
		back_chosen.emit()
	else:
		chosen.emit(_at as Mode, _who_at(_at))


func _point_at(to: int) -> void:
	if to != _at:
		_at = to
		UiKit.tick()
		_show()


func _show(at_once: bool = false) -> void:
	for i: int in _tiles.size():
		var here: bool = i == _at
		_tiles[i].box.light(here, at_once)
		_tiles[i].box.lift((58.0 if i >= Mode.DUEL else 72.0) if here else 0.0)
		_tiles[i].pills.visible = here
		for k: int in _tiles[i].buttons.size():
			var on: bool = CAN[i][k] == _who_at(i)
			UiKit.tint(_tiles[i].buttons[k], Color.WHITE if on else MenuBoxes.QUIET, UiKit.INK if on else Color.WHITE, 0)
	var leaving: bool = _at == NOWHERE
	UiKit.tint(_back, Color.WHITE if leaving else MenuBoxes.QUIET, UiKit.INK if leaving else Color.WHITE, 40)


func name_keys() -> void:
	for child: Node in _foot.get_children():
		child.queue_free()
	var x: float = UiKit.hint(_foot, FOOT, LEFT, "\u2190 \u2191 \u2193 \u2192", "Pick a mode")
	x = UiKit.hint(_foot, FOOT, x, "%s %s" % [Pad.name_of(JOY_BUTTON_LEFT_SHOULDER), Pad.name_of(JOY_BUTTON_RIGHT_SHOULDER)] if Pad.on else "Q / E", "Solo, Same PC or Online", change.bind(1))
	UiKit.hint(_foot, FOOT, x, Pad.back_name(), "Back", func() -> void: back_chosen.emit())
