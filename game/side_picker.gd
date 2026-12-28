class_name SidePicker
extends Control
## Everything somebody can play with, in a row above the crests of team select. Whoever plays
## stands over his team, the others wait small in the middle and push themselves to a side.
## Two at the most: against each other on two sides, together on one.

const MIDDLE: float = 960.0
## Over the crests, further out for the second one, and how high.
const ASIDE: float = 162.5
const NEXT: float = 100.0
const HIGH: float = 162.0
## Those who wait: how big, how far apart and how much room they all have.
const SMALL: float = 0.44
const APART: float = 58.0
const ROOM: float = 176.0
const BIG: float = 0.76
const MOST: int = 2
const WAITING := Color(0.68, 0.76, 0.87, 0.55)
const CPU := Color(0.16, 0.19, 0.24, 0.92)
const COLOURS: Array[Color] = [UiKit.ICE, UiKit.GREEN]


## One controller, or the keyboard and mouse.
class Chip:
	extends RefCounted
	var device: int
	## -1 on the left, 1 on the right, 0 not playing.
	var place: int = 0
	## The game put him there, and he has not touched it yet.
	var guessed: bool = false
	## Where it is drawn and how big, on its way there.
	var at: float = MIDDLE
	var size: float = SMALL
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


## -1 and 1 are the sides, 0 is out of the game. True if it moved.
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


## Where it belongs now.
func _spot_of(chip: Chip) -> float:
	var row: Array[Chip] = []
	for other: Chip in chips:
		if other.place == chip.place:
			row.append(other)
	var i: int = row.find(chip)
	if chip.place != 0:
		return MIDDLE + chip.place * (ASIDE + i * NEXT)
	return MIDDLE + (i - (row.size() - 1) * 0.5) * minf(APART, ROOM / row.size())


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var part: float = 1.0 - exp(-16.0 * delta)
	for chip: Chip in chips:
		chip.at = lerpf(chip.at, _spot_of(chip), part)
		chip.size = lerpf(chip.size, SMALL if chip.place == 0 else BIG, part)
		chip.shake = maxf(chip.shake - delta * 3.0, 0.0)
	queue_redraw()


func _draw() -> void:
	for side: int in [-1, 1]:
		if not chips.any(func(chip: Chip) -> bool: return chip.place == side):
			var box := Rect2(MIDDLE + side * ASIDE - 48, HIGH - 25, 96, 50)
			var plate: StyleBoxFlat = UiKit.panel(CPU)
			plate.set_corner_radius_all(12)
			draw_style_box(plate, box)
			draw_string(_font, box.position + Vector2(0, 38), "CPU", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 36, UiKit.SOFT)
	for chip: Chip in chips:
		var number: int = number_of(chip.device)
		var at := Vector2(chip.at + sin(chip.shake * 25.0) * 12.0 * chip.shake, HIGH)
		draw_device(self, chip.device, at, chip.size, WAITING if number < 0 else COLOURS[number])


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
