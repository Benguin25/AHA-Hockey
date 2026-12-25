class_name Hud
extends CanvasLayer
## Stamina, shot power, goal count and short messages.

const MESSAGE_TIME: float = 1.4

var goals: int = 0
var shots: int = 0

var _score: Label
var _message: Label
var _stamina: ProgressBar
var _stamina_fill: StyleBoxFlat
var _power: ProgressBar
var _message_left: float = 0.0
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

	var help: Label = _label(18, Vector2.ZERO)
	help.text = "WASD skate   Shift sprint   Left click shoot (hold: slap)   Right click pass (hold: harder)   Hold left as a pass arrives: one-timer\nSpace deke   E saucer pass   F protect   R get a puck   F1 tuning   Esc free mouse   F11 window"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	help.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.offset_right = -28
	help.offset_bottom = -24
	_help = help
	_refresh_score("")


func show_help(on: bool) -> void:
	_help.visible = on


func on_event(e: SimEvent, t: SimTuning) -> void:
	match e.type:
		SimEvent.SHOT:
			shots += 1
			_refresh_score("   Last shot %s, %d km/h" % [e.detail.replace("_", "-"), roundi(e.power * 3.6)])
		SimEvent.GOAL:
			goals += 1
			_say("GOAL!", t.goal_pause)
			_refresh_score("")
		SimEvent.SAVE:
			_say("SAVE!", MESSAGE_TIME * 0.5)
		SimEvent.POST:
			_say("POST!", MESSAGE_TIME)


func show_state(s: SkaterState, t: SimTuning, dt: float) -> void:
	_stamina.value = s.stamina
	_stamina_fill.bg_color = Color(0.85, 0.20, 0.15) if s.winded else Color(0.20, 0.80, 0.40)
	_power.value = Shooting.slap_charge(s, t)
	_message_left -= dt
	_message.visible = _message_left > 0.0


func _refresh_score(extra: String) -> void:
	_score.text = "Goals %d   Shots %d%s" % [goals, shots, extra]


func _say(text: String, seconds: float) -> void:
	if _message_left > 0.0 and _message.text == "GOAL!":
		return
	_message.text = text
	_message_left = seconds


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
