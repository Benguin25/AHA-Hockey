class_name SidePicker
extends Control
## Everything somebody can play with, one under the other in the middle of team select. Each
## controller pushes itself to the left or the right team. Two at the most: against each
## other on two sides, together on one.

const MIDDLE: float = 960.0
const ASIDE: float = 236.0
const TOP: float = 495.0
const ROW: float = 128.0
## With many of them they stand closer, above the numbers of the teams.
const ROOM: float = 560.0
const MOST: int = 2
const REST := Color(0.03, 0.05, 0.08, 0.78)
const COLOURS: Array[Color] = [UiKit.ICE, UiKit.GREEN]


## One controller, or the keyboard and mouse.
class Chip:
	extends RefCounted
	var device: int
	## -1 on the left, 1 on the right, 0 not playing.
	var place: int = 0
	## Where it is drawn, on its way there.
	var at: float = 0.0
	## Cannot go that way: it shakes its head.
	var shake: float = 0.0

	func _init(p_device: int) -> void:
		device = p_device


var chips: Array[Chip] = []
var _font: Font = load(UiKit.BOLD) as Font


## Everybody keeps his place, unless it is fresh: then they are all in the middle.
func list_devices(fresh: bool = false) -> void:
	var before: Array[Chip] = chips
	chips = []
	for device: int in Pad.plugged() + [LocalInput.KEYS]:
		var chip := Chip.new(device)
		for old: Chip in before:
			if old.device == device and not fresh:
				chip = old
		chips.append(chip)
	if not fresh:
		for old: Chip in before:
			if old not in chips:
				chips.push_front(old)
	queue_redraw()


## He pulled it out.
func forget(device: int) -> void:
	chips.assign(chips.filter(func(chip: Chip) -> bool: return chip.device != device))
	queue_redraw()


func chip_of(device: int) -> Chip:
	for chip: Chip in chips:
		if chip.device == device:
			return chip
	# One that Windows has not told about, but somebody is pressing it.
	var made := Chip.new(device)
	chips.push_front(made)
	return made


## True if it moved.
func push(device: int, way: int) -> bool:
	return put(device, clampi(chip_of(device).place + way, -1, 1))


func put(device: int, place: int) -> bool:
	var chip: Chip = chip_of(device)
	if place == chip.place or chip.place == 0 and who_plays().size() >= MOST:
		chip.shake = 1.0
		return false
	chip.place = place
	return true


## The left side first, so the one on the left is player 1.
func who_plays() -> Array[Chip]:
	var found: Array[Chip] = []
	for place: int in [-1, 1]:
		for chip: Chip in chips:
			if chip.place == place:
				found.append(chip)
	return found


## Which of the two he is, or -1.
func number_of(device: int) -> int:
	var all: Array[Chip] = who_plays()
	for i: int in all.size():
		if all[i].device == device:
			return i
	return -1


func is_versus() -> bool:
	var all: Array[Chip] = who_plays()
	return all.size() == MOST and all[0].place != all[1].place


## What it is, and which one if there are more like it.
func name_of(device: int) -> String:
	if device == LocalInput.KEYS:
		return "Keyboard and mouse"
	var make: Pad.Make = Pad.make_of(device)
	var turn: int = 1
	var like: int = 0
	for chip: Chip in chips:
		if chip.device >= 0 and Pad.make_of(chip.device) == make:
			like += 1
			turn += int(chip.device < device)
	return (["Xbox", "PlayStation"][make] as String) + (" %d" % turn if like > 1 else "")


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	for chip: Chip in chips:
		chip.at = lerpf(chip.at, chip.place, 1.0 - exp(-16.0 * delta))
		chip.shake = maxf(chip.shake - delta * 3.0, 0.0)
	queue_redraw()


func _draw() -> void:
	var row: float = minf(ROW, ROOM / chips.size())
	var top: float = TOP - (chips.size() - 1) * row * 0.5
	for i: int in chips.size():
		var chip: Chip = chips[i]
		var y: float = top + i * row
		# The way it can go.
		draw_style_box(UiKit.panel(REST, UiKit.SLANT), Rect2(MIDDLE - 340, y - 52, 680, 104))
		draw_line(Vector2(MIDDLE - ASIDE, y - 8), Vector2(MIDDLE + ASIDE, y - 8), Color(1, 1, 1, 0.13), 4.0, true)
		for side: float in [-1.0, 0.0, 1.0]:
			draw_circle(Vector2(MIDDLE + side * ASIDE, y - 8), 8.0, Color(1, 1, 1, 0.20), true, -1.0, true)
		var number: int = number_of(chip.device)
		var colour: Color = Color(0.86, 0.90, 0.96) if number < 0 else COLOURS[number]
		var at := Vector2(MIDDLE + chip.at * ASIDE + sin(chip.shake * 25.0) * 12.0 * chip.shake, y - 8)
		draw_device(self, chip.device, at, 1.0, colour)
		if chip.place == 0:
			var nudge: float = 5.0 * sin(Time.get_ticks_msec() * 0.005)
			for side: float in [-1.0, 1.0]:
				var tip := at + Vector2(side * (98.0 + nudge), 0)
				draw_polyline(PackedVector2Array([tip + Vector2(-side * 14, -18), tip, tip + Vector2(-side * 14, 18)]), Color.WHITE, 6.0, true)
		var words: String = name_of(chip.device)
		if number >= 0 and who_plays().size() == MOST:
			words = "Player %d" % (number + 1)
		draw_string(_font, Vector2(at.x - 160, y + 44), words, HORIZONTAL_ALIGNMENT_CENTER, 320, 26, UiKit.SOFT if number < 0 else Color.WHITE)


