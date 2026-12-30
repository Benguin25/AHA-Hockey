class_name RefPage
extends Control
## Be a Ref: how far you have come on the left, and the games you did on the right.

signal clicked
signal play_pressed
signal new_pressed
signal one_pressed
signal back_pressed

const LEFT: float = 67.0
const WIDE: float = 860.0
const RIGHT: float = 1000.0
const ROW: float = 74.0
const MOST: int = 9
const GREY := Color(0.16, 0.19, 0.24, 0.92)

var career: RefCareer
var _sheet: Control
var _play: Button
var _one: Button
var _new: Button
var _back: Button
var _ring: ButtonRing


func build() -> void:
	UiKit.cover(self, Color8(11, 14, 21))
	var photo: TextureRect = UiKit.backdrop(self)
	photo.texture = load("res://assets/menu/referee.jpg") as Texture2D
	UiKit.cover(self, Color(UiKit.NIGHT, 0.84)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stage: Control = UiKit.stage(self)
	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stage.add_child(_sheet)
	_ring = ButtonRing.new(stage)
	_play = _button(stage, "", 80, Rect2(LEFT, 730, WIDE, 112), Color.WHITE, UiKit.INK, 0, func() -> void:
		if career == null or career.fired:
			new_pressed.emit()
		else:
			play_pressed.emit())
	_back = _button(stage, "Back", 43, Rect2(LEFT, 955, 170, 72), GREY, Color.WHITE, 40, func() -> void: back_pressed.emit())
	_one = _button(stage, "Just one game", 43, Rect2(LEFT + 190, 955, 310, 72), GREY, Color.WHITE, 40, func() -> void: one_pressed.emit())
	_new = _button(stage, "New career", 43, Rect2(LEFT + 520, 955, 260, 72), GREY, Color.WHITE, 40, func() -> void: new_pressed.emit())


func _button(stage: Control, words: String, letters: int, box: Rect2, colour: Color, ink: Color, corner: int, press: Callable) -> Button:
	var made: Button = UiKit.pill(stage, words, letters, box, colour, ink, corner)
	made.pressed.connect(func() -> void:
		clicked.emit()
		press.call())
	_ring.add(made, corner)
	return made


func open(p_career: RefCareer) -> void:
	career = p_career
	for child: Node in _sheet.get_children():
		child.queue_free()
	var going: bool = career != null and not career.fired
	_play.text = "Next game" if going else "Start a career"
	_new.visible = going
	UiKit.placed(_sheet, "Be a Ref", 110, Rect2(LEFT, 44, 900, 130), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	if career == null:
		UiKit.paragraph(_sheet, "Start in the beer league. Good grades get you bigger games, all the way to the Cup Final. Bad grades drop you down, and too many get you fired.",
			44, Rect2(LEFT, 220, WIDE, 260), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	else:
		_show_ladder()
		if going:
			_show_next()
		else:
			UiKit.placed(_sheet, "You're fired", 96, Rect2(LEFT, 540, WIDE, 120), UiKit.RED, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
			UiKit.placed(_sheet, "%d games, average grade %s." % [career.games.size(), Whistle.letter_of(career.average(), career.tuning)], 44, Rect2(LEFT, 650, WIDE, 60), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
		_show_games()
	_ring.open(_play)


func close() -> void:
	pass


func _show_ladder() -> void:
	var each: float = WIDE / RefCareer.STEPS.size()
	for i: int in RefCareer.STEPS.size():
		var here: bool = i == career.step and not career.fired
		var x: float = LEFT + i * each
		UiKit.plate(_sheet, Rect2(x, 214, each - 8.0, 12), UiKit.GREEN if i < career.step else Color.WHITE if here else Color(1, 1, 1, 0.18), 0.0)
		UiKit.shrink(UiKit.placed(_sheet, RefCareer.STEPS[i], 30, Rect2(x, 234, each - 8.0, 44), Color.WHITE if here else UiKit.SOFT, UiKit.HEAVY if here else UiKit.BOLD), each - 10.0, 30)
	var facts: Array[PackedStringArray] = [
		PackedStringArray(["Good games", "%d of %d" % [career.good, career.tuning.games_to_move[career.step]]]),
		PackedStringArray(["Strikes", "%d of %d" % [career.strikes, career.tuning.bad_to_fire]]),
		PackedStringArray(["Average", "-" if career.games.is_empty() else Whistle.letter_of(career.average(), career.tuning)]),
		PackedStringArray(["Cup Finals", str(career.finals)])]
	for i: int in facts.size():
		var x: float = LEFT + i * WIDE / facts.size()
		UiKit.placed(_sheet, facts[i][1], 60, Rect2(x, 310, WIDE / facts.size() - 10.0, 72), UiKit.RED if i == 1 and career.strikes >= career.tuning.bad_to_fire - 1 else Color.WHITE, UiKit.HEAVY)
		UiKit.placed(_sheet, facts[i][0], 32, Rect2(x, 380, WIDE / facts.size() - 10.0, 44), UiKit.SOFT)


func _show_next() -> void:
	var job: RefCareer.Job = career.job()
	UiKit.plate(_sheet, Rect2(LEFT, 456, WIDE, 250), Color(1, 1, 1, 0.07), 0.0)
	for i: int in 2:
		var kit: TeamData = League.club(job.clubs[i])
		var x: float = LEFT + 40.0 + i * (WIDE - 80.0 - 330.0)
		UiKit.picture(_sheet, kit.crest, Rect2(x + 85.0, 472, 160, 160))
		UiKit.shrink(UiKit.placed(_sheet, kit.nickname, 46, Rect2(x, 636, 330, 56), Color.WHITE, UiKit.HEAVY), 330.0, 46)
	UiKit.placed(_sheet, "v", 80, Rect2(LEFT, 500, WIDE, 100), UiKit.SOFT, UiKit.HEAVY)
	UiKit.placed(_sheet, "%d on %d, %d min periods" % [job.skaters, job.skaters, job.minutes], 28, Rect2(LEFT, 600, WIDE, 40), UiKit.SOFT)


func _show_games() -> void:
	UiKit.placed(_sheet, "Games", 60, Rect2(RIGHT, 100, 500, 72), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	if career.games.is_empty():
		UiKit.placed(_sheet, "Your games show up here.", 38, Rect2(RIGHT, 214, 800, 56), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in mini(career.games.size(), MOST):
		var done: RefCareer.Done = career.games[-1 - i]
		var y: float = 214.0 + i * ROW
		UiKit.plate(_sheet, Rect2(RIGHT, y, 853, ROW - 8.0), Color(1, 1, 1, 0.06), 0.0)
		UiKit.placed(_sheet, Whistle.letter_of(done.percent, career.tuning), 54, Rect2(RIGHT + 6, y, 70, ROW - 8.0),
			UiKit.GREEN if done.percent >= career.tuning.good_game else UiKit.RED if done.percent < career.tuning.bad_game else UiKit.GOLD, UiKit.HEAVY)
		UiKit.picture(_sheet, League.club(done.clubs.x).crest, Rect2(RIGHT + 92, y + 7, 52, 52))
		UiKit.placed(_sheet, "%d - %d" % [done.score.x, done.score.y], 40, Rect2(RIGHT + 150, y, 120, ROW - 8.0), Color.WHITE, UiKit.HEAVY)
		UiKit.picture(_sheet, League.club(done.clubs.y).crest, Rect2(RIGHT + 276, y + 7, 52, 52))
		UiKit.placed(_sheet, "%d right, %d wrong, %d missed" % [done.calls.x, done.calls.y, done.calls.z], 30, Rect2(RIGHT + 344, y, 330, ROW - 8.0), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
		UiKit.placed(_sheet, RefCareer.STEPS[done.step], 30, Rect2(RIGHT + 670, y, 168, ROW - 8.0), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)


func steer(way: Vector2i) -> void:
	_ring.steer(way)


func accept() -> void:
	_ring.accept()
