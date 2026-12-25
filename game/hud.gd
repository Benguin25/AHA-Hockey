class_name Hud
extends CanvasLayer
## Scoreboard, stamina, shot power and short messages.

const MESSAGE_TIME: float = 1.4

const TEAM_NAMES: Array[String] = ["BLUE", "RED"]

var _score: Label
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
	_score = _label(26, Vector2(28, 20))
	_message = _label(84, Vector2.ZERO)
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.offset_top = 150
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
			_say("END OF " + _period_name(sim), sim.tuning.period_pause, true)


static func _period_name(sim: MatchSim) -> String:
	return "OT" if sim.is_overtime() else ["1ST", "2ND", "3RD"][sim.period - 1] if sim.period <= 3 else "%dTH" % sim.period


func show_state(s: SkaterState, sim: MatchSim, stats: MatchStats, dt: float) -> void:
	if _practice:
		_score.text = "PRACTICE   Goals %d   Shots on goal %d" % [sim.score[0], stats.on_goal[0]]
	else:
		var seconds: int = ceili(sim.clock)
		_score.text = "%s %d   %s %d    SOG %d-%d    %d:%02d  %s\nvs %s" % [
			TEAM_NAMES[0], sim.score[0], TEAM_NAMES[1], sim.score[1], stats.on_goal[0], stats.on_goal[1],
			seconds / 60, seconds % 60, _period_name(sim), _level]
	var attacking: bool = sim.team_in_control() == s.team
	_help.text = ("Left click shoot   Right click pass   Space deke   E saucer   F protect" if attacking
		else "Left click check   Right click switch   Space poke   E stick lift")
	_help.text += "\n%sF1 tuning   F2 pause / new game   F3 resume" % ("R get a puck   " if _practice else "")
	_stamina.value = s.stamina
	_stamina_fill.bg_color = Color(0.85, 0.20, 0.15) if s.winded else Color(0.20, 0.80, 0.40)
	_power.value = Shooting.slap_charge(s, sim.tuning)
	_message_left -= dt
	_message.visible = _message_left > 0.0


func _say(text: String, seconds: float, important: bool = false) -> void:
	if _message_left > 0.0 and _message_kept and not important:
		return
	_message.text = text
	_message_left = seconds
	_message_kept = important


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