## A small picture of it round this point, about 110 wide.
static func draw_device(on: CanvasItem, device: int, at: Vector2, size: float, colour: Color) -> void:
	on.draw_set_transform(at, 0.0, Vector2.ONE * size)
	if device == LocalInput.KEYS:
		_draw_keys(on, colour)
	else:
		_draw_pad(on, colour, Pad.make_of(device) == Pad.Make.PLAYSTATION)
	on.draw_set_transform(Vector2.ZERO)


static func _draw_pad(on: CanvasItem, colour: Color, sony: bool) -> void:
	var dark := Color(UiKit.INK, 0.9)
	# Shoulders, the body, and a grip on both sides.
	for side: float in [-1.0, 1.0]:
		on.draw_line(Vector2(side * 22, -24), Vector2(side * 38, -21), colour.darkened(0.25), 9.0, true)
		on.draw_colored_polygon(_grip(side), colour)
		on.draw_polyline(_grip(side), colour, 1.5, true)
	var body := StyleBoxFlat.new()
	body.bg_color = colour
	body.set_corner_radius_all(16)
	on.draw_style_box(body, Rect2(-42, -23, 84, 38))
	if sony:
		on.draw_rect(Rect2(-13, -20, 26, 14), dark)
	else:
		on.draw_circle(Vector2(0, -14), 5.0, dark, true, -1.0, true)
	# An Xbox controller has its left stick up and the arrows down, a PlayStation one the other way round.
	var stick := Vector2(-15, 7) if sony else Vector2(-29, -6)
	var arrows := Vector2(-31, -6) if sony else Vector2(-15, 8)
	for spot: Vector2 in [stick, Vector2(15, 7)]:
		on.draw_circle(spot, 7.5, dark, true, -1.0, true)
		on.draw_circle(spot, 4.0, colour.darkened(0.35), true, -1.0, true)
	on.draw_rect(Rect2(arrows - Vector2(7, 2.5), Vector2(14, 5)), dark)
	on.draw_rect(Rect2(arrows - Vector2(2.5, 7), Vector2(5, 14)), dark)
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		on.draw_circle(Vector2(31, -6) + way * 6.5, 3.1, dark, true, -1.0, true)


static func _grip(side: float) -> PackedVector2Array:
	var line := Curve2D.new()
	line.add_point(Vector2(side * 30, -22), Vector2.ZERO, Vector2(side * 14, 0))
	line.add_point(Vector2(side * 52, 12), Vector2(-side * 3, -18), Vector2(side * 3, 14))
	line.add_point(Vector2(side * 44, 32), Vector2(side * 8, 2), Vector2(-side * 10, 0))
	line.add_point(Vector2(side * 24, 12), Vector2(side * 6, 8), Vector2.ZERO)
	return line.tessellate(4, 3.0)


static func _draw_keys(on: CanvasItem, colour: Color) -> void:
	var dark := Color(UiKit.INK, 0.9)
	var body := StyleBoxFlat.new()
	body.bg_color = colour
	body.set_corner_radius_all(7)
	on.draw_style_box(body, Rect2(-56, -20, 80, 42))
	for row: int in 3:
		for k: int in 6:
			if row < 2:
				on.draw_rect(Rect2(-51 + k * 12, -15 + row * 12, 9, 9), dark)
	on.draw_rect(Rect2(-51, 9, 9, 8), dark)
	on.draw_rect(Rect2(-39, 9, 45, 8), dark)
	on.draw_rect(Rect2(9, 9, 9, 8), dark)
	var mouse := StyleBoxFlat.new()
	mouse.bg_color = colour
	mouse.set_corner_radius_all(13)
	on.draw_style_box(mouse, Rect2(32, -18, 26, 40))
	on.draw_line(Vector2(45, -14), Vector2(45, -4), dark, 4.0, true)
