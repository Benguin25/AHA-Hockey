class_name Menu
extends CanvasLayer
## Main, pause and result screen in one. Mouse, or arrow keys and Enter.

signal play_chosen
signal practice_chosen
signal resumed
signal clicked

const BUTTON_SIZE := Vector2(520, 60)
const CONTROLS: Array[Array] = [
	["", "WITH THE PUCK", "WITHOUT THE PUCK"],
	["W A S D", "Skate", "Skate"],
	["Shift", "Sprint", "Sprint"],
	["Mouse", "Aim shots and passes", "Aim checks"],
	["Left click", "Wrist shot. Hold for a slap shot", "Body check"],
	["Right click", "Pass. Hold for harder", "Switch player"],
	["Space", "Deke", "Poke check"],
	["E", "Saucer pass", "Stick lift"],
	["F", "Protect the puck", ""],
	["", "", ""],
	["One-timer", "Hold left click while a pass is on its way to you", ""],
	["One-touch pass", "Right click while a pass is on its way to you", ""],
	["Faceoff", "Click right after the puck drops", ""],
	["Esc", "Pause", ""],
	["F11", "Fullscreen on or off", ""],
	["F1", "Tuning sliders", ""],
]

var settings: GameSettings

var _title: Label
var _subtitle: Label
var _main_page: Control
var _controls_page: Control
var _resume: Button
var _play: Button
var _level: Button
var _minutes: Button
var _volume: Button
var _back: Button


func build(p_settings: GameSettings) -> void:
	settings = p_settings
	layer = 5
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.07, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_main_page = _page()
	var column: Control = _main_page.get_child(0) as Control
	_title = _text(column, 76, Color.WHITE)
	_subtitle = _text(column, 24, Color(0.72, 0.80, 0.92))
	_resume = _button(column, "Resume", func() -> void: resumed.emit())
	_play = _button(column, "Play", func() -> void: play_chosen.emit())
	_button(column, "Practice", func() -> void: practice_chosen.emit())
	_level = _button(column, "", _next_level)
	_minutes = _button(column, "", _next_minutes)
	_volume = _button(column, "", _next_volume)
	_button(column, "Controls", _show_controls)
	_button(column, "Quit", func() -> void: get_tree().quit())

	_controls_page = _page()
	var list: Control = _controls_page.get_child(0) as Control
	_text(list, 48, Color.WHITE).text = "CONTROLS"
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 48)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	for row: Array in CONTROLS:
		for i: int in 3:
			var cell: Label = _text(grid, 24, Color(1.0, 0.78, 0.30) if i == 0 or row[0] == "" else Color.WHITE)
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			cell.text = row[i]
	_back = _button(list, "Back", _show_main)
	_refresh()


## Resume only shows when there is a game to go back to.
func open(title: String, subtitle: String, can_resume: bool) -> void:
	_title.text = title
	_subtitle.text = subtitle
	_subtitle.visible = subtitle != ""
	_resume.visible = can_resume
	_play.text = "New game" if can_resume else "Play"
	visible = true
	_show_main()


## True if Escape did something here, such as leaving the controls page.
func go_back() -> bool:
	if not _controls_page.visible:
		return false
	_show_main()
	return true


func can_resume() -> bool:
	return _resume.visible


func _next_level() -> void:
	settings.level = (settings.level + 1) % GameSettings.LEVELS.size()
	_changed()


func _next_minutes() -> void:
	var at: int = GameSettings.MINUTES.find(settings.minutes)
	settings.minutes = GameSettings.MINUTES[(at + 1) % GameSettings.MINUTES.size()]
	_changed()


func _next_volume() -> void:
	settings.volume = settings.volume + 1 if settings.volume < 10 else 0
	_changed()


func _changed() -> void:
	settings.write()
	SoundBoard.set_volume(settings.volume / 10.0)
	_refresh()


func _refresh() -> void:
	_level.text = "Difficulty:  " + GameSettings.LEVEL_NAMES[settings.level]
	_minutes.text = "Periods:  3 x %d min" % settings.minutes
	_volume.text = "Sound:  " + ("Off" if settings.volume == 0 else "%d" % settings.volume)


func _show_controls() -> void:
	_main_page.visible = false
	_controls_page.visible = true
	_back.grab_focus()


func _show_main() -> void:
	_main_page.visible = true
	_controls_page.visible = false
	(_resume if _resume.visible else _play).grab_focus()


func _page() -> Control:
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	centre.add_child(column)
	return centre


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 28)
	button.add_theme_stylebox_override("normal", _box(Color(0.10, 0.15, 0.28, 0.92)))
	button.add_theme_stylebox_override("hover", _box(Color(0.12, 0.33, 0.85)))
	button.add_theme_stylebox_override("pressed", _box(Color(0.08, 0.22, 0.60)))
	var outline: StyleBoxFlat = _box(Color(0, 0, 0, 0))
	outline.set_border_width_all(3)
	outline.border_color = Color(1.0, 0.78, 0.30)
	button.add_theme_stylebox_override("focus", outline)
	button.pressed.connect(func() -> void:
		clicked.emit()
		action.call())
	parent.add_child(button)
	return button


static func _box(colour: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(6)
	return box


func _text(parent: Control, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	parent.add_child(label)
	return label
