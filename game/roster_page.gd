class_name RosterPage
extends Control
## Every man on a team and how good he is, one line each: forwards, defense, then goalies.
## Left and right change the team, up and down go through the men.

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
const FOOT: float = 995.0

var which: int = 0
var _photo: TextureRect
var _crest: TextureRect
var _city: Label
var _name: Label
var _ratings: Array[Label] = []
## Number, name, job, offense, defense and the six skills, for each skater.
var _cells: Array[Array] = []
var _goalies: Array[Array] = []
## The man who is lit: skaters from the top, then the goalies.
var line: int = 0
var _light: Panel
var _foot: Control
var _opened_at: int = 0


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
	UiKit.plate(stage, Rect2(LEFT, GOALIE_TOP, 1786, ROW), Color(1, 1, 1, 0.05), 0.0)
	_light = UiKit.round_off(UiKit.plate(stage, Rect2(LEFT, TOP, 1786, ROW), Color.WHITE, 0.0), 5)
	for man: int in League.club(0).skaters():
		_cells.append(_line(stage, TOP + man * ROW, Skills.NAMES.size()))
	_heading(stage, "Goalie", SUMS_AT[0], GOALIE_TOP - 44)
	for i: int in Skills.GOALIE_NAMES.size():
		_heading(stage, Skills.GOALIE_NAMES[i], SKILLS_AT + i * SKILL_WIDE, GOALIE_TOP - 44)
	for i: int in 2:
		_goalies.append(_line(stage, GOALIE_TOP + i * ROW, Skills.GOALIE_NAMES.size()))
	for i: int in _cells.size() + _goalies.size():
		var hover: Button = UiKit.clear_button(stage, "", Rect2(LEFT, _line_y(i), 1786, ROW))
		hover.mouse_entered.connect(func() -> void:
			# A mouse that was already lying there lights nobody.
			if Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC:
				_go_to(i))
	var foot := ColorRect.new()
	foot.color = Color(UiKit.NIGHT, 0.86)
	foot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foot.anchor_top = FOOT / 1080.0
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot)
	move_child(foot, stage.get_index())
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_foot)
	name_keys()


## The controller was picked up, or put down. Everything here can be clicked too.
func name_keys() -> void:
	for child: Node in _foot.get_children():
		child.queue_free()
	var x: float = UiKit.hint(_foot, FOOT, LEFT, "\u2190", "Team before", cycle.bind(-1))
	x = UiKit.hint(_foot, FOOT, x, "\u2192", "Next team", cycle.bind(1))
	x = UiKit.hint(_foot, FOOT, x, Pad.name_of(Pad.TRIGGER + JOY_AXIS_TRIGGER_RIGHT) if Pad.on else "L", "Other league", swap_league)
	x = UiKit.hint(_foot, FOOT, x, "\u2191 \u2193", "Player")
	x = UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_Y) if Pad.on else "N", "Create a player", press_triangle)
	UiKit.hint(_foot, FOOT, x, Pad.back_name(), "Back", func() -> void: back_pressed.emit())


func _line_y(i: int) -> float:
	return TOP + i * ROW if i < _cells.size() else GOALIE_TOP + (i - _cells.size()) * ROW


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


func open(club: int) -> void:
	which = club
	line = 0
	_opened_at = Time.get_ticks_msec()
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
		var cells: Array = _cells[row]
		var skills: PackedInt32Array = kit.skills_of(man)
		cells[0].text = str(kit.player_numbers[man])
		cells[1].text = kit.player_names[man]
		cells[2].text = "D" if kit.backs.has(man) else "F"
		_put(cells[3], Skills.offense(skills))
		_put(cells[4], Skills.defense(skills))
		for i: int in skills.size():
			_put(cells[5 + i], skills[i])
	for i: int in _goalies.size():
		var cells: Array = _goalies[i]
		var skills: PackedInt32Array = kit.goalie_skills if i == 0 else kit.backup_skills
		cells[0].text = str(kit.player_numbers[kit.skaters() + i])
		cells[1].text = kit.player_names[kit.skaters() + i]
		cells[2].text = "G"
		_put(cells[3], Skills.sum_up(skills, [Skills.Goalie.REFLEXES, Skills.Goalie.POSITION, Skills.Goalie.GLOVE]))
		for k: int in skills.size():
			_put(cells[5 + k], skills[k])
	_light_up()


## Dark letters on white for the one who is lit, and the others as they were.
func _light_up() -> void:
	# This face sits low in its line.
	_light.position.y = _line_y(line) + 4.0
	var all: Array[Array] = _cells + _goalies
	for i: int in all.size():
		for k: int in all[i].size():
			var label: Label = all[i][k]
			var plain: Color = Color.WHITE if k == 1 else UiKit.SOFT if k < 3 else colour_of(int(label.text))
			label.add_theme_color_override("font_color", UiKit.INK if i == line else plain)


func _go_to(to: int) -> void:
	if to != line:
		line = to
		UiKit.tick()
		_light_up()


func cycle(way: int) -> void:
	which = League.next(which, way)
	UiKit.tick()
	refresh()


## The triggers, or L: the other league.
func swap_league() -> void:
	which = League.teams_of((1 - League.group_of(which)) as League.Group)[0]
	UiKit.tick()
	refresh()


## The shoulder buttons, or Q and E.
func change(way: int) -> void:
	cycle(way)


func steer(way: Vector2i) -> void:
	if way.x != 0:
		cycle(way.x)
	else:
		_go_to(posmod(line + way.y, _cells.size() + _goalies.size()))


func press_triangle() -> void:
	create_pressed.emit()


## There is nothing to do with somebody else's man but look at him.
func accept() -> void:
	pass
