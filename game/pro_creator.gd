class_name ProCreator
extends Control
## The start of a career: who he is, where he plays, and how long a season lasts.

signal clicked
signal back_pressed
signal made(player: CreatedPlayer, position: int, size: int, length: int)

enum Line { NAME, POSITION, PLAYERS, GAMES, NUMBER, SHOOTS, FACE }

const WORDS: Array[String] = ["Name", "Position", "Players", "Season", "Number", "Shoots", "Face"]
## The two buttons come after the lines.
const LEAVE: int = 7
const START: int = 8
const LEFT: float = 101.0
const TOP: float = 250.0
const ROW: float = 84.0
const VALUE_AT: float = 380.0
const ON_AT: float = 890.0
const ARROW: float = 60.0
const HELP: Array[String] = ["", "Centres pass and take faceoffs, wings shoot, defense hits and stops them.", "Three skaters a side, or the full five. It stays like this for his whole career.",
	"How many games each season has, before the playoffs.", "", "", ""]

var line: int = 0
var _him := CreatedPlayer.new()
var _position: int = 0
var _size: int = 5
var _length: int = 0
var _lengths: PackedInt32Array
var _club: int = 0
var _warns: bool = false
var _men: MenuMen
var _slot: Control
var _photo: TextureRect
var _names: Array[Label] = []
var _values: Array[Label] = []
var _name: LineEdit
var _help: Label
var _buttons: Array[Button] = []


