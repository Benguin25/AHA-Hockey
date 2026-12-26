class_name ResultPage
extends Control
## The final score: a man from each team face to face, giant scores above them,
## and what was counted between them. The home team is on the left.

signal again_pressed
signal menu_pressed

const ROW: float = 73.0
const TOP: float = 246.0
const LEFT: float = 640.0
const WIDE: float = 640.0

var _scene: FaceToFace
var _sheet: Control
var _again: Button
var _ring: ButtonRing


func build(men: MenuMen) -> void:
	_scene = FaceToFace.new()
	add_child(_scene)
	var stage: Control = _scene.build(men)
	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_sheet)
	var back: Button = UiKit.pill(stage, "Main menu", 43, Rect2(67, 955, 224, 72), Color(0.12, 0.15, 0.20, 0.92), Color.WHITE)
	back.pressed.connect(func() -> void: menu_pressed.emit())
	_again = UiKit.pill(stage, "", 67, Rect2(1453, 938, 400, 101), Color.WHITE, UiKit.INK, 0)
	_again.pressed.connect(func() -> void: again_pressed.emit())
	_ring = ButtonRing.new(stage)
	_ring.add(back, 40)
	_ring.add(_again)


func open(sim: MatchSim, stats: MatchStats, again: String, line: String) -> void:
	for child: Node in _sheet.get_children():
		child.queue_free()
	var ours: int = sim.score[0]
	var theirs: int = sim.score[1]
	UiKit.placed(_sheet, "You win" if ours > theirs else "You lose" if ours < theirs else "Tie game", 144,
		Rect2(560, 40, 800, 150), Color.WHITE, UiKit.HEAVY)
	var late: String = "After a shootout" if sim.shootout != null else "After overtime" if sim.is_overtime() else ""
	UiKit.placed(_sheet, late, 40, Rect2(560, 188, 800, 48), UiKit.SOFT)
	var left: int = League.now.home
	_draw_stats(stats, left)
	UiKit.placed(_sheet, line, 32, Rect2(560, TOP + 8 * ROW + 24, 800, 84), UiKit.SOFT)
	_again.text = again
	_scene.open(sim.score)
	_ring.open(_again)


func close() -> void:
	_scene.close()


func _draw_stats(stats: MatchStats, left: int) -> void:
	var rows: Array[Array] = [
		["Shots on goal", stats.on_goal], ["Saves", stats.saves], ["Hits", stats.hits], ["Passes", stats.passes_done, stats.passes],
		["Faceoffs won", stats.faceoffs], ["Steals", stats.steals], ["Penalties", stats.penalties],
		["Power play goals", stats.power_play_goals, stats.power_plays]]
	for i: int in rows.size():
		var y: float = TOP + i * ROW
		UiKit.placed(_sheet, rows[i][0], 36, Rect2(LEFT, y, WIDE, 50), UiKit.SOFT)
		var counts: Array[float] = []
		for k: int in 2:
			var side: int = left if k == 0 else 1 - left
			var words: String = str(rows[i][1][side])
			if rows[i].size() > 2:
				words += "/%d" % rows[i][2][side]
			counts.append(float(rows[i][1][side]))
			UiKit.placed(_sheet, words, 50, Rect2(LEFT, y, WIDE, 50), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		# How it was shared, in the two teams' colours.
		var all: float = counts[0] + counts[1]
		var cut: float = roundf((WIDE - 7.0) * (counts[0] / all if all > 0.0 else 0.5))
		var sizes: Array[Vector2] = [Vector2(0, cut), Vector2(cut + 7.0, WIDE - 7.0 - cut)]
		for k: int in 2:
			var kit: TeamData = League.team(left if k == 0 else 1 - left)
			if sizes[k].y >= 1.0:
				UiKit.plate(_sheet, Rect2(LEFT + sizes[k].x, y + 52, sizes[k].y, 9), kit.brand_colour.lightened(0.18) if all > 0.0 else Color(1, 1, 1, 0.15), 0.0)


func steer(way: Vector2i) -> void:
	_ring.steer(way)


func accept() -> void:
	_ring.accept()
