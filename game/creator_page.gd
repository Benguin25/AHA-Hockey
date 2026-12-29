class_name CreatorPage
extends Control
## The players you made. A list down the left; opening one puts everything about him in the
## middle. Making a new one goes one step at a time: who he is, his face, how he plays, his skills.

signal clicked
signal changed
signal back_pressed

## Looking down the list, changing somebody, or making a new one.
enum Mode { LIST, EDIT, STEPS }
enum Kind { NAME, TURN, SKILL, FACE, STYLE, BUTTON }

const STEPS: Array[String] = ["Name and number", "Face", "Play style", "Fine tune skills"]
const ASKS: Array[String] = ["Who is he?", "What does he look like?", "How does he play?", "Anything to change?"]
## In the order of ProCreator.STYLES.
const STYLE_HELP: Array[String] = ["A bit of everything.", "A great shot. Checks like he's sorry about it.", "Finds the open man. Shoots like he's afraid of the puck.",
	"Fast. He gets there first and then thinks about it.", "Steals pucks and stays with his man.", "Hits like a truck and skates like one too."]
const FACES := "res://assets/menu/face_%d.jpg"
const LEFT: float = 70.0
const LIST_WIDE: float = 420.0
const LIST_TOP: float = 176.0
const CARD: float = 88.0
const MID: float = 540.0
const WIDE: float = 720.0
const ROW: float = 60.0
const TALL_ROW: float = 74.0
const STYLE_ROW: float = 98.0
const TILE: float = 226.0
const GAP: float = 14.0
const PAD: float = 10.0
const VALUE_AT: float = 330.0
const ARROW: float = 56.0
const BAR: float = 250.0
const FOOT: float = 995.0
const BUTTON := Vector2(220, 64)
const PANEL := Color(0.045, 0.063, 0.1, 0.94)
const RAISED := Color(0.16, 0.19, 0.24, 0.96)


## One thing that can be lit up in the middle.
class Line:
	extends RefCounted
	var kind: Kind
	var which: int = 0
	var box: Rect2
	var plate: Panel
	## What is dark on white while it is lit, and light otherwise.
	var ink: Array[Label] = []
	var value: Label
	var full: ColorRect
	var press: Callable
	## Turned one way or the other.
	var turn: Callable
	var show: Callable
	var button: Button


