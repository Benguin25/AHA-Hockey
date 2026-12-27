class_name ButtonRing
extends RefCounted
## The few buttons of a screen, for the arrow keys: a bright edge round the one
## that Enter presses. The mouse moves the same edge.

const EDGE: float = 8.0

var at: Button
var _all: Array[Button] = []
var _edge: Panel
var _opened_at: int = 0


func _init(stage: Control) -> void:
	_edge = UiKit.plate(stage, Rect2(), Color(0, 0, 0, 0), 0.0)
	var line: StyleBoxFlat = _edge.get_theme_stylebox("panel") as StyleBoxFlat
	line.draw_center = false
	line.set_border_width_all(5)
	line.border_color = UiKit.ICE


func add(button: Button, corner: int = 0) -> void:
	button.set_meta(&"corner", corner)
	button.mouse_entered.connect(func() -> void:
		# A mouse that was already lying there when the screen opened picks nothing.
		if Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC and not button.disabled and button != at:
			UiKit.tick()
			go_to(button))
	_all.append(button)


func open(first: Button) -> void:
	_opened_at = Time.get_ticks_msec()
	go_to(first)


func go_to(button: Button) -> void:
	at = button
	_edge.visible = at != null
	if at != null:
		_edge.position = at.position - Vector2.ONE * EDGE
		_edge.size = at.size + Vector2.ONE * EDGE * 2.0
		var corner: int = at.get_meta(&"corner", 0)
		(_edge.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(corner + int(EDGE) if corner > 0 else 0)


## Call after buttons came, went or changed size.
func refresh(best: Button) -> void:
	go_to(at if at != null and _can(at) else best)


static func _can(button: Button) -> bool:
	return button.visible and not button.disabled


## The nearest one that way.
func steer(way: Vector2i) -> void:
	if at == null:
		return
	var from: Vector2 = at.position + at.size * 0.5
	var best: Button = null
	var near: float = INF
	for button: Button in _all:
		var off: Vector2 = button.position + button.size * 0.5 - from
		var along: float = off.dot(Vector2(way))
		if button == at or not _can(button) or along < 20.0:
			continue
		var far: float = along + 2.0 * absf(off.dot(Vector2(way.y, way.x)))
		if far < near:
			near = far
			best = button
	if best != null:
		UiKit.tick()
		go_to(best)


func accept() -> void:
	if at != null and _can(at):
		at.pressed.emit()
