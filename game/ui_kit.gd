class_name UiKit
extends RefCounted
## One look for every screen: slanted dark panels, condensed type, ice-blue accents.

## How long a new screen ignores what the mouse happens to lie on.
const SETTLE_MSEC: int = 150
const BOLD := "res://assets/fonts/BarlowCondensed-Bold.ttf"
const HEAVY := "res://assets/fonts/BarlowCondensed-ExtraBold.ttf"
const LIGHT := "res://assets/fonts/BarlowCondensed-SemiBold.ttf"
const NUMBERS := "res://assets/fonts/SairaCondensed-ExtraBold.ttf"
const BUTTONS := "res://assets/fonts/Buttons.ttf"
const DARK := Color(0.022, 0.032, 0.062, 0.94)
const RAISED := Color(0.07, 0.10, 0.17, 0.94)
const ICE := Color(0.29, 0.74, 0.97)
const GOLD := Color(1.0, 0.76, 0.27)
const SOFT := Color(0.68, 0.76, 0.87)
const GREEN := Color(0.27, 0.86, 0.42)
const RED := Color(0.95, 0.33, 0.27)
## The dark of the full screens, and what is written on white.
const NIGHT := Color(0.015, 0.03, 0.067)
const INK := Color8(10, 13, 20)
const SLANT: float = 0.16

## Called whenever the arrow keys or the mouse move to something else, or a value turns.
static var on_move: Callable
static var _faces: Array[Font] = []


## Every face can show the buttons of a controller.
static func _static_init() -> void:
	var buttons := load(BUTTONS) as Font
	for face: String in [BOLD, HEAVY, LIGHT, NUMBERS]:
		var font := load(face) as Font
		if buttons not in font.fallbacks:
			font.fallbacks = font.fallbacks + ([buttons] as Array[Font])
		# Kept, or it would be loaded again without them.
		_faces.append(font)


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


## The same over several lines. A label that gets its words first grows to one long line.
static func paragraph(parent: Node, words: String, size: int, box: Rect2, colour := Color.WHITE, face: String = BOLD,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label: Label = placed(parent, "", size, box, colour, face, align)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = words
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


static func tick() -> void:
	if on_move.is_valid():
		on_move.call()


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


## Smaller letters until the line fits.
static func shrink(label: Label, wide: float, letters: int) -> void:
	var long: float = label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	label.add_theme_font_size_override("font_size", floori(letters * minf(1.0, wide / maxf(long, 1.0))))


## A key and what it does, in the bar along the bottom that starts at y. Returns where the next one goes.
static func hint(parent: Control, y: float, x: float, key: String, words: String, press: Callable = Callable()) -> float:
	var font := load(HEAVY) as Font
	var wide: float = font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 24.0
	var at := Vector2(x, y + 23.0)
	var drawn: bool = key.unicode_at(0) >= Pad.FIRST_PICTURE
	if not drawn:
		round_off(plate(parent, Rect2(at, Vector2(wide, 40)), Color.WHITE, 0.0), 7)
	placed(parent, key, 40 if drawn else 28, Rect2(at, Vector2(wide, 40)), Color.WHITE if drawn else INK, HEAVY)
	var long: float = (load(BOLD) as Font).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	placed(parent, words, 34, Rect2(at + Vector2(wide + 12, 0), Vector2(long + 4, 40)), Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	if press.is_valid():
		clear_button(parent, words, Rect2(at - Vector2(8, 12), Vector2(wide + long + 34, 64))).pressed.connect(press)
	return x + wide + long + 54.0


static func round_off(node: Panel, corner: int) -> Panel:
	(node.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(corner)
	return node
