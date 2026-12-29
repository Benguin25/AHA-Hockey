class_name SettingsPage
extends Control
## Every screen of settings: the sections down the left, the lines of one of them in the
## middle, and on the right a picture and a few words about the line you are on.
## Up and down moves, left and right changes, and the shoulder buttons go to another section.

signal clicked
## The button that goes on was pressed: start the game, for example.
signal finished
signal back_pressed

const PICTURES := "res://assets/menu/"
const TITLE_AT := Rect2(70, 48, 900, 96)
const SIDE_AT := Vector2(70, 176)
const SIDE := Vector2(390, 80)
const ROWS_AT := Vector2(510, 176)
const ROW := Vector2(880, 74)
const PADDING: float = 12.0
const BAR_AT: float = 400.0
const BAR := Vector2(330, 12)
const ARROW: float = 60.0
## The arrows never move, so one can be clicked again and again. The value stands between them.
const BACK_AT: float = 520.0
const ON_AT: float = 802.0
const CARD_AT := Rect2(1430, 176, 420, 474)
const CARD_PICTURE: float = 240.0
const NEXT_AT := Rect2(1430, 884, 420, 88)
const PRESET_AT := Rect2(1286, 58, 370, 66)
const SAVE_AT := Rect2(1672, 58, 178, 66)
const FOOT: float = 996.0
const PANEL := Color(0.043, 0.063, 0.118, 0.94)
const RAISED := Color(1, 1, 1, 0.12)
const HINT_INK := Color8(10, 13, 20)
const OFF := Color(0.6, 0.65, 0.75, 0.35)
const PRESET: int = -1


## One setting: a whole number, as a bar or as words. Or a line that opens something.
class Row:
	extends RefCounted
	var words: String
	var help: String
	var picture: String
	var now: Callable
	var put: Callable
	var least: int = 0
	var most: int = 1
	var step: int = 1
	## What it goes back to.
	var usual: int = 0
	## The same if it depends on something else.
	var usual_now: Callable
	## A bar with a number, and not words with arrows.
	var bar: bool = false
	## The number as text.
	var shown: Callable
	## Goes somewhere of its own instead of one up or down, if it is there.
	var turn: Callable
	## A line that opens something has only this.
	var open: Callable
	## Whether it counts right now. Greyed out and skipped when not. Always does if empty.
	var usable: Callable
	## Words for the card that change with the setting, instead of help.
	var tells: Callable

	static func slider(p_words: String, p_picture: String, p_help: String, p_now: Callable, p_put: Callable, p_usual: int,
			p_least: int = 0, p_most: int = RuleSlider.MOST, p_step: int = GameSettings.STEP, p_shown: Callable = Callable()) -> Row:
		var row := Row.new()
		row.words = p_words
		row.picture = p_picture
		row.help = p_help
		row.now = p_now
		row.put = p_put
		row.usual = p_usual
		row.least = p_least
		row.most = p_most
		row.step = p_step
		row.shown = p_shown
		row.bar = true
		return row

	static func choice(p_words: String, p_picture: String, p_help: String, p_now: Callable, p_put: Callable, p_usual: int, names: Array) -> Row:
		var row: Row = slider(p_words, p_picture, p_help, p_now, p_put, p_usual, 0, names.size() - 1, 1, func(at: int) -> String: return str(names[at]))
		row.bar = false
		return row

	static func opens(p_words: String, p_picture: String, p_help: String, p_open: Callable) -> Row:
		var row := Row.new()
		row.words = p_words
		row.picture = p_picture
		row.help = p_help
		row.open = p_open
		return row

	func works() -> bool:
		return not usable.is_valid() or usable.call()

	func value() -> String:
		if open.is_valid():
			return ""
		return shown.call(int(now.call())) if shown.is_valid() else str(now.call())

	func change(way: int) -> void:
		if turn.is_valid():
			turn.call(way)
			return
		var to: int = int(now.call()) + way * step
		put.call(clampi(to, least, most) if bar else wrapi(to, least, most + 1))

	func part() -> float:
		return inverse_lerp(least, most, int(now.call()))


