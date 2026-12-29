class_name MenuBoxes
extends Control
## The main screen: a big picture for each way to play. The one you point at
## pops out with a white edge.

signal chosen(which: Box)

enum Box { PLAY, PRO, SEASON, ONLINE, PLAYERS, PRACTICE, TUTORIAL, SETTINGS, QUIT }

const BACK := Color8(16, 19, 25)
const QUIET := Color(0.16, 0.19, 0.24, 0.92)

var _at: Box = Box.PLAY
var _tiles: Array[PictureBox] = []
var _quit: Label
var _quit_plate: Panel


func build() -> void:
	UiKit.cover(self, BACK)
	var stage: Control = UiKit.stage(self)
	UiKit.picture(stage, load("res://assets/textures/league.png") as Texture2D, Rect2(67, 38, 160, 101))
	_add(stage, "PLAY", "play", Rect2(67, 180, 967, 833), 221)
	_add(stage, "Be a Pro", "pro", Rect2(1075, 180, 249, 404), 64)
	_add(stage, "Season", "season", Rect2(1340, 180, 248, 404), 64)
	_add(stage, "Online", "online_tall", Rect2(1604, 180, 249, 404), 64)
	var small: Array[String] = ["Players", "Practice", "Tutorial", "Settings"]
	var pictures: Array[String] = ["roster", "practice", "tutorial", "settings"]
	for i: int in small.size():
		_add(stage, small[i], pictures[i], Rect2(1075 + i * 198.5, 608, 182.5, 405), 41)
	_quit_plate = UiKit.plate(stage, Rect2(1683, 46, 170, 86), Color.WHITE, 0.0)
	_quit_plate.pivot_offset = _quit_plate.size * 0.5
	_quit = UiKit.placed(_quit_plate, "Quit", 55, Rect2(0, 0, 170, 86), UiKit.SOFT, UiKit.HEAVY)
	var button: Button = UiKit.clear_button(stage, "Quit", Rect2(1683, 46, 170, 86))
	button.mouse_entered.connect(_point_at.bind(Box.QUIT))
	button.pressed.connect(func() -> void: chosen.emit(Box.QUIT))
	_show(true)


## In the order of Box.
func _add(stage: Control, words: String, picture: String, box: Rect2, letters: int) -> void:
	var which: Box = _tiles.size() as Box
	var tile := PictureBox.new()
	stage.add_child(tile)
	tile.build(words, picture, box, letters)
	tile.pointed.connect(_point_at.bind(which))
	tile.pressed.connect(func() -> void:
		_point_at(which)
		chosen.emit(which))
	_tiles.append(tile)


func _point_at(which: Box) -> void:
	if which != _at:
		_at = which
		UiKit.tick()
		_show()


func steer(way: Vector2i) -> void:
	var to: Box = _at
	match _at:
		Box.PLAY:
			to = Box.PRO if way.x > 0 else Box.QUIT if way.y < 0 else _at
		Box.PRO:
			to = Box.PLAY if way.x < 0 else Box.SEASON if way.x > 0 else Box.PLAYERS if way.y > 0 else Box.QUIT
		Box.SEASON:
			to = Box.PRO if way.x < 0 else Box.ONLINE if way.x > 0 else Box.PRACTICE if way.y > 0 else Box.QUIT
		Box.ONLINE:
			to = Box.SEASON if way.x < 0 else Box.TUTORIAL if way.y > 0 else Box.QUIT if way.y < 0 else _at
		Box.QUIT:
			to = Box.ONLINE if way.y > 0 else Box.PLAY if way.x < 0 else _at
		_:
			if way.y < 0:
				to = Box.PRO if _at == Box.PLAYERS else Box.SEASON if _at < Box.SETTINGS else Box.ONLINE
			elif way.x != 0:
				to = clampi(_at + way.x, Box.PLAYERS, Box.SETTINGS) as Box
				if _at == Box.PLAYERS and way.x < 0:
					to = Box.PLAY
	_point_at(to)


func accept() -> void:
	chosen.emit(_at)


func _show(at_once: bool = false) -> void:
	# White and bigger, like the pictures' edge, so you can see from the couch that you are on it.
	var leaving: bool = _at == Box.QUIT
	_quit.add_theme_color_override("font_color", UiKit.INK if leaving else UiKit.SOFT)
	(_quit_plate.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color.WHITE if leaving else QUIET
	_quit_plate.scale = Vector2.ONE * (PictureBox.POP if leaving else 1.0)
	for i: int in _tiles.size():
		_tiles[i].light(i == _at, at_once)
