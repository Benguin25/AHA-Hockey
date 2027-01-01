class_name ButtonRing
extends RefCounted
## The few buttons of a screen, for the arrow keys: a bright edge round the one
## that Enter presses. The mouse moves the same edge.

const EDGE: float = 8.0


## Where a button goes if the screen says so.
class Lead:
	extends RefCounted
	var to: Array[Button]
	var at_once: bool

	func _init(p_to: Array[Button], p_at_once: bool) -> void:
		to = p_to
		at_once = p_at_once

	func first() -> Button:
		for button: Button in to:
			if ButtonRing._can(button):
				return button
		return null


var at: Button
var _all: Array[Button] = []
var _edge: Panel
var _opened_at: int = 0
## By button and way.
var _leads: Dictionary[Array, Lead] = {}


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


## Where to go from a button if nothing lies straight that way: the first of these that can be
## pressed. With at_once it goes before what lies straight that way, too.
func lead(from: Button, way: Vector2i, to: Array[Button], at_once: bool = false) -> void:
	_leads[[from, way]] = Lead.new(to, at_once)


## What lies straight that way, then where this button leads, then whatever else is over there.
func steer(way: Vector2i) -> void:
	if at == null:
		return
	var lead: Lead = _leads.get([at, way])
	var led: Button = lead.first() if lead != null else null
	var there: Array[Button] = []
	var boxes: Array[Rect2] = []
	for button: Button in _all:
		if button != at and _can(button):
			there.append(button)
			boxes.append(Rect2(button.position, button.size))
	var from := Rect2(at.position, at.size)
	var best: int = next_to(from, boxes, way, true)
	if led != null and (best < 0 or lead.at_once):
		best = there.find(led)
	elif best < 0:
		best = next_to(from, boxes, way, false)
	if best >= 0:
		UiKit.tick()
		go_to(there[best])


## Which of these boxes is the next one that way, or -1. Straight means that it shares some of the
## row or column. Without straight, sideways still never goes to what lies more above or below than beside.
static func next_to(from: Rect2, boxes: Array[Rect2], way: Vector2i, straight: bool) -> int:
	var best: int = -1
	var near: float = INF
	var along: int = 0 if way.x != 0 else 1
	var across: int = 1 - along
	for i: int in boxes.size():
		var box: Rect2 = boxes[i]
		var ahead: float = box.position[along] - from.end[along] if way[along] > 0 else from.position[along] - box.end[along]
		var aside: float = maxf(maxf(box.position[across] - from.end[across], from.position[across] - box.end[across]), 0.0)
		if ahead < -1.0 or straight and aside > 0.0 or not straight and along == 0 and aside > ahead:
			continue
		# Of two as close, the one more in line.
		var far: float = ahead + 2.0 * aside + 0.1 * absf(box.get_center()[across] - from.get_center()[across])
		if far < near:
			near = far
			best = i
	return best


func accept() -> void:
	if at != null and _can(at):
		at.pressed.emit()