class Section:
	extends RefCounted
	var words: String
	var rows: Array[Row] = []

	func _init(p_words: String, p_rows: Array[Row]) -> void:
		words = p_words
		rows = p_rows


## What one line looks like.
class Line:
	extends RefCounted
	var plate: Panel
	var words: Label
	var value: Label
	var low: Panel
	var full: Panel
	var knob: Panel
	var arrows: Array[Label] = []
	var arrow_buttons: Array[Button] = []
	var button: Button


var section: int = 0
## PRESET is the preset on top, and rows.size() the button that goes on.
var line: int = 0
## Somebody else sets these: you may look around, but nothing changes, and the screen
## goes to whatever he changes.
var watching: bool = false
var _sections: Array[Section] = []
var _tabs: Array[Label] = []
var _tab_plate: Panel
var _lines: Array[Line] = []
var _rows_plate: Panel
var _photo: TextureRect
var _picture: TextureRect
var _name: Label
var _help: Label
var _next: Button
var _foot: Control
var _stage: Control
## The presets on top, if this screen has them.
var _settings: GameSettings
var _preset: Button
var _preset_arrows: Array[Label] = []
var _save: Button
var _box: NameBox
var _changed: Callable
var _on_preset: bool = false
var _dragging: int = -1
var _opened_at: int = 0
## What every line said last, to see what the host changed.
var _said: Dictionary[Row, String] = {}


## next_words is on the button that goes on. Without it there is only the way back.
func build(title: String, sections: Array[Section], next_words: String = "") -> void:
	_sections = sections
	UiKit.cover(self, Color8(11, 15, 23))
	_photo = UiKit.backdrop(self)
	_photo.modulate = Color(0.42, 0.42, 0.46)
	UiKit.fade(self, Rect2(), Vector2.DOWN, Vector2.ZERO, Color(UiKit.NIGHT, 0.72), Color(UiKit.NIGHT, 0.86))
	var foot := ColorRect.new()
	foot.color = Color(UiKit.NIGHT, 0.86)
	foot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foot.anchor_top = FOOT / 1080.0
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot)
	_stage = UiKit.stage(self)
	UiKit.placed(_stage, title, 80, TITLE_AT, Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_build_side()
	_rows_plate = _round(UiKit.plate(_stage, Rect2(ROWS_AT, ROW), PANEL, 0.0), 10)
	var most: int = 0
	for one: Section in sections:
		most = maxi(most, one.rows.size())
	for i: int in most:
		_lines.append(_build_line(i))
	_build_card()
	if next_words != "":
		_next = UiKit.pill(_stage, next_words, 50, NEXT_AT, RAISED, Color.WHITE, 8)
		_next.mouse_entered.connect(func() -> void: _hover(_rows().size()))
		_next.pressed.connect(func() -> void:
			_go_to(_rows().size())
			accept())
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_foot)
	name_keys()