func build(men: MenuMen) -> void:
	_men = men
	_lengths = (load("res://tuning/season.tres") as SeasonTuning).lengths
	_length = _lengths[0]
	UiKit.cover(self, Color8(11, 14, 21))
	_photo = UiKit.backdrop(self)
	_slot = Control.new()
	_slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_slot)
	UiKit.fade(self, Rect2(), Vector2.RIGHT, Vector2(0.45, 0), Color(UiKit.NIGHT, 0.93), Color(UiKit.NIGHT, 0.0), Vector2(0.78, 0))
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Be a Pro", 101, Rect2(LEFT, 60, 900, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(stage, "One tryout game, then the draft. You start as a rookie on the last line.", 40, Rect2(LEFT, 160, 1000, 56), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in WORDS.size():
		_build_line(stage, i)
	_name = LineEdit.new()
	_name.position = Vector2(VALUE_AT, TOP + 8)
	_name.size = Vector2(ON_AT + ARROW - VALUE_AT, ROW - 16)
	_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.max_length = GameSettings.NAME_LENGTH
	_name.focus_mode = Control.FOCUS_CLICK
	_name.add_theme_font_override("font", load(UiKit.HEAVY) as Font)
	_name.add_theme_font_size_override("font_size", 46)
	_name.add_theme_stylebox_override("normal", UiKit.panel(Color(0.16, 0.19, 0.24, 0.92), 0.0, 4.0))
	var typing: StyleBoxFlat = UiKit.panel(Color(0, 0, 0, 0), 0.0, 4.0)
	typing.set_border_width_all(4)
	typing.border_color = Color.WHITE
	_name.add_theme_stylebox_override("focus", typing)
	_name.text_submitted.connect(func(_words: String) -> void: _name.release_focus())
	_name.focus_entered.connect(func() -> void: _go_to(Line.NAME))
	_name.focus_exited.connect(func() -> void:
		_him.name = GameSettings.clean_name(_name.text)
		refresh())
	stage.add_child(_name)
	_help = UiKit.placed(stage, "", 36, Rect2(LEFT, TOP + WORDS.size() * ROW + 6, 860, 90), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i: int in 2:
		var button: Button = UiKit.pill(stage, ["Back", "Start"][i], [43, 67][i], [Rect2(LEFT, 958, 180, 72), Rect2(1553, 938, 300, 101)][i], Color.WHITE, UiKit.INK, 0)
		button.mouse_entered.connect(_look_at.bind(WORDS.size() + i))
		button.pressed.connect(func() -> void:
			_go_to(WORDS.size() + i)
			accept())
		_buttons.append(button)


func _build_line(stage: Control, i: int) -> void:
	var y: float = TOP + i * ROW
	_names.append(UiKit.placed(stage, WORDS[i], 52, Rect2(LEFT, y, 270, ROW), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
	_values.append(UiKit.placed(stage, "", 52, Rect2(VALUE_AT + ARROW, y, ON_AT - VALUE_AT - ARROW, ROW), Color.WHITE, UiKit.HEAVY))
	var hover: Button = UiKit.clear_button(stage, WORDS[i], Rect2(LEFT - 20, y, 280, ROW))
	hover.mouse_entered.connect(_look_at.bind(i))
	hover.pressed.connect(_go_to.bind(i))
	if i == Line.NAME:
		return
	for way: int in [-1, 1]:
		var x: float = ON_AT if way > 0 else VALUE_AT
		UiKit.placed(stage, "\u2039" if way < 0 else "\u203a", 60, Rect2(x, y, ARROW, ROW), Color.WHITE, UiKit.HEAVY)
		var arrow: Button = UiKit.clear_button(stage, WORDS[i] + (" before" if way < 0 else " next"), Rect2(x, y, ARROW, ROW))
		arrow.mouse_entered.connect(_look_at.bind(i))
		arrow.pressed.connect(func() -> void:
			_go_to(i)
			_turn(way))


## warns says there is a career that starting this one ends.
func open(club: int, star: CreatedPlayer, warns: bool) -> void:
	_club = club
	_warns = warns
	if star != null and _him.name == CreatedPlayer.new().name:
		_him = CreatedPlayer.from_save(star.to_save())
	line = 0
	_photo.texture = load(TeamSelect.rink_picture(club)) as Texture2D
	_men.sit(_slot)
	_men.open()
	refresh()


func close() -> void:
	if _name.has_focus():
		_name.release_focus()
	_men.close()
	_photo.texture = null


func refresh() -> void:
	if not _name.has_focus():
		_name.text = _him.name
	_values[Line.POSITION].text = ProLines.WORDS[_position]
	_values[Line.PLAYERS].text = "%d on %d" % [_size, _size]
	_values[Line.GAMES].text = "%d games" % _length
	_values[Line.NUMBER].text = str(_him.number)
	_values[Line.SHOOTS].text = "Left" if _him.left else "Right"
	_values[Line.FACE].text = "%d of %d" % [_him.face + 1, PlayerRig.TONES.size()]
	for i: int in _names.size():
		_names[i].modulate = Color.WHITE if i == line else Color(1, 1, 1, 0.6)
	for i: int in _buttons.size():
		var on: bool = line == WORDS.size() + i
		UiKit.tint(_buttons[i], Color.WHITE if on or i == 1 else Color(0.16, 0.19, 0.24, 0.92), UiKit.INK if on or i == 1 else Color.WHITE)
	_help.text = HELP[line] if line < HELP.size() and HELP[line] != "" else "Starting ends the career you are in." if _warns else ""
	_men.show_one(_club, League.Wear.HOME, _him)


## The mouse passing over a line. It leaves him alone while he types his name.
func _look_at(to: int) -> void:
	if not _name.has_focus():
		_go_to(to)


## A click or a key always gets there, and ends the typing.
func _go_to(to: int) -> void:
	if to != Line.NAME and _name.has_focus():
		_name.release_focus()
	if to != line:
		line = to
		UiKit.tick()
		refresh()


func _turn(way: int) -> void:
	match line:
		Line.NAME:
			return
		Line.POSITION:
			_position = posmod(_position + way, ProLines.WORDS.size())
		Line.PLAYERS:
			_size = GameSettings.PLAYERS[posmod(GameSettings.PLAYERS.find(_size) + way, GameSettings.PLAYERS.size())]
		Line.GAMES:
			_length = _lengths[posmod(_lengths.find(_length) + way, _lengths.size())]
		Line.NUMBER:
			_him.number = posmod(_him.number - 1 + way, CreatedPlayer.TOP_NUMBER) + 1
		Line.SHOOTS:
			_him.left = not _him.left
		Line.FACE:
			_him.face = posmod(_him.face + way, PlayerRig.TONES.size())
	UiKit.tick()
	refresh()


func steer(way: Vector2i) -> void:
	var last: int = WORDS.size()
	if way.y != 0:
		_go_to(clampi(line + way.y, 0, last + 1) if line < last else last - 1 if way.y < 0 else line)
	elif line >= last:
		_go_to(clampi(line + way.x, last, last + 1))
	else:
		_turn(way.x)


func accept() -> void:
	match line:
		Line.NAME:
			_name.grab_focus()
			_name.select_all()
		LEAVE:
			back_pressed.emit()
		START:
			clicked.emit()
			var him: CreatedPlayer = CreatedPlayer.new()
			him.name = _him.name
			him.number = _him.number
			him.left = _him.left
			him.face = _him.face
			made.emit(him, _position, _size, _length)
		_:
			_turn(1)
