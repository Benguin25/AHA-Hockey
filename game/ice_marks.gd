class_name IceMarks
extends SubViewport
## Remembers every cut the skates make, as a picture of the whole rink that the
## ice shader reads. Nothing is ever redrawn: each frame only adds to it.
## Red is cuts, green is snow.

const DOTS_PER_METRE: float = 38.0


class Pen:
	extends Node2D
	## From x, y, to x, y in metres, then strength and snow.
	var strokes: Array[PackedFloat32Array] = []
	var half := Vector2.ZERO
	var wipe: bool = true

	func _draw() -> void:
		if wipe:
			wipe = false
			draw_rect(Rect2(Vector2.ZERO, half * 2.0 * DOTS_PER_METRE), Color(0, 0, 0, 1))
		for s: PackedFloat32Array in strokes:
			var a: Vector2 = (Vector2(s[0], s[1]) + half) * DOTS_PER_METRE
			var b: Vector2 = (Vector2(s[2], s[3]) + half) * DOTS_PER_METRE
			if s[5] > 0.0:
				draw_line(a, b, Color(0.0, 1.0, 0.0, s[5]), 7.0)
				draw_line(a, b, Color(0.7, 1.0, 0.0, s[4]), 4.0)
			else:
				draw_line(a, b, Color(1.0, 0.0, 0.0, s[4]), 1.4, true)
		strokes.clear()


var _pen := Pen.new()


func build(rink: RinkSpec) -> void:
	size = Vector2i(Vector2(rink.width, rink.length) * DOTS_PER_METRE)
	disable_3d = true
	transparent_bg = false
	render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	render_target_update_mode = SubViewport.UPDATE_ONCE
	_pen.half = Vector2(rink.half_width(), rink.half_length())
	add_child(_pen)


## A skate moved from one spot to another. Snow is for hard stops.
func cut(from: Vector2, to: Vector2, strength: float, snow: float = 0.0) -> void:
	if from.distance_to(to) > 1.0:
		return
	_pen.strokes.append(PackedFloat32Array([from.x, from.y, to.x, to.y, strength, snow]))


## Fresh ice.
func clean() -> void:
	_pen.strokes.clear()
	_pen.wipe = true


func _process(_delta: float) -> void:
	if _pen.strokes.is_empty() and not _pen.wipe:
		return
	_pen.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE
