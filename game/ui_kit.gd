class_name UiKit
extends RefCounted
## One look for every screen: slanted dark panels, condensed type, ice-blue accents.

## How long a new screen ignores what the mouse happens to lie on.
const SETTLE_MSEC: int = 150
const BOLD := "res://assets/fonts/BarlowCondensed-Bold.ttf"
const HEAVY := "res://assets/fonts/BarlowCondensed-ExtraBold.ttf"
const LIGHT := "res://assets/fonts/BarlowCondensed-SemiBold.ttf"
const NUMBERS := "res://assets/fonts/SairaCondensed-ExtraBold.ttf"
const DARK := Color(0.022, 0.032, 0.062, 0.94)
const RAISED := Color(0.07, 0.10, 0.17, 0.94)
const ICE := Color(0.29, 0.74, 0.97)
const GOLD := Color(1.0, 0.76, 0.27)
const SOFT := Color(0.68, 0.76, 0.87)
const SLANT: float = 0.16


static func panel(colour: Color, slant: float = 0.0, margin: float = 0.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.skew = Vector2(slant, 0)
	box.set_content_margin_all(margin)
	box.anti_aliasing_size = 0.8
	return box


static func text(parent: Node, words: String, size: int, colour := Color.WHITE, face: String = BOLD) -> Label:
	var label := Label.new()
	label.text = words
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", load(face) as Font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	parent.add_child(label)
	return label


## Text in a fixed box, for screens laid out by hand.
static func placed(parent: Node, words: String, size: int, box: Rect2, colour := Color.WHITE, face: String = BOLD,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label: Label = text(parent, words, size, colour, face)
	# This face sits low in its line.
	label.position = box.position - Vector2(0, size * 0.085 if face == NUMBERS else 0.0)
	label.size = box.size
	label.horizontal_alignment = align
	return label


static func plate(parent: Node, box: Rect2, colour: Color, slant: float = SLANT) -> Panel:
	var node := Panel.new()
	node.position = box.position
	node.size = box.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel", panel(colour, slant))
	parent.add_child(node)
	return node


static func picture(parent: Node, art: Texture2D, box: Rect2) -> TextureRect:
	var node := TextureRect.new()
	node.texture = art
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.position = box.position
	node.size = box.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


static func button(parent: Node, words: String, wide: float, action: Callable, size: int = 40) -> Button:
	var node := Button.new()
	node.text = words
	node.alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.custom_minimum_size = Vector2(wide, size * 1.55)
	node.add_theme_font_override("font", load(HEAVY) as Font)
	node.add_theme_font_size_override("font_size", size)
	for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
		node.add_theme_color_override(state, Color.WHITE)
	node.add_theme_color_override("font_pressed_color", GOLD)
	var rest: StyleBoxFlat = panel(Color(0.06, 0.09, 0.16, 0.80), SLANT)
	var lit: StyleBoxFlat = panel(Color(0.06, 0.36, 0.66, 0.96), SLANT)
	lit.border_width_left = 8
	lit.border_color = GOLD
	for box: StyleBoxFlat in [rest, lit]:
		box.content_margin_left = 34
		box.content_margin_right = 26
	node.add_theme_stylebox_override("normal", rest)
	node.add_theme_stylebox_override("hover", lit)
	node.add_theme_stylebox_override("pressed", lit)
	node.add_theme_stylebox_override("focus", lit)
	# One highlight: the mouse moves the same one the arrow keys do.
	node.mouse_entered.connect(node.grab_focus)
	node.pressed.connect(action)
	parent.add_child(node)
	return node


## One colour behind everything on a screen.
static func cover(parent: Control, colour: Color) -> ColorRect:
	var node := ColorRect.new()
	node.color = colour
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(node)
	return node


## A picture that fills the screen whatever its shape.
static func backdrop(parent: Control) -> TextureRect:
	var node := TextureRect.new()
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


## 1920 x 1080 in the middle of the screen, for things placed by hand.
static func stage(parent: Control) -> Control:
	var node := Control.new()
	node.set_anchors_preset(Control.PRESET_CENTER)
	node.offset_left = -960
	node.offset_right = 960
	node.offset_top = -540
	node.offset_bottom = 540
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


## From one colour to another across a box, or the whole screen for an empty
## one. Goes from start to the far edge that way, or to stop.
static func fade(parent: Control, box: Rect2, way: Vector2, start: Vector2, from: Color, to: Color, stop := Vector2.ZERO) -> TextureRect:
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.set_color(0, from)
	ramp.gradient.set_color(1, to)
	ramp.width = 256 if way.x != 0.0 else 4
	ramp.height = 256 if way.y != 0.0 else 4
	ramp.fill_from = start
	ramp.fill_to = stop if stop != Vector2.ZERO else way
	var node := TextureRect.new()
	node.texture = ramp
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if box.has_area():
		node.position = box.position
		node.size = box.size
	else:
		node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(node)
	return node


## Somewhere to click that draws nothing. The keyboard goes another way.
static func clear_button(parent: Control, words: String, box: Rect2) -> Button:
	var node := Button.new()
	node.accessibility_name = words
	node.position = box.position
	node.size = box.size
	node.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		node.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	parent.add_child(node)
	return node


## A button with round ends, or square ones for a corner of 0.
static func pill(parent: Control, words: String, letters: int, box: Rect2, colour: Color, ink: Color, corner: int = 40) -> Button:
	var node: Button = clear_button(parent, words, box)
	node.text = words
	node.add_theme_font_override("font", load(HEAVY if corner == 0 else BOLD) as Font)
	node.add_theme_font_size_override("font_size", letters)
	tint(node, colour, ink, corner)
	return node


static func tint(node: Button, colour: Color, ink: Color, corner: int = 0) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var back: StyleBoxFlat = panel(colour if state == "normal" else colour.lerp(Color(0.35, 0.62, 0.95), 0.35))
		back.set_corner_radius_all(corner)
		node.add_theme_stylebox_override(state, back)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, ink)
