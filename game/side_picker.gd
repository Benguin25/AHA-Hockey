class_name SidePicker
extends Control
## Everything somebody can play with, each on a row of its own between the two crests of team
## select. All start in the middle, which is not playing, and push themselves next to a team and
## back. Four at the most: against each other on two sides, together on one.

const MIDDLE := Vector2(960.0, 499.0)
## Next to a crest is this far from the middle.
const ASIDE: float = 66.0
## All the rows share this height, and none is taller than TALL. Below TIGHT the pictures shrink.
const ROOM: float = 380.0
const TALL: float = 84.0
const TIGHT: float = 56.0
const SMALL: float = 0.6
const BIG: float = 0.8
const MOST: int = LocalPlayer.MOST
## Under the picture of somebody online.
const NAME_ROOM := Vector2(96.0, 200.0)
const NAME_LETTERS: int = 30
const NAME_DOWN: float = 44.0
const LIFT: float = 12.0
const WAITING := Color(0.68, 0.76, 0.87, 0.55)


## One controller, or the keyboard and mouse.
class Chip:
	extends RefCounted
	var device: int
	## -1 on the left, 1 on the right, 0 not playing.
	var place: int = 0
	## Which of LocalPlayer.COLOURS is his, in the middle as well. -1 if they ran out.
	var colour: int = -1
	## Where it is drawn and how big, on its way there. Zero is not drawn yet.
	var at := Vector2.ZERO
	var size: float = SMALL
	## Cannot go that way: it shakes its head.
	var shake: float = 0.0
	## Online it is a person and not a device: his name, his colour, and whether he is ready.
	var who: String = ""
	var paint: Color
	var hand: Person.Hand
	var you: bool = false
	var ready: bool = false

	func _init(p_device: int) -> void:
		device = p_device


var chips: Array[Chip] = []


## Everybody keeps his place, unless it is fresh: then they are all in the middle.
func list_devices(fresh: bool = false) -> void:
	var before: Array[Chip] = chips.filter(func(chip: Chip) -> bool: return chip.who == "")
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
	_give_colours()
	queue_redraw()


## Online: everybody in this game, on his own PC. sides has -1, 0 or 1 for each.
func show_people(people: Array[Person], myself: Person, sides: Array[int]) -> void:
	var before: Array[Chip] = chips
	chips = []
	for i: int in people.size():
		var person: Person = people[i]
		# Nobody has a controller with a number like this.
		var number: int = -10 - person.place
		var chip := Chip.new(number)
		for old: Chip in before:
			if old.device == number and old.who != "":
				chip = old
		chip.who = Menu.plain(person.title())
		chip.you = person == myself
		chip.paint = LocalPlayer.COLOURS[0] if chip.you else SkaterView.FRIEND_RINGS[person.place].lightened(0.35)
		chip.hand = person.hand
		# The host counts as ready from the start, but nobody is without a side.
		chip.ready = sides[i] != 0 and person.status() == "READY"
		chip.place = sides[i]
		chips.append(chip)
	queue_redraw()


## He pulled it out.
func forget(device: int) -> void:
	chips.assign(chips.filter(func(chip: Chip) -> bool: return chip.device != device))
	_give_colours()
	queue_redraw()


func chip_of(device: int) -> Chip:
	for chip: Chip in chips:
		if chip.device == device:
			return chip
	# One that Windows has not told about, but somebody is pressing it.
	var made := Chip.new(device)
	chips.push_front(made)
	_give_colours()
	return made


## Everybody keeps the colour he has. With more of them than colours, whoever plays has one
## first, then the controllers, then the keyboard.
func _give_colours() -> void:
	for chip: Chip in chips:
		if chip.colour >= 0:
			continue
		for i: int in LocalPlayer.COLOURS.size():
			if not chips.any(func(other: Chip) -> bool: return other.colour == i):
				chip.colour = i
				break
		if chip.colour >= 0:
			continue
		for k: int in range(chips.size() - 1, -1, -1):
			var other: Chip = chips[k]
			if other.colour >= 0 and other.place == 0 and (chip.place != 0 or other.device == LocalInput.KEYS):
				chip.colour = other.colour
				other.colour = -1
				break


## -1 and 1 are the sides, 0 is not playing. True if it moved.
func put(device: int, place: int) -> bool:
	var chip: Chip = chip_of(device)
	if place == chip.place or chip.place == 0 and who_plays().size() >= MOST:
		chip.shake = 1.0
		return false
	chip.place = place
	_give_colours()
	return true


