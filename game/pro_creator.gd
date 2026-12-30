class_name ProCreator
extends Control
## The start of a career, in three parts: who he is, how he plays, and how the career goes.

signal clicked
signal back_pressed
signal made(player: CreatedPlayer, position: int, size: int, length: int, plan: ProCareer.Plan, level: int)

enum Section { PLAYER, STYLE, CAREER }

const SECTIONS: Array[String] = ["Player", "Style", "Career"]
const STYLES: Array[String] = ["All-rounder", "Sniper", "Playmaker", "Speedster", "Two-way", "Enforcer"]
const STYLE_HELP: Array[String] = ["A bit of everything. You decide later what to train.", "A great shot, and not much else yet.", "Finds the open man. Shoots like he's afraid of the puck.",
	"Fast. He gets there first and then thinks about it.", "Steals pucks and stays with his man. The coach's favourite.", "Hits like a truck and skates like one too."]
const POSITION_HELP: Array[String] = ["Passes, and takes the faceoffs.", "Shoots, and gets to the net.", "Hits, blocks and stops them."]
const WAYS: Array[String] = ["Tryout and draft", "Preferred teams", "Pick my team"]
const WAY_HELP: Array[String] = ["One tryout game, and then any team can take you.", "Name up to three teams. They draft you if they can, and a good tryout helps.", "No tryout. You start there on the last line."]
const WISHES: Array[String] = ["First choice", "Second choice", "Third choice"]
## The line of the button that starts it.
const START: int = 100
const LEFT: float = 70.0
const WIDE: float = 1080.0
const TOP: float = 246.0
const ROW: float = 74.0
const PADDING: float = 12.0
const MOST_ROWS: int = 9
const VALUE_AT: float = 760.0
const ARROW: float = 60.0
const FOOT: float = 995.0
const TABS: Array[float] = [140.0, 124.0, 146.0]
const HELP_AT := Rect2(1200, 768, 650, 206)
const START_AT := Rect2(1550, 1005, 300, 64)
const PANEL := Color(0.045, 0.063, 0.1, 0.94)
const RAISED := Color(0.16, 0.19, 0.24, 0.96)

var section: int = Section.PLAYER
var line: int = 0
var _him := CreatedPlayer.new()
var _position: int = 0
var _style: int = 0
var _size: int = 5
var _length: int = 0
var _lengths: PackedInt32Array
var _way: int = ProCareer.Way.DRAFT
## Clubs, or -1 for nobody in particular.
var _wishes: Array[int] = [0, -1, -1]
## Where he is from, counted from the first country.
var _country: int = 0
var _level: int = 0
var _injuries: int = 1
var _trades: int = 1
var _club: int = 0
var _idea: int = -1
var _warns: bool = false
var _tuning: ProTuning = load("res://tuning/pro.tres") as ProTuning
var _men: MenuMen
var _slot: Control
var _photo: TextureRect
var _stage: Control
var _tabs: Array[Button] = []
var _back_plate: Panel
var _plates: Array[Panel] = []
var _rules: Array[Panel] = []
var _names: Array[Label] = []
var _values: Array[Label] = []
var _hovers: Array[Button] = []
## Two for each line: back and forward.
var _arrows: Array[Label] = []
var _arrow_buttons: Array[Button] = []
var _name: LineEdit
var _bars: Control
var _title: Label
var _help: Label
var _start: Button
var _foot: Control
var _opened_at: int = 0


