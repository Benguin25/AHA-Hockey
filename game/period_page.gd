class_name PeriodPage
extends Control
## Between two periods: the score on top, what you can do on the left, and the numbers.

signal chosen(which: Item)

enum Item { GO, REPLAY, SETTINGS, CONTROLS, QUIT }

const LIST_AT := Vector2(70, 420)
const ROW := Vector2(496, 88)
const STATS := Rect2(640, 420, 640, 468)
const SHEET := Rect2(1330, 420, 520, 468)
const PANEL := Color(0.03, 0.045, 0.09, 0.9)
const MOST_LINES: int = 8
const FOOT: float = 996.0

var _at: Item = Item.GO
var _buttons: Array[Button] = []
var _photo: TextureRect
var _crests: Array[TextureRect] = []
var _scores: Array[Label] = []
var _title: Label
var _under: Label
var _wait: Label
var _numbers: Control
var _foot: Control
var _opened_at: int = 0
var _go_words: String = ""


func build() -> void:
	UiKit.cover(self, Color8(11, 15, 23))
	_photo = UiKit.backdrop(self)
	_photo.modulate = Color(0.62, 0.62, 0.66)
	var foot := ColorRect.new()
	foot.color = Color(UiKit.NIGHT, 0.86)
	foot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foot.anchor_top = FOOT / 1080.0
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot)
	var band := ColorRect.new()
	band.color = Color(UiKit.NIGHT, 0.88)
	band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	band.anchor_top = 0.1
	band.anchor_bottom = 0.333
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	var stage: Control = UiKit.stage(self)
	for i: int in 2:
		_crests.append(UiKit.picture(stage, null, Rect2(370 if i == 0 else 1362, 144, 188, 188)))
		_scores.append(UiKit.placed(stage, "", 190, Rect2(570 if i == 0 else 1170, 134, 190, 206), Color.WHITE, UiKit.HEAVY))
	_title = UiKit.placed(stage, "", 62, Rect2(760, 178, 410, 80), Color.WHITE, UiKit.HEAVY)
	_under = UiKit.placed(stage, "", 36, Rect2(760, 250, 410, 48), UiKit.SOFT)
	_wait = UiKit.placed(stage, "", 36, Rect2(260, 366, 1400, 48), Color.WHITE)
	UiKit.round_off(UiKit.plate(stage, Rect2(LIST_AT, Vector2(ROW.x + 24, ROW.y * Item.size() + 24)), PANEL, 0.0), 10)
	for i: int in Item.size():
		var button: Button = UiKit.pill(stage, "", 46, Rect2(LIST_AT + Vector2(12, 12 + i * ROW.y), ROW), Color.WHITE, UiKit.INK, 8)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.mouse_entered.connect(func() -> void:
			if Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC and i != _at and _buttons[i].visible:
				UiKit.tick()
				_go_to(i))
		button.pressed.connect(func() -> void:
			_go_to(i)
			accept())
		_buttons.append(button)
	for box: Rect2 in [STATS, SHEET] as Array[Rect2]:
		UiKit.round_off(UiKit.plate(stage, box, PANEL, 0.0), 10)
	_numbers = Control.new()
	_numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_numbers)
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_foot)


func open(sim: MatchSim, stats: MatchStats, replays: bool) -> void:
	_opened_at = Time.get_ticks_msec()
	_photo.texture = load(TeamSelect.rink_picture(League.now.clubs[League.now.home])) as Texture2D
	var left: int = League.now.home
	for i: int in 2:
		var side: int = left if i == 0 else 1 - left
		_crests[i].texture = League.team(side).crest
		_scores[i].text = str(sim.score[side])
	var over: int = sim.period
	_title.text = "End of the %s" % ["1st", "2nd", "3rd"][over - 1] if over <= 3 and not sim.is_overtime() else "End of overtime"
	var ahead: int = 0 if sim.score[0] > sim.score[1] else 1
	_under.text = "Tie game" if sim.score[0] == sim.score[1] else League.team(ahead).nickname + " lead"
	UiKit.shrink(_under, 400, 36)
	_go_words = "Start %s period" % ["1st", "2nd", "3rd"][over] if over < sim.config.periods else "Start the shootout" if sim.is_overtime() or sim.config.overtime_factor <= 0.0 else "Start overtime"
	var words: Array[String] = [_go_words, "Instant replay", "Settings", "Controls", "Quit game"]
	for i: int in _buttons.size():
		_buttons[i].text = "  " + words[i]
	_buttons[Item.REPLAY].disabled = not replays
	say("")
	_draw_numbers(sim, stats, left)
	name_keys()
	_go_to(Item.GO)


