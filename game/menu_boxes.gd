class_name MenuBoxes
extends Control
## The main screen: everything there is to play, a big picture for each. You and your friends are
## along the top. Whoever is there plays along in whatever you pick. The one you point at pops
## out with a white edge.

signal chosen(which: Box)
## He points at another one.
signal moved

## SPOT is one of the four places along the top, whichever _spot says.
enum Box { PLAY, PRO, SEASON, CUP, DUEL, SHOOTOUT, POND, REF, PLAYERS, PRACTICE, TUTORIAL, SETTINGS, QUIT, SPOT }

const BACK := Color8(16, 19, 25)
const QUIET := Color(0.16, 0.19, 0.24, 0.92)
const LEFT: float = 67.0
const FULL: float = 1786.0
const GAP: float = 16.0
const NAMES: Array[String] = ["Play Now", "Be a Pro", "Season", "Tournament", "1 v 1", "Shootout", "Pond", "Be a Ref", "Players", "Practice", "Tutorial", "Settings", "Quit"]
const PICTURES: Array[String] = ["play", "pro", "season", "over", "duel", "shootout", "pond", "referee"]
## One man, a whole career: friends cannot come along.
const ALONE: Array[Box] = [Box.PRO, Box.REF, Box.PRACTICE, Box.TUTORIAL]
const SPOTS: int = 4


## One place along the top: you, a friend, or an empty one.
class Spot:
	extends RefCounted
	var box: Rect2
	var plate: Panel
	var face: TextureRect
	var name: Label
	var below: Label
	var spinner: Spinner
	var ring: Color


var _at: Box = Box.PLAY
var _spot: int = 1
var _tiles: Array[PictureBox] = []
var _buttons: Array[Button] = []
var _spots: Array[Spot] = []
## Friends are in, so some of it has to wait.
var _together: bool = false
var _taken: int = 1
## This is a friend's screen, and only the host picks.
var waiting: bool = false


static func _box_of(which: Box, spot: int = 0) -> Rect2:
	match which:
		Box.PLAY:
			return Rect2(LEFT, 170, 880, 500)
		Box.PRO, Box.SEASON:
			return Rect2(963 + (which - Box.PRO) * 453.0, 170, 437, 500)
		Box.SPOT:
			return Rect2(660 + spot * 302.0, 40, 286, 96)
	var row: bool = which < Box.PLAYERS
	var wide: float = (FULL - GAP * 4.0) / 5.0
	var i: int = which - (Box.CUP if row else Box.PLAYERS)
	return Rect2(LEFT + i * (wide + GAP), 686 if row else 980, wide, 255 if row else 62)


func build() -> void:
	UiKit.cover(self, BACK)
	var stage: Control = UiKit.stage(self)
	UiKit.picture(stage, load("res://assets/textures/league.png") as Texture2D, Rect2(LEFT, 38, 160, 101))
	for which: int in PICTURES.size():
		var tile := PictureBox.new()
		stage.add_child(tile)
		tile.build(NAMES[which], PICTURES[which], _box_of(which as Box), 150 if which == Box.PLAY else 76 if which <= Box.SEASON else 56)
		tile.pointed.connect(_point_at.bind(which))
		tile.pressed.connect(func() -> void:
			_point_at(which as Box)
			accept())
		_tiles.append(tile)
	_tiles[Box.CUP].show_from(0.12)
	for which: int in range(Box.PLAYERS, Box.SPOT):
		var button: Button = UiKit.pill(stage, NAMES[which], 42, _box_of(which as Box), QUIET, Color.WHITE, 6)
		button.mouse_entered.connect(_point_at.bind(which))
		button.pressed.connect(func() -> void:
			_point_at(which as Box)
			accept())
		_buttons.append(button)
	for i: int in SPOTS:
		_spots.append(_build_spot(stage, i))
	show_people([], [])
	_show(true)


