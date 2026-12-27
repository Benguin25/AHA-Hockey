class_name TuningPanel
extends CanvasLayer
## F1 panel. Builds a slider for every ranged value in the tuning resources, so
## a new value shows up here on its own. Changes apply immediately.

signal changed

const WIDTH: float = 520.0

var _files: Dictionary[String, Resource] = {}
var _status: Label
var _rows: VBoxContainer


## files maps a file name in tuning/ to the live resource the game is using.
func build(files: Dictionary[String, Resource]) -> void:
	_files = files
	visible = false
	layer = 10
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.13, 0.92)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := Label.new()
	title.text = "Tuning (F1 to close)"
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	_button(buttons, "Save to file", save)
	_button(buttons, "Undo unsaved changes", reload)
	_status = Label.new()
	_status.text = "Changes apply right away. Save keeps them."
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(0.70, 0.80, 0.95))
	column.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 16)
	scroll.add_child(margin)
	margin.add_child(_rows)
	_fill_rows()


func save() -> void:
	for file: String in _files:
		var error: Error = TuningStore.save_tuning(_files[file], file)
		if error != OK:
			_status.text = "Could not save %s: %s" % [file, error_string(error)]
			return
	_status.text = "Saved to " + TuningStore.save_location()


func reload() -> void:
	for file: String in _files:
		var saved: Resource = TuningStore.load_tuning(file)
		for p: Dictionary in _ranged(saved):
			_files[file].set(p["name"], saved.get(p["name"]))
	_fill_rows()
	changed.emit()
	_status.text = "Back to the saved values."


func _fill_rows() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for file: String in _files:
		var res: Resource = _files[file]
		for p: Dictionary in res.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_GROUP and p["name"] != "Resource":
				var heading := Label.new()
				heading.text = "\n" + String(p["name"])
				heading.add_theme_font_size_override("font_size", 20)
				heading.add_theme_color_override("font_color", Color(1.0, 0.75, 0.25))
				_rows.add_child(heading)
			elif _is_ranged(p):
				_add_slider(res, p)


func _add_slider(res: Resource, p: Dictionary) -> void:
	var property: StringName = p["name"]
	var parts: PackedStringArray = String(p["hint_string"]).split(",")
	var row := HBoxContainer.new()
	_rows.add_child(row)
	var label := Label.new()
	label.text = String(property).capitalize()
	label.custom_minimum_size.x = 215
	label.clip_text = true
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = String(property)
	slider.min_value = float(parts[0])
	slider.max_value = float(parts[1])
	slider.step = float(parts[2])
	slider.value = float(res.get(property))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# No keyboard focus, or WASD and arrows would move sliders. No wheel
	# either, so scrolling the list never changes a value.
	slider.focus_mode = Control.FOCUS_NONE
	slider.scrollable = false
	row.add_child(slider)
	var number := Label.new()
	number.text = _short(slider.value)
	number.custom_minimum_size.x = 62
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	slider.value_changed.connect(func(value: float) -> void:
		res.set(property, value)
		number.text = _short(value)
		changed.emit())


static func _ranged(res: Resource) -> Array[Dictionary]:
	return res.get_property_list().filter(_is_ranged)


static func _is_ranged(p: Dictionary) -> bool:
	return p["hint"] == PROPERTY_HINT_RANGE and int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0


static func _short(value: float) -> String:
	return String.num(value, 3)


func _button(parent: Control, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