var settings: GameSettings
var mode: Mode = Mode.LIST
## In the list: one of the players, or one past the last to make a new one.
var who: int = 0
var step: int = 0
var line: int = 0
var _new := CreatedPlayer.new()
var _style: int = 0
## The one his skills came from. Going back and forth keeps what was changed since.
var _worn_style: int = 0
var _lines: Array[Line] = []
var _tuning: ProTuning = load("res://tuning/pro.tres") as ProTuning
var _men: MenuMen
var _slot: Control
var _photo: TextureRect
var _stage: Control
var _heading: Label
var _card: Panel
var _title: Label
var _sums: Label
var _side: Control
var _middle: Control
var _foot: Control
var _points: Label
var _name: LineEdit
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
	UiKit.fade(self, Rect2(), Vector2.RIGHT, Vector2(0.55, 0), Color(UiKit.NIGHT, 0.94), Color(UiKit.NIGHT, 0.0), Vector2(0.8, 0))
	var foot := ColorRect.new()
	foot.color = Color(UiKit.NIGHT, 0.86)
	foot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foot.anchor_top = FOOT / 1080.0
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot)
	_stage = UiKit.stage(self)
	_heading = UiKit.placed(_stage, "", 80, Rect2(LEFT, 44, 900, 100), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_card = UiKit.round_off(UiKit.plate(_stage, Rect2(1290, 40, 584, 134), Color(UiKit.NIGHT, 0.86), 0.0), 10)
	_title = UiKit.placed(_stage, "", 60, Rect2(1290, 48, 560, 70), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	_sums = UiKit.placed(_stage, "", 36, Rect2(1290, 118, 560, 46), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_side = _layer()
	_middle = _layer()
	_foot = _layer()


func _layer() -> Control:
	var node := Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(node)
	return node


# ---- opening and moving about ----

func open() -> void:
	_opened_at = Time.get_ticks_msec()
	_photo.texture = load(TeamSelect.rink_picture(settings.team)) as Texture2D
	_men.sit(_slot)
	_men.open()
	if settings.made.is_empty():
		_begin()
	else:
		who = maxi(settings.starring, 0)
		_go_mode(Mode.LIST)


func close() -> void:
	_stop_typing()
	_men.close()
	_photo.texture = null


## One step back. False if that is off this page.
func go_back() -> bool:
	_stop_typing()
	if mode == Mode.EDIT:
		_go_mode(Mode.LIST)
		return true
	if mode == Mode.STEPS:
		if step > 0:
			_go_step(step - 1)
			return true
		if not settings.made.is_empty():
			who = settings.made.size()
			_go_mode(Mode.LIST)
			return true
	return false


func _go_mode(to: Mode) -> void:
	mode = to
	line = 0
	_lay_out()


## Somebody new, from the first step.
func _begin() -> void:
	_new = CreatedPlayer.new()
	_new.face = settings.made.size() % PlayerRig.TONES.size()
	_style = 0
	_worn_style = 0
	step = 0
	_go_mode(Mode.STEPS)


func _go_step(to: int) -> void:
	_stop_typing()
	step = to
	line = _new.face if step == 1 else _style if step == 2 else 0
	_lay_out()


## Whoever is on the screen, or null while New player is lit.
func him() -> CreatedPlayer:
	if mode == Mode.STEPS:
		return _new
	return settings.made[who] if who < settings.made.size() else null


# ---- drawing it ----

func _lay_out() -> void:
	for part: Control in [_side, _middle] as Array[Control]:
		for child: Node in part.get_children():
			child.queue_free()
	_lines = []
	_name = null
	_points = null
	_heading.text = "Create a player" if mode == Mode.STEPS else "Your players"
	if mode == Mode.STEPS:
		_draw_steps()
	else:
		_draw_list()
	if mode == Mode.STEPS:
		_draw_step()
	elif him() != null:
		_draw_him()
	else:
		UiKit.placed(_middle, "He starts for whatever team you pick, online too.", 38, Rect2(MID, LIST_TOP + 14, WIDE, 60), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	name_keys()
	refresh()


func _draw_list() -> void:
	var most: int = settings.made.size() + int(settings.made.size() < GameSettings.MOST_MADE)
	for i: int in most:
		var on: bool = i == who
		var box := Rect2(LEFT, LIST_TOP + i * (CARD + 8.0), LIST_WIDE, CARD)
		var ink: Color = UiKit.INK if on else Color.WHITE
		UiKit.round_off(UiKit.plate(_side, box, Color.WHITE if on else PANEL, 0.0), 10)
		if i == settings.made.size():
			UiKit.placed(_side, "+  New player", 40, box, ink, UiKit.HEAVY)
		else:
			var one: CreatedPlayer = settings.made[i]
			UiKit.picture(_side, load(FACES % one.face) as Texture2D, Rect2(box.position + Vector2(8, 8), Vector2(CARD - 16, CARD - 16)))
			var x: float = box.position.x + CARD + 8.0
			UiKit.shrink(UiKit.placed(_side, one.name, 40, Rect2(x, box.position.y + 2, LIST_WIDE - CARD - 24, 50), ink, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT), LIST_WIDE - CARD - 24, 40)
			UiKit.placed(_side, "#%d" % one.number, 28, Rect2(x, box.position.y + 46, 80, 36), Color(ink, 0.7), UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
			if i == settings.starring:
				UiKit.round_off(UiKit.plate(_side, Rect2(x + 74, box.position.y + 48, 156, 32), UiKit.GREEN, 0.0), 6)
				UiKit.placed(_side, "In your lineup", 25, Rect2(x + 74, box.position.y + 47, 156, 32), UiKit.INK, UiKit.HEAVY)
		var button: Button = UiKit.clear_button(_side, "New player" if i == settings.made.size() else settings.made[i].name, box)
		button.pressed.connect(func() -> void:
			_stop_typing()
			who = i
			_open_him())


func _draw_steps() -> void:
	for i: int in STEPS.size():
		var y: float = LIST_TOP + 14.0 + i * 100.0
		var ahead: bool = i > step
		var ink := Color(1, 1, 1, 0.45 if ahead else 1.0)
		UiKit.round_off(UiKit.plate(_side, Rect2(LEFT, y, 64, 64), UiKit.GREEN if i < step else Color.WHITE if i == step else RAISED, 0.0), 32)
		UiKit.placed(_side, str(i + 1), 40, Rect2(LEFT, y, 64, 64), ink if ahead else UiKit.INK, UiKit.HEAVY)
		var said: String = ""
		if not ahead and i < step:
			said = ["#%d  %s" % [_new.number, _new.name], "%d of %d" % [_new.face + 1, PlayerRig.TONES.size()], ProCreator.STYLES[_style], ""][i]
		UiKit.placed(_side, STEPS[i], 40, Rect2(LEFT + 84, y - 4 if said != "" else y + 8, LIST_WIDE - 84, 48), ink, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
		if said != "":
			UiKit.placed(_side, said, 30, Rect2(LEFT + 84, y + 38, LIST_WIDE - 84, 36), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
			UiKit.clear_button(_side, STEPS[i], Rect2(LEFT, y, LIST_WIDE, 64)).pressed.connect(func() -> void:
				clicked.emit()
				_go_step(i))


## Everything about the one who is open.
func _draw_him() -> void:
	var rows: int = 5 + Skills.NAMES.size()
	UiKit.round_off(UiKit.plate(_middle, Rect2(MID, LIST_TOP, WIDE, rows * ROW + 60 + PAD * 2.0), PANEL, 0.0), 10)
	var y: float = LIST_TOP + PAD
	_turn_line(y, ROW, "In your lineup", func() -> String: return "Yes" if who == settings.starring else "No",
		func(_way: int) -> void: settings.starring = -1 if who == settings.starring else who)
	_who_lines(y + ROW, ROW)
	_turn_line(y + ROW * 4.0, ROW, "Face", func() -> String: return "%d of %d" % [him().face + 1, PlayerRig.TONES.size()],
		func(way: int) -> void: him().face = posmod(him().face + way, PlayerRig.TONES.size()))
	_skill_lines(y + ROW * 5.0, ROW)
	_button("Delete", Rect2(MID, y + rows * ROW + 78, 180, 56), _delete)


## Name, number and which way he shoots.
func _who_lines(y: float, tall: float) -> void:
	_name_line(y, tall)
	_turn_line(y + tall, tall, "Number", func() -> String: return str(him().number),
		func(way: int) -> void: him().number = posmod(him().number - 1 + way, CreatedPlayer.TOP_NUMBER) + 1)
	_turn_line(y + tall * 2.0, tall, "Shoots", func() -> String: return "Left" if him().left else "Right",
		func(_way: int) -> void: him().left = not him().left)


func _skill_lines(y: float, tall: float) -> void:
	for i: int in Skills.NAMES.size():
		_skill_line(y + i * tall, tall, i)
	_points = UiKit.placed(_middle, "", 38, Rect2(MID + 28, y + Skills.NAMES.size() * tall + 4, 400, 54), UiKit.GOLD, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)


func _draw_step() -> void:
	var y: float = LIST_TOP + 74.0
	UiKit.placed(_middle, ASKS[step], 52, Rect2(MID, LIST_TOP - 4, WIDE, 64), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	match step:
		0:
			UiKit.round_off(UiKit.plate(_middle, Rect2(MID, y, WIDE, TALL_ROW * 3.0 + PAD * 2.0), PANEL, 0.0), 10)
			_who_lines(y + PAD, TALL_ROW)
		1:
			for i: int in PlayerRig.TONES.size():
				_face_tile(i, Rect2(MID + (i % 3) * (TILE + GAP), y + (i / 3) * (TILE + GAP), TILE, TILE))
		2:
			for i: int in ProCreator.STYLES.size():
				_style_line(i, Rect2(MID, y + i * (STYLE_ROW + 6.0), WIDE, STYLE_ROW))
		3:
			UiKit.round_off(UiKit.plate(_middle, Rect2(MID, y, WIDE, TALL_ROW * Skills.NAMES.size() + 60 + PAD * 2.0), PANEL, 0.0), 10)
			_skill_lines(y + PAD, TALL_ROW)
	_button("Back", Rect2(Vector2(MID, FOOT - 80), BUTTON), func() -> void: back_pressed.emit())
	_button("Create" if step == STEPS.size() - 1 else "Next", Rect2(Vector2(MID + BUTTON.x + GAP, FOOT - 80), Vector2(WIDE - BUTTON.x - GAP, BUTTON.y)), _next)


func _add(kind: Kind, box: Rect2, words: String) -> Line:
	var one := Line.new()
	one.kind = kind
	one.box = box
	one.plate = UiKit.round_off(UiKit.plate(_middle, box, Color.WHITE, 0.0), 8)
	one.button = UiKit.clear_button(_middle, words, box)
	var at: int = _lines.size()
	one.button.mouse_entered.connect(_look_at.bind(at))
	one.button.pressed.connect(func() -> void:
		_click(at)
		accept())
	_lines.append(one)
	return one


func _row(kind: Kind, y: float, tall: float, words: String) -> Line:
	UiKit.plate(_middle, Rect2(MID + PAD, y + tall - 1, WIDE - PAD * 2.0, 1), Color(1, 1, 1, 0.08), 0.0)
	var one: Line = _add(kind, Rect2(MID + PAD, y, WIDE - PAD * 2.0, tall), words)
	one.ink.append(UiKit.placed(_middle, words, 38, Rect2(MID + 28, y, 280, tall), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
	return one


func _turn_line(y: float, tall: float, words: String, show_it: Callable, turn: Callable) -> void:
	var one: Line = _row(Kind.TURN, y, tall, words)
	one.show = show_it
	one.turn = turn
	var right: float = MID + WIDE - PAD - ARROW
	one.value = UiKit.placed(_middle, "", 38, Rect2(MID + VALUE_AT + ARROW, y, right - MID - VALUE_AT - ARROW, tall), Color.WHITE, UiKit.HEAVY)
	one.ink.append(one.value)
	_arrows(one, y, tall, words, right)


func _arrows(one: Line, y: float, tall: float, words: String, right: float) -> void:
	var at: int = _lines.size() - 1
	for way: int in [-1, 1]:
		var box := Rect2(MID + VALUE_AT if way < 0 else right, y, ARROW, tall)
		one.ink.append(UiKit.placed(_middle, "\u2039" if way < 0 else "\u203a", 40, box, Color.WHITE, UiKit.HEAVY))
		var arrow: Button = UiKit.clear_button(_middle, words + (" down" if way < 0 else " up"), box)
		arrow.mouse_entered.connect(_look_at.bind(at))
		arrow.pressed.connect(func() -> void:
			_click(at)
			_turn(way))


func _skill_line(y: float, tall: float, skill: int) -> void:
	var one: Line = _row(Kind.SKILL, y, tall, Skills.NAMES[skill])
	one.which = skill
	one.show = func() -> String: return str(him().skills[skill])
	one.turn = func(way: int) -> void: him().turn_skill(skill, way)
	var back := Rect2(MID + VALUE_AT, y + tall * 0.5 - 8, BAR, 16)
	UiKit.round_off(UiKit.plate(_middle, back, Color(0.5, 0.55, 0.62, 0.45), 0.0), 8)
	one.full = ColorRect.new()
	one.full.color = UiKit.ICE
	one.full.position = back.position
	one.full.size = back.size
	one.full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_middle.add_child(one.full)
	one.value = UiKit.placed(_middle, "", 38, Rect2(MID + WIDE - PAD - 110, y, 90, tall), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	one.ink.append(one.value)
	# Click or drag anywhere on it.
	var at: int = _lines.size() - 1
	var grip := Control.new()
	grip.position = Vector2(back.position.x - 10, y)
	grip.size = Vector2(BAR + 20, tall)
	_middle.add_child(grip)
	grip.mouse_entered.connect(_look_at.bind(at))
	grip.gui_input.connect(func(event: InputEvent) -> void:
		var press := event as InputEventMouseButton
		var drag := event as InputEventMouseMotion
		var x: float = -1.0
		if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
			x = press.position.x
			_click(at)
		elif drag != null and drag.button_mask & MOUSE_BUTTON_MASK_LEFT:
			x = drag.position.x
		if x < 0.0:
			return
		var want: int = roundi(lerpf(Skills.LEAST, Skills.MOST, clampf((x - 10.0) / BAR, 0.0, 1.0)))
		if want != him().skills[skill]:
			him().turn_skill(skill, want - him().skills[skill])
			_tell())


func _name_line(y: float, tall: float) -> void:
	_row(Kind.NAME, y, tall, "Name")
	var at: int = _lines.size() - 1
	_name = LineEdit.new()
	_name.position = Vector2(MID + VALUE_AT, y + 5)
	_name.size = Vector2(WIDE - VALUE_AT - PAD - 6, tall - 10)
	_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.max_length = GameSettings.NAME_LENGTH
	_name.focus_mode = Control.FOCUS_CLICK
	_name.add_theme_font_override("font", load(UiKit.HEAVY) as Font)
	_name.add_theme_font_size_override("font_size", 38)
	_name.add_theme_stylebox_override("normal", UiKit.panel(RAISED, 0.0, 4.0))
	var typing: StyleBoxFlat = UiKit.panel(RAISED, 0.0, 4.0)
	typing.set_border_width_all(4)
	typing.border_color = UiKit.ICE
	_name.add_theme_stylebox_override("focus", typing)
	_name.text = him().name
	var field: LineEdit = _name
	var man: CreatedPlayer = him()
	field.text_submitted.connect(func(_words: String) -> void: field.release_focus())
	field.focus_entered.connect(func() -> void: _click(at))
	field.focus_exited.connect(func() -> void:
		man.name = GameSettings.clean_name(field.text)
		_tell())
	_middle.add_child(field)


func _face_tile(which: int, box: Rect2) -> void:
	var one: Line = _add(Kind.FACE, box, "Face %d" % (which + 1))
	one.which = which
	UiKit.picture(_middle, load(FACES % which) as Texture2D, box.grow(-8.0))


func _style_line(which: int, box: Rect2) -> void:
	UiKit.round_off(UiKit.plate(_middle, box, PANEL, 0.0), 8)
	var one: Line = _add(Kind.STYLE, box, ProCreator.STYLES[which])
	one.which = which
	one.ink.append(UiKit.placed(_middle, ProCreator.STYLES[which], 44, Rect2(box.position + Vector2(28, 5), Vector2(WIDE - 56, 50)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
	var help: Label = UiKit.placed(_middle, STYLE_HELP[which], 30, Rect2(box.position + Vector2(28, 52), Vector2(WIDE - 56, 38)), Color.WHITE, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.shrink(help, WIDE - 56, 30)
	one.ink.append(help)


func _button(words: String, box: Rect2, press: Callable) -> void:
	UiKit.round_off(UiKit.plate(_middle, box, RAISED, 0.0), 8)
	var one: Line = _add(Kind.BUTTON, box, words)
	one.press = press
	one.ink.append(UiKit.placed(_middle, words, 38, box, Color.WHITE, UiKit.HEAVY))


func refresh() -> void:
	var man: CreatedPlayer = him()
	var open_now: bool = mode != Mode.LIST
	for i: int in _lines.size():
		var one: Line = _lines[i]
		var on: bool = open_now and i == line
		# What was picked stays marked while Next is lit.
		var picked: bool = one.kind == Kind.FACE and one.which == _new.face or one.kind == Kind.STYLE and one.which == _style
		one.plate.visible = on or picked
		one.plate.self_modulate = Color.WHITE if on else UiKit.ICE
		for label: Label in one.ink:
			label.add_theme_color_override("font_color", UiKit.INK if on or picked else Color.WHITE)
		if one.value != null:
			one.value.text = one.show.call()
		if one.kind == Kind.SKILL:
			one.full.size.x = maxf(BAR * inverse_lerp(Skills.LEAST, Skills.MOST, man.skills[one.which]), 1.0)
	_middle.modulate.a = 1.0 if open_now or man == null else 0.62
	_men.show_one(settings.team, settings.wear[0] as League.Wear, man)
	_card.visible = man != null
	_title.text = "#%d  %s" % [man.number, man.name] if man != null else ""
	_sums.text = "Offense %d   Defense %d" % [Skills.offense(man.skills), Skills.defense(man.skills)] if man != null else ""
	if _points != null:
		_points.text = "%d points left" % man.points_left()
	if _name != null and not _name.has_focus():
		_name.text = man.name


## The controller was picked up, or put down.
func name_keys() -> void:
	for child: Node in _foot.get_children():
		child.queue_free()
	var x: float = UiKit.hint(_foot, FOOT, LEFT, "\u2191 \u2193", "Move")
	if mode != Mode.LIST:
		x = UiKit.hint(_foot, FOOT, x, "\u2190 \u2192", "Change")
	x = UiKit.hint(_foot, FOOT, x, Pad.name_of(Pad.ACCEPT) if Pad.on else "Enter", "Pick" if mode != Mode.LIST else "New player" if him() == null else "Edit")
	if mode != Mode.STEPS:
		if him() != null:
			x = UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_X) if Pad.on else "R", "Out of lineup" if who == settings.starring else "Into lineup", press_square)
		if settings.made.size() < GameSettings.MOST_MADE:
			x = UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_Y) if Pad.on else "N", "New player", press_triangle)
	UiKit.hint(_foot, FOOT, x, Pad.back_name(), "Back", func() -> void: back_pressed.emit())


# ---- doing things ----

func _tell() -> void:
	if mode == Mode.EDIT:
		changed.emit()
		_redraw_list()
		name_keys()
	refresh()


## His name, face and place in the lineup show there too.
func _redraw_list() -> void:
	for child: Node in _side.get_children():
		child.queue_free()
	_draw_list()


func _open_him() -> void:
	clicked.emit()
	if him() == null:
		_begin()
	else:
		_go_mode(Mode.EDIT)


## Somebody new, from anywhere but the middle of making one.
func press_triangle() -> void:
	if mode != Mode.STEPS and settings.made.size() < GameSettings.MOST_MADE:
		_stop_typing()
		clicked.emit()
		_begin()


## In or out of your lineup, without opening him.
func press_square() -> void:
	if mode == Mode.STEPS or him() == null:
		return
	_stop_typing()
	settings.starring = -1 if who == settings.starring else who
	clicked.emit()
	changed.emit()
	_redraw_list()
	name_keys()
	refresh()


func _next() -> void:
	clicked.emit()
	if step == 2 and _style != _worn_style:
		_worn_style = _style
		_new.skills = style_skills(_style)
	if step < STEPS.size() - 1:
		_go_step(step + 1)
		return
	settings.made.append(_new)
	who = settings.made.size() - 1
	settings.starring = who
	changed.emit()
	_go_mode(Mode.LIST)


## An average man with this style, and the points that are left are yours.
func style_skills(style: int) -> PackedInt32Array:
	var skills: PackedInt32Array = CreatedPlayer.new().skills
	for i: int in skills.size():
		skills[i] = clampi(skills[i] + _tuning.styles[style][i], Skills.LEAST, Skills.MOST)
	return skills


func _delete() -> void:
	clicked.emit()
	settings.made.remove_at(who)
	if settings.starring == who:
		settings.starring = -1
	elif settings.starring > who:
		settings.starring -= 1
	who = maxi(who - 1, 0)
	changed.emit()
	if settings.made.is_empty():
		_begin()
	else:
		_go_mode(Mode.LIST)


func _stop_typing() -> void:
	if _name != null and _name.has_focus():
		_name.release_focus()


## The mouse passing over something. It leaves him alone while he types, a mouse that was
## already lying there picks nothing, and nothing lights up in somebody who is not open.
## Faces and styles have to be clicked, or the way to Next would change them.
func _look_at(to: int) -> void:
	if _lines[to].kind in [Kind.FACE, Kind.STYLE]:
		return
	if mode != Mode.LIST and Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC and (_name == null or not _name.has_focus()):
		_go_to(to)


## A click on somebody who is only looked at opens him.
func _click(at: int) -> void:
	if mode == Mode.LIST:
		mode = Mode.EDIT
		name_keys()
	if _lines[at].kind != Kind.NAME:
		_stop_typing()
	line = at
	refresh()


func _go_to(to: int) -> void:
	if to != line:
		line = to
		UiKit.tick()
		_follow()
		refresh()


## Faces and styles are worn as soon as they are lit.
func _follow() -> void:
	if _lines[line].kind == Kind.FACE:
		_new.face = _lines[line].which
	elif _lines[line].kind == Kind.STYLE:
		_style = _lines[line].which


func _turn(way: int) -> void:
	if _lines[line].turn.is_valid():
		_lines[line].turn.call(way)
		UiKit.tick()
		_tell()


func steer(way: Vector2i) -> void:
	if mode == Mode.LIST:
		var to: int = clampi(who + way.y, 0, settings.made.size() - int(settings.made.size() == GameSettings.MOST_MADE))
		if way.x > 0:
			_open_him()
		elif to != who:
			who = to
			UiKit.tick()
			_lay_out()
	elif way.x != 0 and _lines[line].turn.is_valid():
		_turn(way.x)
	else:
		_go_to(_nearest(way))


## The next thing that way, or where he is.
func _nearest(way: Vector2i) -> int:
	var from: Rect2 = _lines[line].box
	var best: int = line
	var least: float = INF
	for i: int in _lines.size():
		var away: Vector2 = _lines[i].box.get_center() - from.get_center()
		var ahead: float = away.dot(Vector2(way))
		var aside: float = absf(away.dot(Vector2(way.y, way.x)))
		if i == line or ahead < 8.0 or way.x != 0 and aside > 8.0:
			continue
		if ahead + aside * 0.4 < least:
			least = ahead + aside * 0.4
			best = i
	return best


func accept() -> void:
	if mode == Mode.LIST:
		_open_him()
		return
	var one: Line = _lines[line]
	match one.kind:
		Kind.BUTTON:
			one.press.call()
		Kind.NAME:
			_name.grab_focus()
			_name.select_all()
		Kind.FACE, Kind.STYLE:
			_follow()
			_next()
		Kind.TURN:
			_turn(1)