func build(men: MenuMen) -> void:
	_men = men
	_lengths = (load("res://tuning/season.tres") as SeasonTuning).lengths
	_length = _lengths[0]
	UiKit.cover(self, Color8(11, 14, 21))
	_photo = UiKit.backdrop(self)
	_photo.modulate = Color(0.5, 0.5, 0.55)
	_slot = Control.new()
	_slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_slot)
	UiKit.fade(self, Rect2(), Vector2.RIGHT, Vector2(0.5, 0), Color(UiKit.NIGHT, 0.95), Color(UiKit.NIGHT, 0.0), Vector2(0.78, 0))
	var foot := ColorRect.new()
	foot.color = Color(UiKit.NIGHT, 0.86)
	foot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foot.anchor_top = FOOT / 1080.0
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot)
	_stage = UiKit.stage(self)
	UiKit.placed(_stage, "New career", 80, Rect2(LEFT, 44, 900, 100), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	var x: float = LEFT
	for i: int in SECTIONS.size():
		var tab: Button = UiKit.pill(_stage, SECTIONS[i], 38, Rect2(x, 150, TABS[i], 67), RAISED, Color.WHITE, 8)
		tab.pressed.connect(go_to_section.bind(i))
		_tabs.append(tab)
		x += TABS[i] + 14.0
	_back_plate = UiKit.round_off(UiKit.plate(_stage, Rect2(LEFT, TOP, WIDE, ROW), PANEL, 0.0), 10)
	for i: int in MOST_ROWS:
		_build_line(i)
	_build_name()
	_bars = Control.new()
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_bars)
	UiKit.round_off(UiKit.plate(_stage, HELP_AT, PANEL, 0.0), 10)
	_title = UiKit.placed(_stage, "", 46, Rect2(HELP_AT.position + Vector2(30, 14), Vector2(HELP_AT.size.x - 60, 60)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_help = UiKit.placed(_stage, "", 32, Rect2(HELP_AT.position + Vector2(30, 76), Vector2(HELP_AT.size.x - 60, 124)), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_start = UiKit.pill(_stage, "Start career", 40, START_AT, Color.WHITE, UiKit.INK, 8)
	_start.mouse_entered.connect(_look_at.bind(START))
	_start.pressed.connect(func() -> void:
		_go_to(START)
		accept())
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_foot)
	name_keys()


func _build_line(i: int) -> void:
	var at := Vector2(LEFT + PADDING, TOP + PADDING + i * ROW)
	var wide: float = WIDE - PADDING * 2.0
	_rules.append(UiKit.plate(_stage, Rect2(at + Vector2(0, ROW - 1), Vector2(wide, 1)), Color(1, 1, 1, 0.08), 0.0))
	_plates.append(UiKit.round_off(UiKit.plate(_stage, Rect2(at, Vector2(wide, ROW)), Color.WHITE, 0.0), 8))
	_names.append(UiKit.placed(_stage, "", 38, Rect2(at.x + 28, at.y, 500, ROW), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
	_values.append(UiKit.placed(_stage, "", 38, Rect2(VALUE_AT + ARROW, at.y, LEFT + WIDE - PADDING - VALUE_AT - ARROW * 2.0 - 10.0, ROW), Color.WHITE, UiKit.HEAVY))
	var hover: Button = UiKit.clear_button(_stage, "", Rect2(at, Vector2(wide, ROW)))
	hover.mouse_entered.connect(_look_at.bind(i))
	hover.pressed.connect(func() -> void:
		_go_to(i)
		accept())
	_hovers.append(hover)
	for way: int in [-1, 1]:
		var box := Rect2(VALUE_AT if way < 0 else LEFT + WIDE - PADDING - ARROW - 10.0, at.y, ARROW, ROW)
		_arrows.append(UiKit.placed(_stage, "\u2039" if way < 0 else "\u203a", 40, box, Color.WHITE, UiKit.HEAVY))
		var arrow: Button = UiKit.clear_button(_stage, "", box)
		arrow.mouse_entered.connect(_look_at.bind(i))
		arrow.pressed.connect(func() -> void:
			_go_to(i)
			_turn(way))
		_arrow_buttons.append(arrow)


func _build_name() -> void:
	_name = LineEdit.new()
	_name.position = Vector2(VALUE_AT + ARROW, TOP + PADDING + 6)
	_name.size = Vector2(LEFT + WIDE - PADDING - VALUE_AT - ARROW * 2.0 - 10.0, ROW - 12)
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
	_name.text_submitted.connect(func(_words: String) -> void: _name.release_focus())
	_name.focus_entered.connect(func() -> void: _go_to(0))
	_name.focus_exited.connect(func() -> void:
		_him.name = GameSettings.clean_name(_name.text)
		refresh())
	_stage.add_child(_name)


# ---- what there is to choose ----

func _rows() -> Array[SettingsPage.Row]:
	var made_rows: Array[SettingsPage.Row] = []
	var on_off: Array = ["Off", "On"]
	match section:
		Section.PLAYER:
			var named := SettingsPage.Row.new()
			named.words = "Name"
			named.help = "It goes on his back. Click it to type."
			made_rows.append(named)
			var number := _choice("Number", "Nobody else on his team wears it.", func() -> int: return _him.number, func(to: int) -> void: _him.number = to, [])
			number.least = 1
			number.most = CreatedPlayer.TOP_NUMBER
			number.shown = func(at: int) -> String: return str(at)
			made_rows.append(number)
			made_rows.append(_choice("Shoots", "Which side his stick is on.", func() -> int: return int(_him.left), func(to: int) -> void: _him.left = to == 1, ["Right", "Left"]))
			var faces: Array = range(PlayerRig.TONES.size()).map(func(i: int) -> String: return "%d of %d" % [i + 1, PlayerRig.TONES.size()])
			made_rows.append(_choice("Face", "What he looks like without a visor full of ice.", func() -> int: return _him.face, func(to: int) -> void: _him.face = to, faces))
			made_rows.append(_choice("Country", "Have a good season and they call you up for a World Cup before the next one.", func() -> int: return _country, func(to: int) -> void: _country = to,
				League.teams_of(League.Group.INTERNATIONAL).map(func(which: int) -> String: return League.club(which).city)))
		Section.STYLE:
			made_rows.append(_choice("Position", POSITION_HELP[_position], func() -> int: return _position, func(to: int) -> void: _position = to, ProLines.WORDS))
			made_rows.append(_choice("Play style", STYLE_HELP[_style], func() -> int: return _style, func(to: int) -> void: _style = to, STYLES))
		Section.CAREER:
			made_rows.append(_choice("How you start", WAY_HELP[_way], func() -> int: return _way, func(to: int) -> void: _way = to, WAYS))
			if _way == ProCareer.Way.PICK:
				made_rows.append(_team("Team", 0))
			elif _way == ProCareer.Way.WISHES:
				for i: int in ProCareer.MOST_WISHES:
					made_rows.append(_team(WISHES[i], i))
			made_rows.append(_choice("Players", "Three skaters a side, or the full five. It stays like this for the whole career.", func() -> int: return GameSettings.PLAYERS.find(_size),
				func(to: int) -> void: _size = GameSettings.PLAYERS[to], GameSettings.PLAYERS.map(func(many: int) -> String: return "%d on %d" % [many, many])))
			made_rows.append(_choice("Season", "How many games each season has, before the playoffs.", func() -> int: return _lengths.find(_length),
				func(to: int) -> void: _length = _lengths[to], Array(_lengths).map(func(games: int) -> String: return "%d games" % games)))
			made_rows.append(_choice("Difficulty", "How good everybody else is. You can change it later in Match settings.", func() -> int: return _level, func(to: int) -> void: _level = to, GameSettings.LEVEL_NAMES))
			made_rows.append(_choice("Injuries", "On: a bad one costs you a few games. Off: nobody gets hurt.", func() -> int: return _injuries, func(to: int) -> void: _injuries = to, on_off))
			made_rows.append(_choice("Trades", "Any time: a team can trade or cut you in a slump. Only if I ask: you stay until you want to go.", func() -> int: return _trades,
				func(to: int) -> void: _trades = to, ["Only if I ask", "Any time"]))
	return made_rows


static func _choice(words: String, help: String, now: Callable, put: Callable, names: Array) -> SettingsPage.Row:
	return SettingsPage.Row.choice(words, "", help, now, put, 0, names)


## One of the teams he wants. The second and the third may be nobody, and nobody is named twice.
func _team(words: String, which: int) -> SettingsPage.Row:
	var row: SettingsPage.Row = _choice(words, WAY_HELP[_way], func() -> int: return _wishes[which], func(to: int) -> void: _wishes[which] = to, [])
	row.least = 0 if which == 0 else -1
	row.most = League.SIZES[0] - 1
	row.shown = func(at: int) -> String: return "Anybody" if at < 0 else League.club(at).nickname
	row.turn = func(way: int) -> void:
		for i: int in League.SIZES[0] + 1:
			_wishes[which] = wrapi(_wishes[which] + way, row.least, row.most + 1)
			if _wishes[which] < 0 or _wishes.count(_wishes[which]) == 1:
				break
	return row


## The jersey he stands there in.
func _shown_club() -> int:
	return _club if _way == ProCareer.Way.DRAFT else _wishes[0]


# ---- the screen ----

## warns says there is a career that starting this one ends.
func open(club: int, star: CreatedPlayer, warns: bool, level: int = 0) -> void:
	_club = club
	_warns = warns
	_level = level
	if star != null and _him.name == CreatedPlayer.new().name:
		_him = CreatedPlayer.from_save(star.to_save())
	if _wishes.count(club) == 0:
		_wishes[0] = club
	section = Section.PLAYER
	line = 0
	_opened_at = Time.get_ticks_msec()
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
	var rows: Array[SettingsPage.Row] = _rows()
	for i: int in _tabs.size():
		UiKit.tint(_tabs[i], Color.WHITE if i == section else RAISED, UiKit.INK if i == section else Color.WHITE, 8)
	_back_plate.size.y = rows.size() * ROW + PADDING * 2.0
	_name.visible = section == Section.PLAYER
	if not _name.has_focus():
		_name.text = _him.name
	for i: int in MOST_ROWS:
		var there: bool = i < rows.size()
		var here: bool = there and i == line
		for node: Control in [_rules[i], _names[i], _values[i], _hovers[i], _arrows[i * 2], _arrows[i * 2 + 1], _arrow_buttons[i * 2], _arrow_buttons[i * 2 + 1]] as Array[Control]:
			node.visible = there
		_plates[i].visible = here
		if not there:
			continue
		var ink: Color = UiKit.INK if here else Color.WHITE
		_names[i].text = rows[i].words
		_values[i].text = rows[i].value() if rows[i].now.is_valid() else ""
		UiKit.shrink(_values[i], _values[i].size.x, 38)
		for label: Label in [_names[i], _values[i], _arrows[i * 2], _arrows[i * 2 + 1]] as Array[Label]:
			label.add_theme_color_override("font_color", ink)
		_hovers[i].accessibility_name = rows[i].words
		_arrow_buttons[i * 2].accessibility_name = rows[i].words + " before"
		_arrow_buttons[i * 2 + 1].accessibility_name = rows[i].words + " next"
	UiKit.tint(_start, UiKit.ICE if line == START else Color.WHITE, UiKit.INK, 8)
	_draw_bars(rows.size())
	if line == START:
		_title.text = "Start career"
		_help.text = "This ends the career you are in." if _warns else "Everything is set."
	else:
		_title.text = rows[line].words
		_help.text = rows[line].help
	_men.show_one(_shown_club(), League.Wear.HOME, _him)


## What this style is good at from the first day.
func _draw_bars(rows: int) -> void:
	for child: Node in _bars.get_children():
		child.queue_free()
	if section != Section.STYLE:
		return
	var y: float = TOP + rows * ROW + PADDING * 2.0 + 30.0
	UiKit.round_off(UiKit.plate(_bars, Rect2(LEFT, y, WIDE, Skills.NAMES.size() * 58 + 100), PANEL, 0.0), 10)
	UiKit.placed(_bars, "Skills on day one", 34, Rect2(LEFT + 40, y + 14, 500, 56), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	var skills: PackedInt32Array = ProCareer.rookie_skills(_position, _style, _tuning)
	for i: int in skills.size():
		var at: float = y + 76 + i * 58
		UiKit.placed(_bars, Skills.NAMES[i], 36, Rect2(LEFT + 40, at, 240, 52), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
		UiKit.plate(_bars, Rect2(LEFT + 300, at + 18, 600, 16), Color(1, 1, 1, 0.14), 0.0)
		UiKit.plate(_bars, Rect2(LEFT + 300, at + 18, maxf(600.0 * inverse_lerp(Skills.LEAST, Skills.MOST, skills[i]), 1.0), 16), UiKit.ICE, 0.0)
		UiKit.placed(_bars, str(skills[i]), 38, Rect2(LEFT + 920, at, 110, 52), Color.WHITE, UiKit.HEAVY)


## The controller was picked up, or put down.
func name_keys() -> void:
	for child: Node in _foot.get_children():
		child.queue_free()
	var pad: bool = Pad.on
	var turns: String = "%s %s" % [Pad.name_of(JOY_BUTTON_LEFT_SHOULDER), Pad.name_of(JOY_BUTTON_RIGHT_SHOULDER)] if pad else "Q / E"
	var x: float = UiKit.hint(_foot, FOOT, LEFT, turns, "Section", func() -> void: change(1))
	x = UiKit.hint(_foot, FOOT, x, "\u2191 \u2193", "Move")
	x = UiKit.hint(_foot, FOOT, x, "\u2190 \u2192", "Change")
	UiKit.hint(_foot, FOOT, x, Pad.back_name(), "Back", func() -> void: back_pressed.emit())


## The mouse passing over a line. It leaves him alone while he types his name, and a mouse
## that was already lying there picks nothing.
func _look_at(to: int) -> void:
	if not _name.has_focus() and Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC:
		_go_to(to)


## A click or a key always gets there, and ends the typing.
func _go_to(to: int) -> void:
	if (to != 0 or section != Section.PLAYER) and _name.has_focus():
		_name.release_focus()
	if to != line:
		line = to
		UiKit.tick()
		refresh()


func go_to_section(to: int) -> void:
	if _name.has_focus():
		_name.release_focus()
	if to == section:
		return
	section = to
	line = 0
	UiKit.tick()
	refresh()


## The shoulder buttons, or Q and E.
func change(way: int) -> void:
	go_to_section(posmod(section + way, SECTIONS.size()))


func _turn(way: int) -> void:
	if line == START:
		return
	if section == Section.PLAYER and line == 0:
		_idea = posmod(_idea + way, GameSettings.NICKNAMES.size()) if _idea >= 0 or way > 0 else GameSettings.NICKNAMES.size() - 1
		_him.name = GameSettings.clean_name(GameSettings.NICKNAMES[_idea])
	else:
		_rows()[line].change(way)
	UiKit.tick()
	refresh()


func steer(way: Vector2i) -> void:
	var last: int = _rows().size() - 1
	if way.y != 0:
		if line == START:
			_go_to(last if way.y < 0 else 0)
		else:
			_go_to(START if line + way.y > last or line + way.y < 0 else line + way.y)
	else:
		_turn(way.x)


func accept() -> void:
	if line == START:
		clicked.emit()
		var him := CreatedPlayer.new()
		him.name = _him.name
		him.number = _him.number
		him.left = _him.left
		him.face = _him.face
		made.emit(him, _position, _size, _length, _plan(), _level)
	elif section == Section.PLAYER and line == 0:
		_name.grab_focus()
		_name.select_all()
	else:
		_turn(1)


func _plan() -> ProCareer.Plan:
	var plan := ProCareer.Plan.new()
	plan.country = League.teams_of(League.Group.INTERNATIONAL)[_country]
	plan.way = _way as ProCareer.Way
	plan.style = _style
	plan.injuries = _injuries == 1
	plan.trades = _trades == 1
	if _way == ProCareer.Way.PICK:
		plan.wishes = [_wishes[0]]
	elif _way == ProCareer.Way.WISHES:
		plan.wishes.assign(_wishes.filter(func(which: int) -> bool: return which >= 0))
	return plan
