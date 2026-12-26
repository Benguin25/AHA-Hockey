class_name Hud
extends CanvasLayer
## Scoreboard, stamina, shot power and short messages.

const MESSAGE_TIME: float = 1.4
## Small news stays above the far net. Big news may cover it, because play has stopped.
const SMALL_TEXT: int = 44
const BIG_TEXT: int = 96

var _board: Array[Label] = []
var _shots: Label
var _time: Label
var _practice_line: Label
var _board_box: Control
var _level: String = ""
var _practice: bool = false
var _message: Label
var _stamina: ProgressBar
var _stamina_fill: StyleBoxFlat
var _power: ProgressBar
var _message_left: float = 0.0
## Showing something small news must not replace.
var _message_kept: bool = false
var _help: Label


func build() -> void:
	_build_board()
	_practice_line = _label(28, Vector2(28, 20))
	_message = _label(BIG_TEXT, Vector2.ZERO)
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.offset_top = 10
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var bars := VBoxContainer.new()
	bars.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bars.offset_left = 28
	bars.offset_top = -150
	bars.offset_bottom = -28
	bars.alignment = BoxContainer.ALIGNMENT_END
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bars)
	_power = _bar(bars, "SHOT", Color(0.98, 0.55, 0.10))
	_stamina = _bar(bars, "SPRINT", Color(0.20, 0.80, 0.40))
	_stamina_fill = _stamina.get_theme_stylebox("fill") as StyleBoxFlat

	_help = _label(18, Vector2.ZERO)
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_help.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.offset_right = -28
	_help.offset_bottom = -24
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func new_match(level: String, practice: bool) -> void:
	_level = level
	_practice = practice
	_board_box.visible = not practice
	_practice_line.visible = practice
	_message_left = 0.0


func show_help(on: bool) -> void:
	_help.visible = on


func on_event(e: SimEvent, sim: MatchSim) -> void:
	match e.type:
		SimEvent.GOAL:
			_say("GOAL!" if e.team == 0 else "THEY SCORE", sim.tuning.goal_pause, true)
		SimEvent.SAVE:
			_say("SAVE!", MESSAGE_TIME * 0.5)
		SimEvent.POST:
			_say("POST!", MESSAGE_TIME * 0.5)
		SimEvent.HIT:
			if e.detail == "down":
				_say("BIG HIT!", MESSAGE_TIME * 0.5)
		SimEvent.FREEZE, SimEvent.WHISTLE:
			_say("WHISTLE", sim.tuning.freeze_pause)
		SimEvent.FACEOFF_SET:
			_say("FACEOFF", sim.tuning.faceoff_wait_max, true)
		SimEvent.FACEOFF_DROP:
			_say("CLICK!", sim.tuning.faceoff_patience, true)
		SimEvent.FACEOFF_WON:
			_say("DRAW WON" if e.team == 0 else "DRAW LOST", MESSAGE_TIME * 0.5, true)
		SimEvent.PERIOD_END:
			_say("END OF " + period_name(sim), sim.tuning.period_pause, true)


static func clock_text(sim: MatchSim) -> String:
	var seconds: int = ceili(sim.clock)
	return "%d:%02d" % [seconds / 60, seconds % 60]


static func period_name(sim: MatchSim) -> String:
	return "OT" if sim.is_overtime() else ["1ST", "2ND", "3RD"][sim.period - 1] if sim.period <= 3 else "%dTH" % sim.period


func show_state(s: SkaterState, sim: MatchSim, stats: MatchStats, dt: float) -> void:
	if _practice:
		_practice_line.text = "PRACTICE   Goals %d   Shots on goal %d" % [sim.score[0], stats.on_goal[0]]
	else:
		var seconds: int = ceili(sim.clock)
		for team: int in 2:
			_board[team].text = str(sim.score[team])
		_shots.text = "%d\nSHOTS\n%d" % [stats.on_goal[0], stats.on_goal[1]]
		_time.text = "%d:%02d\n%s  vs %s" % [seconds / 60, seconds % 60, period_name(sim), _level]
	var attacking: bool = sim.team_in_control() == s.team
	_help.text = ("Left click shoot   Right click pass   Space deke   E saucer   F protect" if attacking
		else "Left click check   Right click switch   Space poke   E stick lift")
	_help.text += "\n%sEsc pause   F1 tuning" % ("R get a puck   " if _practice else "")
	_stamina.value = s.stamina
	_stamina_fill.bg_color = Color(0.85, 0.20, 0.15) if s.winded else Color(0.20, 0.80, 0.40)
	_power.value = Shooting.slap_charge(s, sim.tuning)
	_message_left -= dt
	_message.visible = _message_left > 0.0


func _say(text: String, seconds: float, important: bool = false) -> void:
	if _message_left > 0.0 and _message_kept and not important:
		return
	_message.text = text
	_message.add_theme_font_size_override("font_size", BIG_TEXT if important else SMALL_TEXT)
	_message_left = seconds
	_message_kept = important


## One strip: teams and score, shots, clock.
func _build_board() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(28, 22)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _fill(Color(0.05, 0.06, 0.09, 0.92)))
	add_child(panel)
	_board_box = panel
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	var teams := VBoxContainer.new()
	teams.add_theme_constant_override("separation", 0)
	row.add_child(teams)
	for team: int in 2:
		var strip := PanelContainer.new()
		strip.add_theme_stylebox_override("panel", _fill(SkaterView.team_data(team).brand_colour))
		teams.add_child(strip)
		var line := HBoxContainer.new()
		strip.add_child(line)
		var team_name: Label = _cell(line, 28)
		team_name.text = "  " + SkaterView.team_data(team).short_name
		team_name.custom_minimum_size.x = 120
		var goals: Label = _cell(line, 32)
		goals.custom_minimum_size.x = 56
		goals.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_board.append(goals)
	_shots = _cell(row, 18)
	_shots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time = _cell(row, 24)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.custom_minimum_size.x = 170


static func _fill(colour: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	return box


static func _cell(parent: Control, size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _label(size: int, at: Vector2) -> Label:
	var label := Label.new()
	label.position = at
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.12))
	label.add_theme_constant_override("outline_size", maxi(6, size / 5))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _bar(parent: Control, title: String, colour: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var name_label := Label.new()
	name_label.text = title
	name_label.custom_minimum_size.x = 80
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.12))
	name_label.add_theme_constant_override("outline_size", 6)
	row.add_child(name_label)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(260, 20)
	bar.max_value = 1.0
	bar.step = 0.001
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.07, 0.15, 0.75)
	back.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = colour
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	return bar
