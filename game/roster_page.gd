class_name RosterPage
extends Control
## Every man on a team and how good he is, one line each: forwards, defense, then goalies.

signal clicked
signal back_pressed
signal create_pressed

const LEFT: float = 67.0
const TOP: float = 262.0
const ROW: float = 31.0
## Where each column starts: offense, defense, then the six skills.
const SUMS_AT: Array[float] = [640.0, 800.0]
const SKILLS_AT: float = 985.0
const SKILL_WIDE: float = 145.0
const CELL: float = 140.0
const GOALIE_TOP: float = 878.0
const JOB_AT: float = 545.0

var which: int = 0
var _photo: TextureRect
var _crest: TextureRect
var _city: Label
var _name: Label
var _ratings: Array[Label] = []
## Number, name, job, offense, defense and the six skills, for each skater.
var _cells: Array[Array] = []
var _goalies: Array[Array] = []


func build() -> void:
	UiKit.cover(self, Color8(11, 14, 21))
	_photo = UiKit.backdrop(self)
	UiKit.cover(self, Color(UiKit.NIGHT, 0.80)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stage: Control = UiKit.stage(self)
	_crest = UiKit.picture(stage, null, Rect2(LEFT, 40, 150, 150))
	_city = UiKit.placed(stage, "", 43, Rect2(245, 38, 700, 50), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_name = UiKit.placed(stage, "", 110, Rect2(245, 78, 800, 115), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in 4:
		var x: float = 925.0 + i * 235
		_ratings.append(UiKit.placed(stage, "", 110, Rect2(x, 34, 225, 105), Color.WHITE, UiKit.HEAVY))
		UiKit.placed(stage, ["Overall", "Offense", "Defense", "Goalie"][i], 40, Rect2(x, 150, 225, 46), UiKit.SOFT)
	_heading(stage, "Offense", SUMS_AT[0], TOP - 48)
	_heading(stage, "Defense", SUMS_AT[1], TOP - 48)
	for i: int in Skills.NAMES.size():
		_heading(stage, Skills.NAMES[i], SKILLS_AT + i * SKILL_WIDE, TOP - 48)
	for man: int in League.club(0).skaters():
		if man % 2 == 0:
			UiKit.plate(stage, Rect2(LEFT, TOP + man * ROW, 1786, ROW), Color(1, 1, 1, 0.05), 0.0)
		_cells.append(_line(stage, TOP + man * ROW, Skills.NAMES.size()))
	_heading(stage, "Goalie", SUMS_AT[0], GOALIE_TOP - 44)
	for i: int in Skills.GOALIE_NAMES.size():
		_heading(stage, Skills.GOALIE_NAMES[i], SKILLS_AT + i * SKILL_WIDE, GOALIE_TOP - 44)
	UiKit.plate(stage, Rect2(LEFT, GOALIE_TOP, 1786, ROW), Color(1, 1, 1, 0.05), 0.0)
	for i: int in 2:
		_goalies.append(_line(stage, GOALIE_TOP + i * ROW, Skills.GOALIE_NAMES.size()))
	var back: Button = UiKit.pill(stage, "Back", 41, Rect2(LEFT, 975, 180, 67), Color(0.16, 0.19, 0.24, 0.92), Color.WHITE)
	back.pressed.connect(func() -> void: back_pressed.emit())
	for way: int in [-1, 1]:
		var turn: Button = UiKit.pill(stage, "\u2039" if way < 0 else "\u203a", 60, Rect2(790 if way < 0 else 1030, 975, 100, 67), Color(0.16, 0.19, 0.24, 0.92), Color.WHITE)
		turn.accessibility_name = "Team before" if way < 0 else "Next team"
		turn.pressed.connect(func() -> void: cycle(way))
	UiKit.placed(stage, "Team", 41, Rect2(890, 975, 140, 67), UiKit.SOFT)
	var create: Button = UiKit.pill(stage, "Create a player", 55, Rect2(1465, 963, 388, 88), Color.WHITE, UiKit.INK, 0)
	create.pressed.connect(func() -> void: create_pressed.emit())


func _heading(stage: Control, words: String, x: float, y: float) -> void:
	UiKit.placed(stage, words, 34, Rect2(x, y, CELL, 44), UiKit.SOFT)


func _line(stage: Control, y: float, skills: int) -> Array[Label]:
	var made: Array[Label] = []
	made.append(UiKit.placed(stage, "", 28, Rect2(LEFT + 10, y, 90, ROW), UiKit.SOFT, UiKit.HEAVY))
	made.append(UiKit.placed(stage, "", 30, Rect2(LEFT + 120, y, 400, ROW), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
	made.append(UiKit.placed(stage, "", 28, Rect2(JOB_AT, y, 60, ROW), UiKit.SOFT, UiKit.BOLD))
	for x: float in SUMS_AT:
		made.append(UiKit.placed(stage, "", 31, Rect2(x, y, CELL, ROW), Color.WHITE, UiKit.HEAVY))
	for i: int in skills:
		made.append(UiKit.placed(stage, "", 29, Rect2(SKILLS_AT + i * SKILL_WIDE, y, CELL, ROW), Color.WHITE, UiKit.BOLD))
	return made


## The best stand out and the worst step back.
static func colour_of(value: int) -> Color:
	return UiKit.GREEN if value >= 85 else Color.WHITE if value >= 70 else Color(1, 1, 1, 0.5)


static func _put(label: Label, value: int) -> void:
	label.text = str(value)
	label.add_theme_color_override("font_color", colour_of(value))


func open(club: int) -> void:
	which = club
	refresh()


func close() -> void:
	_photo.texture = null


func refresh() -> void:
	var kit: TeamData = League.club(which)
	_photo.texture = load(TeamSelect.rink_picture(which)) as Texture2D
	_crest.texture = kit.crest
	_city.text = kit.city
	_name.text = kit.nickname
	var shown: Array[int] = kit.shown_ratings()
	for i: int in shown.size():
		_ratings[i].text = str(shown[i])
	var order: Array[int] = []
	order.assign(range(kit.skaters()).filter(func(man: int) -> bool: return not kit.backs.has(man)))
	order.append_array(Array(kit.backs))
	for row: int in _cells.size():
		var man: int = order[row]
		var line: Array = _cells[row]
		var skills: PackedInt32Array = kit.skills_of(man)
		line[0].text = str(kit.player_numbers[man])
		line[1].text = kit.player_names[man]
		line[2].text = "D" if kit.backs.has(man) else "F"
		_put(line[3], Skills.offense(skills))
		_put(line[4], Skills.defense(skills))
		for i: int in skills.size():
			_put(line[5 + i], skills[i])
	for i: int in _goalies.size():
		var line: Array = _goalies[i]
		var skills: PackedInt32Array = kit.goalie_skills if i == 0 else kit.backup_skills
		line[0].text = str(kit.player_numbers[kit.skaters() + i])
		line[1].text = kit.player_names[kit.skaters() + i]
		line[2].text = "G"
		_put(line[3], Skills.sum_up(skills, [Skills.Goalie.REFLEXES, Skills.Goalie.POSITION, Skills.Goalie.GLOVE]))
		for k: int in skills.size():
			_put(line[5 + k], skills[k])


func cycle(way: int) -> void:
	which = League.next(which, way)
	UiKit.tick()
	refresh()


func steer(way: Vector2i) -> void:
	cycle(way.x if way.x != 0 else way.y)


func accept() -> void:
	create_pressed.emit()
