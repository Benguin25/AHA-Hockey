class_name OnlineBoxes
extends Control
## Host a game or join a friend, as two big pictures, and your name above them.

signal host_chosen
signal join_chosen
signal back_chosen
signal name_changed(name: String)

enum Spot { HOST, JOIN, BACK }

var _at: Spot = Spot.HOST
var _tiles: Array[PictureBox] = []
var _back: Button
var _name: LineEdit


func build(player_name: String) -> void:
	UiKit.cover(self, MenuBoxes.BACK)
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Online", 101, Rect2(67, 48, 600, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_add(stage, "Host a game", "host", Rect2(67, 204, 1056, 809), 156, "Send an invite to a friend.")
	_add(stage, "Join a friend", "join", Rect2(1162, 204, 691, 809), 110, "Paste the invite you were sent.")
	UiKit.placed(stage, "Your name", 43, Rect2(1010, 68, 200, 72), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_build_name(stage, player_name)
	_back = UiKit.pill(stage, "Back", 43, Rect2(1713, 68, 140, 72), Color(0.16, 0.19, 0.24, 0.92), Color.WHITE)
	_back.mouse_entered.connect(_point_at.bind(Spot.BACK))
	_back.pressed.connect(func() -> void: back_chosen.emit())
	_show(true)


func _build_name(stage: Control, player_name: String) -> void:
	_name = LineEdit.new()
	_name.position = Vector2(1230, 68)
	_name.size = Vector2(440, 72)
	_name.max_length = GameSettings.NAME_LENGTH
	_name.text = player_name
	_name.focus_mode = Control.FOCUS_CLICK
	_name.add_theme_font_override("font", load(UiKit.HEAVY) as Font)
	_name.add_theme_font_size_override("font_size", 46)
	_name.add_theme_stylebox_override("normal", UiKit.panel(Color(0.16, 0.19, 0.24, 0.92), 0.0, 14.0))
	var typing: StyleBoxFlat = UiKit.panel(Color(0, 0, 0, 0), 0.0, 14.0)
	typing.set_border_width_all(4)
	typing.border_color = Color.WHITE
	_name.add_theme_stylebox_override("focus", typing)
	_name.text_submitted.connect(func(_words: String) -> void: _name.release_focus())
	_name.focus_exited.connect(func() -> void:
		_name.text = GameSettings.clean_name(_name.text)
		name_changed.emit(_name.text))
	stage.add_child(_name)


func show_name(words: String) -> void:
	_name.text = words


func _add(stage: Control, words: String, picture: String, box: Rect2, letters: int, help: String) -> void:
	var which: Spot = _tiles.size() as Spot
	var tile := PictureBox.new()
	stage.add_child(tile)
	tile.build(words, picture, box, letters, help)
	tile.pointed.connect(_point_at.bind(which))
	tile.pressed.connect(_press.bind(which))
	_tiles.append(tile)


func _press(which: Spot) -> void:
	_point_at(which)
	if _name.has_focus():
		_name.release_focus()
	match which:
		Spot.HOST:
			host_chosen.emit()
		Spot.JOIN:
			join_chosen.emit()
		Spot.BACK:
			back_chosen.emit()


func _point_at(which: Spot) -> void:
	if which != _at:
		_at = which
		UiKit.tick()
		_show()


func steer(way: Vector2i) -> void:
	if way.y < 0:
		_point_at(Spot.BACK)
	elif way.y > 0 and _at == Spot.BACK:
		_point_at(Spot.JOIN)
	elif way.x != 0:
		_point_at(Spot.JOIN if way.x > 0 and _at != Spot.BACK else Spot.HOST)


func accept() -> void:
	_press(_at)


func _show(at_once: bool = false) -> void:
	for i: int in _tiles.size():
		_tiles[i].light(i == _at, at_once)
	UiKit.tint(_back, Color.WHITE if _at == Spot.BACK else Color(0.16, 0.19, 0.24, 0.92), UiKit.INK if _at == Spot.BACK else Color.WHITE, 40)