func close() -> void:
	_photo.texture = null
	for crest: TextureRect in _crests:
		crest.texture = null


## Online: who we wait for, once you are ready.
func say(words: String, ready: bool = false) -> void:
	_wait.text = words
	_buttons[Item.GO].text = "  " + ("Waiting..." if ready else _go_words)


static func _time(clock: float) -> String:
	return "%d:%02d" % [ceili(clock) / 60, ceili(clock) % 60]


func _draw_numbers(sim: MatchSim, stats: MatchStats, left: int) -> void:
	for child: Node in _numbers.get_children():
		child.queue_free()
	var rows: Array[Array] = []
	var passing: Array[String] = []
	var power: Array[String] = []
	var zone: Array[String] = []
	for side: int in 2:
		passing.append("%d%%" % roundi(100.0 * stats.passes_done[side] / maxi(stats.passes[side], 1)))
		power.append("%d/%d" % [stats.power_play_goals[side], stats.power_plays[side]])
		zone.append(_time(stats.zone_time[side]))
	rows = [["Shots", stats.on_goal], ["Hits", stats.hits], ["Passing", passing], ["Faceoffs won", stats.faceoffs], ["Power play", power], ["Time in zone", zone]]
	for i: int in rows.size():
		var box := Rect2(STATS.position + Vector2(28, 14 + i * 73), Vector2(STATS.size.x - 56, 73))
		UiKit.placed(_numbers, rows[i][0], 36, box, UiKit.SOFT)
		UiKit.placed(_numbers, str(rows[i][1][left]), 48, box, Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
		UiKit.placed(_numbers, str(rows[i][1][1 - left]), 48, box, Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
		if i > 0:
			UiKit.plate(_numbers, Rect2(box.position, Vector2(box.size.x, 1)), Color(1, 1, 1, 0.1), 0.0)
	# What happened in this period: the goals, and then the penalties as far as there is room.
	var y: float = SHEET.position.y + 14.0
	var lines: int = 0
	for what: String in ["goal", "penalty"]:
		var those: Array[Dictionary] = stats.sheet.filter(func(one: Dictionary) -> bool: return one["what"] == what and one["period"] == sim.period)
		if what == "penalty" and those.is_empty():
			continue
		UiKit.placed(_numbers, "Goals" if what == "goal" else "Penalties", 32, Rect2(SHEET.position.x + 28, y, 400, 46), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
		y += 46.0
		if those.is_empty():
			UiKit.placed(_numbers, "None", 38, Rect2(SHEET.position.x + 28, y, 460, 46), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
			y += 46.0
		for one: Dictionary in those.slice(-maxi(MOST_LINES - lines, 1)):
			lines += 1
			var kit: TeamData = League.team(one["team"])
			var name: String = kit.player_names[one["man"]] if int(one["man"]) >= 0 else "Goalie"
			var line: Label = UiKit.placed(_numbers, "%s  %s  %s%s" % [_time(one["clock"]), kit.nickname, name, ", " + String(one["detail"]).replace("_", " ") if one["detail"] != "" else ""], 38,
				Rect2(SHEET.position.x + 28, y, SHEET.size.x - 56, 46), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
			UiKit.shrink(line, SHEET.size.x - 56, 38)
			y += 46.0
		y += 12.0


func name_keys() -> void:
	for child: Node in _foot.get_children():
		child.queue_free()
	var x: float = UiKit.hint(_foot, FOOT, 70, Pad.name_of(Pad.ACCEPT) if Pad.on else "Enter", "Select")
	UiKit.hint(_foot, FOOT, x, "\u2191 \u2193", "Move")


func _go_to(which: int) -> void:
	_at = which as Item
	for i: int in _buttons.size():
		UiKit.tint(_buttons[i], Color.WHITE if i == _at else Color(1, 1, 1, 0), UiKit.INK if i == _at else Color(1, 1, 1, 0.35) if _buttons[i].disabled else Color.WHITE, 8)


func steer(way: Vector2i) -> void:
	if way.y == 0:
		return
	var to: int = posmod(_at + way.y, Item.size())
	if _buttons[to].disabled:
		to = posmod(to + way.y, Item.size())
	UiKit.tick()
	_go_to(to)


func accept() -> void:
	if not _buttons[_at].disabled:
		chosen.emit(_at)
