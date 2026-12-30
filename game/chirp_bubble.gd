class_name ChirpBubble
extends Control
## A speech bubble over whoever has just flattened somebody.

const WAIT: float = 0.45
const TIME: float = 2.2
const LETTERS: int = 34
const TALL: float = 58.0
## Pixels between the point of the bubble and the edge of the screen.
const EDGE: float = 24.0

## Who is talking, or -1.
var skater: int = -1
var _words: String = ""
var _age: float = 0.0
var _at := Vector2.ZERO
var _font: Font = load(UiKit.HEAVY) as Font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func on_event(e: SimEvent) -> void:
	var huge: bool = e.detail == "smash"
	if not e.flattened() or e.skater < 0 or not Chirps.speaks(huge, e.tick) or skater >= 0 and not huge:
		return
	skater = e.skater
	_words = Chirps.line_for(huge, e.tick)
	_age = 0.0


## Anybody, anything. The last one to speak is the one you hear.
func say(who: int, words: String) -> void:
	skater = who
	_words = words
	_age = WAIT


func hush() -> void:
	skater = -1
	visible = false


## at is over his head on the screen, and seen is whether that is in the picture.
func follow(at: Vector2, seen: bool, dt: float) -> void:
	_age += dt
	if _age > WAIT + TIME:
		hush()
		return
	visible = seen and _age > WAIT
	_at = at
	queue_redraw()


func _draw() -> void:
	var up: float = _age - WAIT
	var pop: float = lerpf(0.3, 1.0, smoothstep(0.0, 0.10, up)) + 0.12 * sin(clampf(up / 0.25, 0.0, 1.0) * PI)
	modulate.a = clampf((TIME - up) * 5.0, 0.0, 1.0)
	var wide: float = _font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x + 44.0
	var tip := Vector2(clampf(_at.x, EDGE + 40.0, size.x - EDGE - 40.0), clampf(_at.y - 14.0, TALL + 40.0, size.y - EDGE))
	draw_set_transform(tip, 0.0, Vector2.ONE * pop)
	# Near the edge the bubble moves over, and only its point stays with him.
	var left: float = clampf(-wide * 0.35, EDGE - tip.x, size.x - EDGE - wide - tip.x)
	var box := Rect2(left, -TALL - 22.0, wide, TALL)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color.WHITE
	skin.set_corner_radius_all(20)
	skin.shadow_color = Color(0, 0, 0, 0.35)
	skin.shadow_size = 6
	draw_style_box(skin, box)
	draw_colored_polygon(PackedVector2Array([Vector2(-14, -23), Vector2(12, -23), Vector2(0, 0)]), Color.WHITE)
	draw_string(_font, box.position + Vector2(22.0, 41.0), _words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, UiKit.INK)