## The left side first, so the one on the left is player 1.
func who_plays() -> Array[Chip]:
	var found: Array[Chip] = []
	for place: int in [-1, 1]:
		for chip: Chip in chips:
			if chip.place == place:
				found.append(chip)
	return found


## Which of them he is, or -1.
func number_of(device: int) -> int:
	var all: Array[Chip] = who_plays()
	for i: int in all.size():
		if all[i].device == device:
			return i
	return -1


func is_versus() -> bool:
	var all: Array[Chip] = who_plays()
	return not all.is_empty() and all[0].place != all[-1].place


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


func _row() -> float:
	return minf(TALL, ROOM / maxi(chips.size(), 1))


## Where it belongs now.
func spot_of(chip: Chip) -> Vector2:
	return MIDDLE + Vector2(chip.place * ASIDE, (chips.find(chip) - (chips.size() - 1) * 0.5) * _row())


func size_of(chip: Chip) -> float:
	return (SMALL if chip.place == 0 else BIG) * minf(1.0, _row() / TIGHT)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var part: float = 1.0 - exp(-16.0 * delta)
	for chip: Chip in chips:
		if chip.at == Vector2.ZERO:
			chip.at = spot_of(chip)
			chip.size = size_of(chip)
		chip.at = chip.at.lerp(spot_of(chip), part)
		chip.size = lerpf(chip.size, size_of(chip), part)
		chip.shake = maxf(chip.shake - delta * 3.0, 0.0)
	queue_redraw()


func _draw() -> void:
	var full: bool = who_plays().size() >= MOST
	if chips.any(func(chip: Chip) -> bool: return chip.who != ""):
		_draw_people()
		return
	for chip: Chip in chips:
		draw_device(self, chip.device, chip.at + Vector2(sin(chip.shake * 25.0) * 12.0 * chip.shake, 0), chip.size, WAITING if chip.colour < 0 else LocalPlayer.COLOURS[chip.colour])
		_draw_ways(chip, chip.at.y, full)


## Where he can go: to both sides, or back to the middle.
func _draw_ways(chip: Chip, y: float, full: bool) -> void:
	for way: int in [-1, 1]:
		if chip.place == 0 and not full or chip.place == -way:
			var tip := Vector2(MIDDLE.x + way * (58.0 if chip.place == 0 else 22.0), y)
			draw_polyline(PackedVector2Array([tip + Vector2(-way * 7, -10), tip, tip + Vector2(-way * 7, 10)]), WAITING, 4.0, true)


## His name under his controller, in green with a tick once he is ready. Only you can move yours.
func _draw_people() -> void:
	var face: Font = load(UiKit.HEAVY) as Font
	for chip: Chip in chips:
		var at: Vector2 = chip.at - Vector2(0, LIFT)
		draw_device(self, LocalInput.KEYS if chip.hand == Person.Hand.KEYS else 0, at, chip.size, chip.paint, chip.hand == Person.Hand.PLAYSTATION)
		if chip.you:
			_draw_ways(chip, at.y, false)
		var tick: float = 22.0 if chip.ready else 0.0
		var room: float = (NAME_ROOM.y if chip.place == 0 else NAME_ROOM.x) - tick
		var letters: int = NAME_LETTERS
		while letters > 14 and face.get_string_size(chip.who, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > room:
			letters -= 1
		var wide: float = minf(face.get_string_size(chip.who, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x, room)
		var from := Vector2(chip.at.x - (wide + tick) * 0.5, at.y + NAME_DOWN)
		var ink: Color = UiKit.GREEN if chip.ready else Color.WHITE
		draw_string_outline(face, from, chip.who, HORIZONTAL_ALIGNMENT_LEFT, room, letters, 10, Color(UiKit.NIGHT, 0.8))
		draw_string(face, from, chip.who, HORIZONTAL_ALIGNMENT_LEFT, room, letters, ink)
		if chip.ready:
			var end: Vector2 = from + Vector2(wide + 7.0, -9.0)
			draw_polyline(PackedVector2Array([end, end + Vector2(5, 6), end + Vector2(15, -7)]), ink, 4.0, true)


## A small picture of it round this point, about 110 wide.
static func draw_device(on: CanvasItem, device: int, at: Vector2, size: float, colour: Color, sony: bool = false) -> void:
	on.draw_set_transform(at, 0.0, Vector2.ONE * size)
	if device == LocalInput.KEYS:
		_draw_keys(on, colour)
	else:
		_draw_pad(on, colour, sony or Pad.make_of(device) == Pad.Make.PLAYSTATION)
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
