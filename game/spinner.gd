class_name Spinner
extends Control
## Turns round while something is on its way.

const TURNS: float = 1.1
const GAP: float = 1.7

var colour := UiKit.GOLD
var _at: float = 0.0


static func put(parent: Control, middle: Vector2, across: float, tint: Color = UiKit.GOLD) -> Spinner:
	var made := Spinner.new()
	made.size = Vector2.ONE * across
	made.position = middle - made.size * 0.5
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.colour = tint
	parent.add_child(made)
	return made


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_at = fposmod(_at + delta * TURNS * TAU, TAU)
		queue_redraw()


func _draw() -> void:
	var thick: float = maxf(size.x * 0.13, 3.0)
	var far: float = (size.x - thick) * 0.5
	draw_arc(size * 0.5, far, 0.0, TAU, 48, Color(1, 1, 1, 0.18), thick, true)
	draw_arc(size * 0.5, far, _at, _at + TAU - GAP - PI * 0.75, 32, colour, thick, true)
