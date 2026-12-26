class_name UiKit
extends RefCounted
## One look for every screen: slanted dark panels, condensed type, ice-blue accents.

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