func _build_spot(stage: Control, i: int) -> Spot:
	var spot := Spot.new()
	spot.box = _box_of(Box.SPOT, i)
	spot.plate = UiKit.round_off(UiKit.plate(stage, spot.box, QUIET, 0.0), 6)
	spot.face = UiKit.picture(stage, null, Rect2(spot.box.position + Vector2(8, 0), Vector2(96, 96)))
	spot.face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	spot.name = UiKit.placed(stage, "", 44, Rect2(spot.box.position + Vector2(116, 0), Vector2(162, 96)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	spot.below = UiKit.placed(stage, "", 26, Rect2(spot.box.position + Vector2(116, 56), Vector2(162, 34)), UiKit.GOLD, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	spot.spinner = Spinner.put(stage, spot.box.position + Vector2(56, 48), 48)
	var button: Button = UiKit.clear_button(stage, "Friends", spot.box)
	button.mouse_entered.connect(func() -> void: _point_at_spot(i))
	button.pressed.connect(func() -> void:
		_point_at_spot(i)
		accept())
	return spot


## You first, then whoever is in, and then those who are on their way.
func show_people(here: Array[Person], coming: Array[Friend], you: String = "", star: CreatedPlayer = null) -> void:
	_together = here.size() > 1
	_taken = maxi(here.size(), 1)
	for i: int in SPOTS:
		var spot: Spot = _spots[i]
		var next: int = i - _taken
		var taken: bool = i < _taken
		var on_way: Friend = coming[next] if next >= 0 and next < coming.size() else null
		var name: String = ""
		if taken:
			name = you if i == 0 else Menu.plain(here[i].title())
		elif on_way != null:
			name = Menu.plain(on_way.name) if on_way.name != "" else "Friend"
		spot.ring = SkaterView.YOUR_RING if i == 0 or not taken else SkaterView.FRIEND_RINGS[here[i].place]
		spot.face.visible = taken
		spot.face.texture = _face_of(name, star if i == 0 else null) if taken else null
		spot.spinner.visible = on_way != null
		spot.below.visible = on_way != null
		spot.below.text = "Invited" if on_way != null and on_way.invited else "Calling"
		var known: bool = name != ""
		spot.name.text = name if known else "" if waiting else "+ Invite"
		spot.name.position = spot.box.position + (Vector2(116, -14 if on_way != null else 0) if known else Vector2.ZERO)
		var room: float = 162.0 if known else spot.box.size.x
		spot.name.size = Vector2(room, 96)
		spot.name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if known else HORIZONTAL_ALIGNMENT_CENTER
		UiKit.shrink(spot.name, room, 44)
	for which: int in _tiles.size():
		_tiles[which].shut(not _can(which as Box))
	for i: int in _buttons.size():
		_buttons[i].modulate.a = 1.0 if _can((Box.PLAYERS + i) as Box) else 0.35
	_show(true)


static func _face_of(name: String, star: CreatedPlayer) -> Texture2D:
	return load(CreatorPage.FACES % (star.face if star != null else absi(hash(name)) % 6)) as Texture2D


func _can(which: Box) -> bool:
	return not waiting and not (_together and which in ALONE)


func _point_at(which: Box) -> void:
	if which != _at:
		_at = which
		UiKit.tick()
		_show()
		moved.emit()


func _point_at_spot(i: int) -> void:
	if _at != Box.SPOT or _spot != i:
		_at = Box.SPOT
		_spot = i
		UiKit.tick()
		_show()


## To whatever is closest that way.
func steer(way: Vector2i) -> void:
	var from: Rect2 = _box_of(_at, _spot)
	var best: float = INF
	var to: Box = _at
	var spot: int = _spot
	for which: int in Box.size():
		for i: int in SPOTS if which == Box.SPOT else 1:
			var box: Rect2 = _box_of(which as Box, i)
			var gap: Vector2 = box.get_center() - from.get_center()
			# Only what lies past this one's edge on that side.
			var ahead: float = (box.position.x - from.end.x if way.x > 0 else from.position.x - box.end.x) if way.x != 0 else (box.position.y - from.end.y if way.y > 0 else from.position.y - box.end.y)
			if ahead < -1.0:
				continue
			var aside: float = absf(gap.y) if way.x != 0 else maxf(absf(gap.x) - box.size.x * 0.5, 0.0)
			if way.x != 0 and (box.end.y <= from.position.y or box.position.y >= from.end.y):
				continue
			var far: float = ahead * 4.0 + aside + absf(gap.x) * 0.01
			if far < best:
				best = far
				to = which as Box
				spot = i
	if to == Box.SPOT:
		_point_at_spot(spot)
	else:
		_point_at(to)


func pointed_at() -> Box:
	return _at


## The one the host points at stands out.
func watch(which: Box) -> void:
	for i: int in _tiles.size():
		_tiles[i].shut(i != which)
	if which != _at:
		_at = which
		_show()


func accept() -> void:
	if _can(_at):
		chosen.emit(_at)


## Which of the four places he is on: 0 is his own.
func spot() -> int:
	return _spot


func _show(at_once: bool = false) -> void:
	for i: int in _tiles.size():
		_tiles[i].light(i == _at, at_once)
	for i: int in _buttons.size():
		var on: bool = _at == Box.PLAYERS + i
		UiKit.tint(_buttons[i], Color.WHITE if on else QUIET, UiKit.INK if on else Color.WHITE, 6)
	for i: int in SPOTS:
		var on: bool = _at == Box.SPOT and _spot == i and not waiting
		var taken: bool = i < _taken
		var skin: StyleBoxFlat = _spots[i].plate.get_theme_stylebox("panel") as StyleBoxFlat
		skin.bg_color = Color.WHITE if on else QUIET if taken else Color(QUIET, 0.0)
		skin.set_border_width_all(0 if taken or on or waiting else 3)
		skin.border_color = QUIET.lightened(0.12)
		if taken:
			skin.border_width_left = 8
			skin.border_color = _spots[i].ring
		_spots[i].name.add_theme_color_override("font_color", UiKit.INK if on else Color.WHITE if taken else UiKit.SOFT)