## The presets on top, and a way to save one with a name. changed is called after any of that.
func add_presets(settings: GameSettings, changed: Callable) -> void:
	_settings = settings
	_changed = changed
	UiKit.placed(_stage, "Preset", 36, Rect2(PRESET_AT.position - Vector2(170, 0), Vector2(150, PRESET_AT.size.y)), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_preset = UiKit.pill(_stage, "", 36, PRESET_AT, RAISED, Color.WHITE, 8)
	_preset.mouse_entered.connect(func() -> void: _hover(PRESET))
	_preset.pressed.connect(func() -> void:
		_go_to(PRESET)
		_turn_preset(1))
	for way: int in [-1, 1]:
		var box := Rect2(PRESET_AT.position + Vector2(0.0 if way < 0 else PRESET_AT.size.x - ARROW, 0), Vector2(ARROW, PRESET_AT.size.y))
		_preset_arrows.append(UiKit.placed(_stage, "\u2039" if way < 0 else "\u203a", 44, box, Color.WHITE, UiKit.HEAVY))
		UiKit.clear_button(_stage, "Back" if way < 0 else "Forward", box).pressed.connect(func() -> void:
			_go_to(PRESET)
			_turn_preset(way))
	_save = UiKit.pill(_stage, "Save as...", 34, SAVE_AT, RAISED, Color.WHITE, 8)
	_save.pressed.connect(func() -> void:
		clicked.emit()
		_ask_name())
	_box = NameBox.new()
	add_child(_box)
	_box.build(GameSettings.PRESET_LETTERS)
	_box.clicked.connect(func() -> void: clicked.emit())
	_box.named.connect(_keep)
	_box.removed.connect(func() -> void:
		_settings.forget_style(_settings.saved_now())
		_box.shut()
		_changed.call()
		refresh())


static func _round(node: Panel, corner: int) -> Panel:
	(node.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(corner)
	return node


static func _colour(node: Panel, colour: Color) -> void:
	(node.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = colour


func _build_side() -> void:
	UiKit.plate(_stage, Rect2(SIDE_AT, Vector2(6, SIDE.y * _sections.size())), Color(1, 1, 1, 0.16), 0.0)
	_tab_plate = UiKit.plate(_stage, Rect2(SIDE_AT, SIDE), Color(UiKit.ICE, 0.36), 0.0)
	UiKit.plate(_tab_plate, Rect2(0, 0, 6, SIDE.y), UiKit.ICE, 0.0)
	for i: int in _sections.size():
		var box := Rect2(SIDE_AT + Vector2(0, i * SIDE.y), SIDE)
		_tabs.append(UiKit.placed(_stage, _sections[i].words, 42, box.grow_individual(-32, 0, 0, 0), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
		UiKit.clear_button(_stage, _sections[i].words, box).pressed.connect(func() -> void: go_to_section(i))


func _build_line(i: int) -> Line:
	var made := Line.new()
	var at: Vector2 = ROWS_AT + Vector2(PADDING, PADDING + i * ROW.y)
	var wide: float = ROW.x - PADDING * 2.0
	made.plate = _round(UiKit.plate(_stage, Rect2(at, Vector2(wide, ROW.y)), Color.WHITE, 0.0), 8)
	var rule: Panel = UiKit.plate(_stage, Rect2(at + Vector2(0, ROW.y - 1), Vector2(wide, 1)), Color(1, 1, 1, 0.08), 0.0)
	rule.z_index = 0
	made.words = UiKit.placed(_stage, "", 38, Rect2(at + Vector2(28, 0), Vector2(BAR_AT - 40, ROW.y)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	var low: Vector2 = at + Vector2(BAR_AT - PADDING, (ROW.y - BAR.y) * 0.5)
	made.low = _round(UiKit.plate(_stage, Rect2(low, BAR), Color(1, 1, 1, 0.2), 0.0), 6)
	made.full = _round(UiKit.plate(_stage, Rect2(low, BAR), UiKit.ICE, 0.0), 6)
	made.knob = _round(UiKit.plate(_stage, Rect2(low - Vector2(0, 9), Vector2(12, BAR.y + 18)), Color.WHITE, 0.0), 3)
	made.value = UiKit.placed(_stage, "", 38, Rect2(at, Vector2(wide, ROW.y)), Color.WHITE, UiKit.HEAVY)
	made.button = UiKit.clear_button(_stage, "", Rect2(at, Vector2(wide, ROW.y)))
	made.button.mouse_entered.connect(func() -> void: _hover(i))
	made.button.gui_input.connect(func(event: InputEvent) -> void: _on_mouse(event, i))
	for way: int in 2:
		var spot := Rect2(at.x + (BACK_AT if way == 0 else ON_AT) - PADDING, at.y, ARROW, ROW.y)
		made.arrows.append(UiKit.placed(_stage, "\u2039" if way == 0 else "\u203a", 40, spot, Color.WHITE, UiKit.HEAVY))
		# On top of the line's own button, which always goes forward.
		var arrow: Button = UiKit.clear_button(_stage, "Back" if way == 0 else "Forward", spot)
		arrow.pressed.connect(func() -> void:
			_go_to(i)
			steer(Vector2i(-1 if way == 0 else 1, 0)))
		made.arrow_buttons.append(arrow)
	return made


func _build_card() -> void:
	_round(UiKit.plate(_stage, CARD_AT, PANEL, 0.0), 10)
	_picture = UiKit.picture(_stage, null, Rect2(CARD_AT.position, Vector2(CARD_AT.size.x, CARD_PICTURE)))
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_name = UiKit.placed(_stage, "", 50, Rect2(CARD_AT.position + Vector2(28, CARD_PICTURE + 20), Vector2(CARD_AT.size.x - 56, 64)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_help = UiKit.placed(_stage, "", 31, Rect2(CARD_AT.position + Vector2(28, CARD_PICTURE + 88), Vector2(CARD_AT.size.x - 56, 132)), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.vertical_alignment = VERTICAL_ALIGNMENT_TOP


func _rows() -> Array[Row]:
	return _sections[section].rows


func _row() -> Row:
	return _rows()[line] if line >= 0 and line < _rows().size() else null


## The controller was picked up, or put down.
func name_keys() -> void:
	for child: Node in _foot.get_children():
		child.queue_free()
	var x: float = 70.0
	var pad: bool = Pad.on
	if _sections.size() > 1:
		var turns: String = "%s %s" % [Pad.name_of(JOY_BUTTON_LEFT_SHOULDER), Pad.name_of(JOY_BUTTON_RIGHT_SHOULDER)] if pad else "Q / E"
		x = _hint(x, turns, "Section", func() -> void: go_to_section(posmod(section + 1, _sections.size())))
	x = _hint(x, "\u2191 \u2193", "Move")
	if not watching:
		x = _hint(x, "\u2190 \u2192", "Change")
		x = _hint(x, Pad.name_of(JOY_BUTTON_X) if pad else "R", "Reset", reset)
	_on_preset = line == PRESET
	if _on_preset:
		x = _hint(x, Pad.name_of(Pad.ACCEPT) if pad else "Enter", "Save as...", func() -> void: _save.pressed.emit())
	_hint(x, Pad.back_name(), "Back" if not watching else "Leave", func() -> void: back_pressed.emit())


## A key and what it does, and where the next one goes.
func _hint(x: float, key: String, words: String, press: Callable = Callable()) -> float:
	var font := load(UiKit.HEAVY) as Font
	var wide: float = font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 24.0
	var at := Vector2(x, FOOT + 23.0)
	var picture: bool = key.unicode_at(0) >= Pad.FIRST_PICTURE
	if not picture:
		_round(UiKit.plate(_foot, Rect2(at, Vector2(wide, 40)), Color.WHITE, 0.0), 7)
	UiKit.placed(_foot, key, 40 if picture else 28, Rect2(at, Vector2(wide, 40)), Color.WHITE if picture else HINT_INK, UiKit.HEAVY)
	var long: float = (load(UiKit.BOLD) as Font).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	UiKit.placed(_foot, words, 34, Rect2(at + Vector2(wide + 12, 0), Vector2(long + 4, 40)), Color.WHITE, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	if press.is_valid():
		UiKit.clear_button(_foot, words, Rect2(at - Vector2(8, 12), Vector2(wide + long + 34, 64))).pressed.connect(press)
	return x + wide + long + 54.0


func open(p_line: int = 0, p_section: int = 0) -> void:
	section = p_section
	line = p_line
	reopen()


## As it was left.
func reopen() -> void:
	_dragging = -1
	_opened_at = Time.get_ticks_msec()
	_photo.texture = _load(_rows()[0].picture)
	_picture.texture = null
	refresh()


func close() -> void:
	_photo.texture = null
	_picture.texture = null
	if _box != null:
		_box.shut()


static func _load(picture: String) -> Texture2D:
	return load(PICTURES + picture + ".jpg") as Texture2D


## True if the box for a name was open, and only that is closed.
func cancel() -> bool:
	return _box != null and _box.cancel()


func refresh() -> void:
	_follow()
	var rows: Array[Row] = _rows()
	_tab_plate.position.y = SIDE_AT.y + section * SIDE.y
	for i: int in _tabs.size():
		_tabs[i].modulate = Color.WHITE if i == section else UiKit.SOFT
	_rows_plate.size.y = rows.size() * ROW.y + PADDING * 2.0
	for i: int in _lines.size():
		_show_line(i, rows[i] if i < rows.size() else null)
	if _next != null:
		var on: bool = line == rows.size()
		UiKit.tint(_next, UiKit.ICE if on else RAISED, UiKit.INK if on else Color.WHITE, 8)
	if _settings != null:
		_preset.text = _settings.style_here()
		UiKit.tint(_preset, Color.WHITE if line == PRESET else RAISED, UiKit.INK if line == PRESET else Color.WHITE, 8)
		for arrow: Label in _preset_arrows:
			arrow.add_theme_color_override("font_color", UiKit.INK if line == PRESET else Color.WHITE)
	if _on_preset != (line == PRESET):
		name_keys()
	_show_card()


func _show_line(i: int, row: Row) -> void:
	var it: Line = _lines[i]
	var there: bool = row != null
	var bar: bool = there and row.bar
	var here: bool = there and i == line
	var opens: bool = there and row.open.is_valid()
	it.plate.visible = here
	for node: Control in [it.words, it.value, it.button] as Array[Control]:
		node.visible = there
	for node: Control in [it.low, it.full, it.knob] as Array[Control]:
		node.visible = bar
	for way: int in 2:
		it.arrows[way].visible = there and not bar and not watching and (way == 1 or not opens) and row.works()
		it.arrow_buttons[way].visible = it.arrows[way].visible and not opens
	if not there:
		return
	it.words.text = row.words
	it.value.text = row.value()
	var ink: Color = UiKit.INK if here else Color.WHITE
	if not row.works():
		ink = OFF
	it.words.add_theme_color_override("font_color", ink)
	it.value.add_theme_color_override("font_color", ink)
	for arrow: Label in it.arrows:
		arrow.add_theme_color_override("font_color", ink)
	var left: float = ROWS_AT.x + (BACK_AT + ARROW if not bar else BAR_AT + BAR.x + 10.0)
	it.value.position.x = left
	it.value.size.x = ON_AT - BACK_AT - ARROW if not bar else ROW.x - PADDING - 28.0 - (BAR_AT + BAR.x + 10.0)
	it.value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if not bar else HORIZONTAL_ALIGNMENT_RIGHT
	UiKit.shrink(it.value, it.value.size.x, 38)
	if bar:
		_colour(it.low, Color(0, 0, 0, 0.14) if here else Color(1, 1, 1, 0.2))
		_colour(it.knob, ink)
		it.full.size.x = maxf(BAR.x * row.part(), 1.0)
		it.knob.position.x = it.low.position.x + BAR.x * row.part() - 6.0


func _show_card() -> void:
	var row: Row = _row()
	if line == PRESET:
		_picture.texture = _load("style")
		_name.text = "Preset"
		_help.text = "Sim is closest to real hockey, Arcade is wilder. Save up to %d of your own." % GameSettings.MOST_SAVED
	elif row != null:
		_picture.texture = _load(row.picture)
		_name.text = row.words
		_help.text = row.tells.call() if row.tells.is_valid() else row.help
	else:
		row = _rows()[-1]
		_picture.texture = _load(row.picture)
		_name.text = _next.text if _next != null else ""
		_help.text = "Everything is set."
	UiKit.shrink(_name, _name.size.x, 50)


## Goes to what the host just changed. A preset changes a lot at once: the first one will do.
func _follow() -> void:
	if not watching:
		return
	var moved: bool = false
	for i: int in _sections.size():
		for k: int in _sections[i].rows.size():
			var row: Row = _sections[i].rows[k]
			var now: String = row.value()
			if not moved and _said.has(row) and _said[row] != now:
				moved = true
				section = i
				line = k
			_said[row] = now


## A mouse that was already lying there when the screen opened picks nothing.
func _hover(to: int) -> void:
	if _dragging >= 0 or Time.get_ticks_msec() - _opened_at < UiKit.SETTLE_MSEC:
		return
	if to < 0 or to >= _rows().size() or _rows()[to].works():
		_go_to(to)


func _go_to(to: int) -> void:
	if to == line:
		return
	line = to
	UiKit.tick()
	refresh()


func go_to_section(to: int) -> void:
	if to == section or _box != null and _box.visible:
		return
	section = to
	line = 0
	while line < _rows().size() - 1 and not _rows()[line].works():
		line += 1
	_photo.texture = _load(_rows()[0].picture)
	UiKit.tick()
	refresh()


## The shoulder buttons, or Q and E.
func change(way: int) -> void:
	go_to_section(posmod(section + way, _sections.size()))


## The mouse on a line. On a bar it can be dragged, anywhere else a click turns it.
func _on_mouse(event: InputEvent, i: int) -> void:
	if watching or i >= _rows().size() or not _rows()[i].works():
		return
	var row: Row = _rows()[i]
	var click := event as InputEventMouseButton
	var moved := event as InputEventMouseMotion
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if not row.bar:
			if click.pressed:
				_go_to(i)
				accept()
			return
		_dragging = i if click.pressed and click.position.x > BAR_AT - PADDING - 24.0 else -1
		_go_to(i)
	if _dragging == i and (click != null or moved != null):
		var part: float = clampf(((event as InputEventMouse).position.x - BAR_AT + PADDING) / BAR.x, 0.0, 1.0)
		var to: int = row.least + roundi(part * (row.most - row.least) / row.step) * row.step
		if to != int(row.now.call()):
			UiKit.tick()
			row.put.call(to)
			refresh()


func steer(way: Vector2i) -> void:
	if _box != null and _box.visible:
		_box.steer(way)
		return
	var rows: Array[Row] = _rows()
	if way.y != 0:
		var first: int = PRESET if _settings != null else 0
		var last: int = rows.size() - int(_next == null)
		var to: int = line
		for i: int in last - first + 1:
			to = wrapi(to + way.y, first, last + 1)
			if to < 0 or to >= rows.size() or rows[to].works():
				break
		_go_to(to)
	elif watching:
		return
	elif line == PRESET:
		_turn_preset(way.x)
	elif _row() != null and not _row().open.is_valid():
		UiKit.tick()
		_row().change(way.x)
		refresh()


func accept() -> void:
	if _box != null and _box.visible:
		_box.accept()
		return
	var row: Row = _row()
	if line == _rows().size():
		clicked.emit()
		finished.emit()
	elif watching:
		return
	elif line == PRESET:
		clicked.emit()
		_ask_name()
	elif row.open.is_valid():
		clicked.emit()
		row.open.call()
	elif not row.bar:
		steer(Vector2i.RIGHT)


## This line as it is in Normal.
func reset() -> void:
	if watching or _box != null and _box.visible:
		return
	if line == PRESET:
		_settings.take_style(GameSettings.NORMAL)
		_changed.call()
	elif _row() != null and not _row().open.is_valid() and _row().works():
		_row().put.call(_row().usual_now.call() if _row().usual_now.is_valid() else _row().usual)
	UiKit.tick()
	refresh()


func _turn_preset(way: int) -> void:
	UiKit.tick()
	_settings.next_style(way)
	_changed.call()
	refresh()


func _ask_name() -> void:
	var mine: int = _settings.saved_now()
	var ideas := PackedStringArray(["Friday Night", "Beer League", "Old Time Hockey", "Goon Hockey", "Playoffs", "House Rules", "Speed Hockey", "Couch Finals"])
	_box.ask("Save preset", "Keeps every rule and slider, the players and the periods.",
		_settings.saved[mine].name if mine >= 0 else _settings.chosen if _settings.chosen != "" else ideas[0], ideas, "Save",
		"Delete" if mine >= 0 else "")


func _keep(words: String) -> void:
	if _settings.save_style(words):
		_box.shut()
		_changed.call()
		refresh()
	elif GameSettings.preset_name(words) == "":
		_box.say("It needs a name.")
	elif _settings.saved.size() >= GameSettings.MOST_SAVED:
		_box.say("You have %d presets already. Delete one, or use one of their names to write over it." % GameSettings.MOST_SAVED)
	else:
		_box.say("Sim, Normal, Arcade and Custom are taken. Pick another name.")
