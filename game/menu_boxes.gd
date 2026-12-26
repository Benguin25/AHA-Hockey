class_name MenuBoxes
extends Control
## The main screen: a big picture for each way to play. The one you point at
## pops out with a white edge.

signal chosen(which: Box)

enum Box { PLAY, ONLINE, PRACTICE, TUTORIAL, SETTINGS, QUIT }

const PICTURES := "res://assets/menu/"
const BACK := Color8(16, 19, 25)
const POP: float = 1.07
## The big one would cover its neighbours.
const BIG_POP: float = 1.02
const POP_TIME: float = 0.2
const DIM := Color(0.8, 0.8, 0.8)
const EDGE: float = 7.0


class Tile:
	extends RefCounted
	var words: String
	var picture: String
	var box: Rect2
	var letters: int

	func _init(p_words: String, p_picture: String, p_box: Rect2, p_letters: int) -> void:
		words = p_words
		picture = p_picture
		box = p_box
		letters = p_letters


var _at: Box = Box.PLAY
var _holders: Array[Control] = []
var _edges: Array[Panel] = []
var _photos: Array[TextureRect] = []
var _quit: Label


func build() -> void:
	UiKit.cover(self, BACK)
	var stage: Control = UiKit.stage(self)
	UiKit.picture(stage, load("res://assets/textures/league.png") as Texture2D, Rect2(67, 38, 160, 101))
	var tiles: Array[Tile] = [
		Tile.new("PLAY", "play", Rect2(67, 180, 967, 833), 221),
		Tile.new("Online", "online", Rect2(1075, 180, 778, 404), 110),
		Tile.new("Practice", "practice", Rect2(1075, 608, 247, 405), 65),
		Tile.new("Tutorial", "tutorial", Rect2(1340, 608, 247, 405), 65),
		Tile.new("Settings", "settings", Rect2(1606, 608, 247, 405), 65)]
	for i: int in tiles.size():
		_add(stage, tiles[i], i as Box)
	_quit = UiKit.placed(stage, "Quit", 55, Rect2(1733, 50, 120, 70), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_press(stage, "Quit", Rect2(1713, 40, 160, 90), Box.QUIT)
	_show(true)


func _add(stage: Control, tile: Tile, which: Box) -> void:
	var holder := Control.new()
	holder.position = tile.box.position
	holder.size = tile.box.size
	holder.pivot_offset = tile.box.size * 0.5
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(holder)
	var edge: Panel = UiKit.plate(holder, Rect2(Vector2.ZERO, tile.box.size).grow(EDGE), Color.WHITE, 0.0)
	var white: StyleBoxFlat = edge.get_theme_stylebox("panel") as StyleBoxFlat
	white.shadow_color = Color(0, 0, 0, 0.7)
	white.shadow_size = 44
	white.shadow_offset = Vector2(0, 20)
	var photo: TextureRect = UiKit.picture(holder, load(PICTURES + tile.picture + ".jpg") as Texture2D, Rect2(Vector2.ZERO, tile.box.size))
	photo.stretch_mode = TextureRect.STRETCH_SCALE
	UiKit.fade(holder, Rect2(Vector2.ZERO, tile.box.size), Vector2.DOWN, Vector2(0, 0.54), Color(0, 0.015, 0.055, 0.0), Color(0, 0.015, 0.055, 0.92))
	UiKit.placed(holder, tile.words, tile.letters, Rect2(29, tile.box.size.y - 26 - tile.letters * 1.05, tile.box.size.x - 40, tile.letters * 1.05),
		Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_press(holder, tile.words, Rect2(Vector2.ZERO, tile.box.size), which)
	_holders.append(holder)
	_edges.append(edge)
	_photos.append(photo)


func _press(parent: Control, words: String, box: Rect2, which: Box) -> void:
	var button: Button = UiKit.clear_button(parent, words, box)
	button.mouse_entered.connect(_point_at.bind(which))
	button.pressed.connect(func() -> void:
		_point_at(which)
		chosen.emit(which))


func _point_at(which: Box) -> void:
	if which != _at:
		_at = which
		_show()


func steer(way: Vector2i) -> void:
	var to: Box = _at
	match _at:
		Box.PLAY:
			to = Box.ONLINE if way.x > 0 else Box.QUIT if way.y < 0 else _at
		Box.ONLINE:
			to = Box.PLAY if way.x < 0 else Box.PRACTICE if way.y > 0 else Box.QUIT if way.y < 0 else _at
		Box.QUIT:
			to = Box.ONLINE if way.y > 0 else Box.PLAY if way.x < 0 else _at
		_:
			if way.y < 0:
				to = Box.ONLINE
			elif way.x != 0:
				to = clampi(_at + way.x, Box.PRACTICE, Box.SETTINGS) as Box
				if _at == Box.PRACTICE and way.x < 0:
					to = Box.PLAY
	_point_at(to)


func accept() -> void:
	chosen.emit(_at)


func _show(at_once: bool = false) -> void:
	_quit.add_theme_color_override("font_color", Color.WHITE if _at == Box.QUIT else UiKit.SOFT)
	for i: int in _holders.size():
		var on: bool = i == _at
		_holders[i].z_index = 1 if on else 0
		_edges[i].visible = on
		var big: float = 1.0 if not on else BIG_POP if i == Box.PLAY else POP
		if at_once:
			_holders[i].scale = Vector2.ONE * big
			_photos[i].modulate = Color.WHITE if on else DIM
			continue
		var grow: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		grow.tween_property(_holders[i], "scale", Vector2.ONE * big, POP_TIME)
		grow.tween_property(_photos[i], "modulate", Color.WHITE if on else DIM, POP_TIME).set_trans(Tween.TRANS_LINEAR)
