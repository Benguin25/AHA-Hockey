class_name CreatorPage
extends Control
## Make your own player: a list down the left, and the man himself on the right.
## The one picked in the first line plays for you in every game.

signal clicked
signal changed
signal back_pressed

enum Line { WHO, NAME, NUMBER, SHOOTS, FACE, SKILLS }

const LEFT: float = 101.0
const TOP: float = 196.0
const ROW: float = 62.0
const VALUE_AT: float = 420.0
const ARROW: float = 56.0
const ON_AT: float = 890.0
const LETTERS: int = 48
const RESTING := Color(1, 1, 1, 0.6)

var settings: GameSettings
## Every line of the list, then New, Delete and Done.
var line: int = 0
var _men: MenuMen
var _slot: Control
var _photo: TextureRect
var _names: Array[Label] = []
var _values: Array[Label] = []
var _bars: Array[ColorRect] = []
var _under: Array[Control] = []
var _name: LineEdit
var _points: Label
var _sums: Label
var _title: Label
var _empty: Label
var _buttons: Array[Button] = []
var _opened_at: int = 0


func build(p_settings: GameSettings, men: MenuMen) -> void:
	settings = p_settings
	_men = men
	UiKit.cover(self, Color8(11, 14, 21))
	_photo = UiKit.backdrop(self)
	_slot = Control.new()
	_slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_slot)
	UiKit.fade(self, Rect2(), Vector2.RIGHT, Vector2(0.45, 0), Color(UiKit.NIGHT, 0.93), Color(UiKit.NIGHT, 0.0), Vector2(0.78, 0))
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Your player", 101, Rect2(LEFT, 60, 900, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	var words: Array[String] = ["Plays for you", "Name", "Number", "Shoots", "Face"]
	words.append_array(Skills.NAMES)
	for i: int in words.size():
		_build_line(stage, i, words[i])
	_name = _build_name(stage)
	var below: float = TOP + words.size() * ROW + 8
	_points = UiKit.placed(stage, "", 44, Rect2(LEFT, below, 420, 56), UiKit.GOLD, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_sums = UiKit.placed(stage, "", 44, Rect2(VALUE_AT, below, ON_AT + ARROW - VALUE_AT, 56), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	_empty = UiKit.placed(stage, "Nobody yet. Press New player to make one.\nHe takes the first place on any team you pick, online too.", 42,
		Rect2(LEFT, TOP + ROW + 30, 850, 120), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_title = UiKit.placed(stage, "", 80, Rect2(1010, 60, 843, 90), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	for i: int in 3:
		var button: Button = UiKit.pill(stage, ["New player", "Delete", "Done"][i], 43, Rect2([LEFT, 390.0, 1641.0][i], [968.0, 968.0, 950.0][i], [265.0, 180.0, 212.0][i], [70.0, 70.0, 90.0][i]), Color(0.16, 0.19, 0.24, 0.92), Color.WHITE)
		button.pressed.connect(func() -> void:
			line = _values.size() + i
			accept())
		_buttons.append(button)
	_under.append_array([_points, _sums, _title, _buttons[1]])


func _build_line(stage: Control, i: int, words: String) -> void:
	var y: float = TOP + i * ROW
	var holder := Control.new()
	holder.position = Vector2(0, y)
	holder.size = Vector2(ON_AT + ARROW, ROW)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(holder)
	if i > 0:
		_under.append(holder)
	_names.append(UiKit.placed(holder, words, LETTERS, Rect2(LEFT, 0, 330, ROW), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
	var hover: Button = UiKit.clear_button(holder, words, Rect2(LEFT - 20, 0, VALUE_AT - LEFT + 10, ROW))
	hover.mouse_entered.connect(_look_at.bind(i))
	hover.pressed.connect(func() -> void: _go_to(i))
	var skill: int = i - Line.SKILLS
	var number_at: float = 780.0 if skill >= 0 else VALUE_AT + ARROW
	_values.append(UiKit.placed(holder, "", LETTERS, Rect2(number_at, 0, ON_AT - number_at, ROW), Color.WHITE, UiKit.HEAVY))
	if i == Line.NAME:
		return
	for way: int in [-1, 1]:
		var x: float = ON_AT if way > 0 else VALUE_AT
		UiKit.placed(holder, "\u2039" if way < 0 else "\u203a", LETTERS, Rect2(x, 0, ARROW, ROW), Color.WHITE, UiKit.HEAVY)
		var arrow: Button = UiKit.clear_button(holder, words + (" down" if way < 0 else " up"), Rect2(x, 0, ARROW, ROW))
		arrow.mouse_entered.connect(_look_at.bind(i))
		arrow.pressed.connect(func() -> void:
			_go_to(i)
			_turn(way))
	if skill >= 0:
		_build_bar(holder, skill)


## Click or drag anywhere on it.
func _build_bar(holder: Control, skill: int) -> void:
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.14)
	back.position = Vector2(VALUE_AT + ARROW + 8, ROW * 0.5 - 9)
	back.size = Vector2(290, 18)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(back)
	var full := ColorRect.new()
	full.color = UiKit.ICE
	full.size = back.size
	full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(full)
	_bars.append(full)
	var grip := Control.new()
	grip.position = Vector2(back.position.x - 8, 0)
	grip.size = Vector2(back.size.x + 16, ROW)
	holder.add_child(grip)
	grip.gui_input.connect(func(event: InputEvent) -> void:
		var press := event as InputEventMouseButton
		var drag := event as InputEventMouseMotion
		var at: float = -1.0
		if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
			at = press.position.x
			_go_to(Line.SKILLS + skill)
		elif drag != null and drag.button_mask & MOUSE_BUTTON_MASK_LEFT:
			at = drag.position.x
		if at < 0.0:
			return
		var him: CreatedPlayer = settings.star()
		var want: int = roundi(lerpf(Skills.LEAST, Skills.MOST, clampf((at - 8.0) / back.size.x, 0.0, 1.0)))
		if him != null and want != him.skills[skill]:
			him.turn_skill(skill, want - him.skills[skill])
			_tell())


func _build_name(stage: Control) -> LineEdit:
	var field := LineEdit.new()
	field.position = Vector2(VALUE_AT, TOP + Line.NAME * ROW + 2)
	field.size = Vector2(ON_AT + ARROW - VALUE_AT, ROW - 4)
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.max_length = GameSettings.NAME_LENGTH
	field.focus_mode = Control.FOCUS_CLICK
	field.add_theme_font_override("font", load(UiKit.HEAVY) as Font)
	field.add_theme_font_size_override("font_size", 42)
	field.add_theme_stylebox_override("normal", UiKit.panel(Color(0.16, 0.19, 0.24, 0.92), 0.0, 4.0))
	var typing: StyleBoxFlat = UiKit.panel(Color(0, 0, 0, 0), 0.0, 4.0)
	typing.set_border_width_all(4)
	typing.border_color = Color.WHITE
	field.add_theme_stylebox_override("focus", typing)
	field.text_submitted.connect(func(_words: String) -> void: field.release_focus())
	field.focus_entered.connect(func() -> void: _go_to(Line.NAME))
	field.focus_exited.connect(func() -> void:
		if settings.star() != null:
			settings.star().name = GameSettings.clean_name(field.text)
			_tell())
	stage.add_child(field)
	_under.append(field)
	return field


func open() -> void:
	line = 0
	_opened_at = Time.get_ticks_msec()
	_photo.texture = load(TeamSelect.rink_picture(settings.team)) as Texture2D
	_men.sit(_slot)
	_men.open()
	refresh()


func close() -> void:
	if _name.has_focus():
		_name.release_focus()
	_men.close()
	_photo.texture = null


func refresh() -> void:
	var him: CreatedPlayer = settings.star()
	for part: Control in _under:
		part.visible = him != null
	_empty.visible = him == null
	_buttons[0].visible = settings.made.size() < GameSettings.MOST_MADE
	_values[Line.WHO].text = him.name if him != null else "Nobody"
	for i: int in _names.size():
		_names[i].modulate = Color.WHITE if i == line else RESTING
	for i: int in _buttons.size():
		var on: bool = line == _values.size() + i
		UiKit.tint(_buttons[i], Color.WHITE if on or i == 2 else Color(0.16, 0.19, 0.24, 0.92), UiKit.INK if on or i == 2 else Color.WHITE, 0 if i == 2 else 40)
	_men.show_one(settings.team, settings.wear[0] as League.Wear, him)
	if him == null:
		return
	if not _name.has_focus():
		_name.text = him.name
	_values[Line.NUMBER].text = str(him.number)
	_values[Line.SHOOTS].text = "Left" if him.left else "Right"
	_values[Line.FACE].text = "%d of %d" % [him.face + 1, PlayerRig.TONES.size()]
	for i: int in him.skills.size():
		_values[Line.SKILLS + i].text = str(him.skills[i])
		_bars[i].size.x = 290.0 * inverse_lerp(Skills.LEAST, Skills.MOST, him.skills[i])
	_points.text = "%d points left" % him.points_left()
	_sums.text = "Offense %d   Defense %d" % [Skills.offense(him.skills), Skills.defense(him.skills)]
	_title.text = "#%d  %s" % [him.number, him.name]


func _tell() -> void:
	changed.emit()
	refresh()


func _look_at(to: int) -> void:
	if Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC and not _name.has_focus():
		_go_to(to)


func _go_to(to: int) -> void:
	if to != line:
		line = to
		UiKit.tick()
		refresh()


func _turn(way: int) -> void:
	var him: CreatedPlayer = settings.star()
	if line == Line.WHO:
		settings.starring = posmod(settings.starring + 1 + way, settings.made.size() + 1) - 1
	elif him == null:
		return
	else:
		match line:
			Line.NAME:
				return
			Line.NUMBER:
				him.number = posmod(him.number - 1 + way, CreatedPlayer.TOP_NUMBER) + 1
			Line.SHOOTS:
				him.left = not him.left
			Line.FACE:
				him.face = posmod(him.face + way, PlayerRig.TONES.size())
			_:
				him.turn_skill(line - Line.SKILLS, way)
	UiKit.tick()
	_tell()


func steer(way: Vector2i) -> void:
	var first: int = _values.size()
	if line >= first:
		if way.y < 0:
			_go_to(first - 1 if settings.star() != null else 0)
		elif way.x != 0:
			var to: int = line + way.x
			while to >= first and to < first + _buttons.size() and not _buttons[to - first].visible:
				to += way.x
			if to >= first and to < first + _buttons.size():
				_go_to(to)
	elif way.y != 0:
		var to: int = line + way.y
		if to > 0 and settings.star() == null:
			to = first
		if to >= first and not _buttons[0].visible:
			to = first + 1 if settings.star() != null else first + 2
		_go_to(maxi(to, 0))
	else:
		_turn(way.x)


func accept() -> void:
	match line - _values.size():
		0:
			if settings.made.size() < GameSettings.MOST_MADE:
				settings.made.append(CreatedPlayer.new())
				settings.starring = settings.made.size() - 1
				line = Line.NAME
				clicked.emit()
				_tell()
				_name.grab_focus()
				_name.select_all()
		1:
			if settings.star() != null:
				settings.made.remove_at(settings.starring)
				settings.starring = -1
				line = 0
				clicked.emit()
				_tell()
		2:
			back_pressed.emit()
		_:
			if line == Line.NAME and settings.star() != null:
				_name.grab_focus()
				_name.select_all()
			else:
				_turn(1)
