class_name StartScreen
extends CanvasLayer
## Pick a difficulty with a key or a click. Stands in until there is a real menu.

signal chosen(mode: String)

const CHOICES: Array[Array] = [
	[KEY_1, "rookie", "1   Rookie"], [KEY_2, "pro", "2   Pro"],
	[KEY_3, "all_star", "3   All-Star"], [KEY_4, "practice", "4   Practice (no opponents)"]]
const CONTROLS := """WASD  skate          Shift  sprint          Mouse  aim

WITH THE PUCK
Left click  wrist shot, hold for a slap shot
Right click  pass, hold for harder          E  saucer pass
Space  deke          F  protect the puck
Hold left click as a pass arrives  one-timer

WITHOUT THE PUCK
Left click  body check          Right click  switch player
Space  poke check          E  stick lift

FACEOFF   left or right click right after the puck drops"""

var _title: Label


func build() -> void:
	layer = 5
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.07, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	centre.add_child(column)
	_title = _text(column, 64)
	for choice: Array in CHOICES:
		var button := Button.new()
		button.text = choice[2]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(560, 58)
		button.add_theme_font_size_override("font_size", 28)
		button.pressed.connect(func() -> void: chosen.emit(choice[1]))
		column.add_child(button)
	_text(column, 20).text = "\n" + CONTROLS


func show_title(title: String) -> void:
	_title.text = title
	visible = true


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible or key == null or not key.pressed or key.echo:
		return
	for choice: Array in CHOICES:
		if key.physical_keycode == choice[0]:
			get_viewport().set_input_as_handled()
			chosen.emit(choice[1])


func _text(parent: Control, size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	parent.add_child(label)
	return label
