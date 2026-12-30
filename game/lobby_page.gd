class_name LobbyPage
extends Control
## The online lobby: everybody who is in stands on the ice, with his name and whether he is ready
## over his head. The host has his friends on the right, to invite them, and everybody he waits for has a spot.

## Ready for a friend. For the host it is on to the rules.
signal go_pressed
signal name_pressed
signal celly_wanted(kind: int)
## The host's: his own code, a friend's code, and a friend from the list.
signal copy_pressed
signal code_pressed
signal friend_pressed(who: Friend)
signal back_pressed
## The host turns to something else to play.
signal game_turned(way: int)

const PICTURE := "res://assets/menu/lobby.jpg"
const FOOT: float = 996.0
## Where a man stands on the screen, and how far the next one is.
const FIRST: float = 331.0
const NEXT: float = 419.5
const SPOT := Rect2(-145, 320, 290, 480)
const QUIET := Color(0.03, 0.05, 0.08, 0.80)
const BUTTON := Color(0.16, 0.19, 0.24, 0.92)
const NAME_ROOM: float = 390.0
## The friends on the right, over the last spot, as long as that one is free.
const SIDE := Rect2(1390, 30, 480, 940)
const ROWS: int = 6
const DASH: float = 11.0


## What is drawn around one man.
class Spot:
	extends RefCounted
	var box: Control
	var name: Label
	var state: Label
	var line: Panel
	var below: Label
	var empty: Control
	## Somebody who is on his way.
	var crest: TextureRect
	var spinner: Spinner
	## How many cellies of his were shown. -1 when he has just come in.
	var seen: int = -1


## An empty place on the ice.
class Dashes:
	extends Control

	func _draw() -> void:
		var corners: Array[Vector2] = [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
		for i: int in 4:
			draw_dashed_line(corners[i], corners[(i + 1) % 4], Color(1, 1, 1, 0.45), 4.0, DASH)


var _men: LobbyMen
var _title: Label
var _status: Label
var _start: Button
var _side: Control
var _list: FriendList
var _none: Label
var _copy: Button
var _code: Button
var _spinner: Spinner
var _making: Spinner
## What Enter presses for the host: 0 is Start, then the friends, then the two about codes.
var _at: int = -1
var _copied: bool = false
var _foot: Control
var _spots: Array[Spot] = []
var _online: Online
var _kind: int = 0
## What the host is going to start.
var game: String = ""
var _photo: TextureRect
## What the bar at the bottom is about.
var _said: Array = []


func build() -> void:
	UiKit.cover(self, Color8(8, 12, 20))
	_photo = UiKit.backdrop(self)
	_men = LobbyMen.new()
	add_child(_men)
	_men.build()
	UiKit.fade(self, Rect2(), Vector2.DOWN, Vector2.ZERO, Color(UiKit.NIGHT, 0.85), Color(UiKit.NIGHT, 0.0), Vector2(0, 0.30))
	var stage: Control = UiKit.stage(self)
	_title = UiKit.placed(stage, "", 76, Rect2(70, 30, 1000, 100), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_status = UiKit.placed(stage, "", 32, Rect2(70, 122, 1180, 80), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_status.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_spinner = Spinner.put(stage, Vector2(94, 148), 48)
	_start = UiKit.pill(stage, "Start", 52, Rect2(1070, 44, 280, 92), Color.WHITE, UiKit.INK, 10)
	_start.mouse_entered.connect(func() -> void: _go_to(0))
	_start.pressed.connect(func() -> void: go_pressed.emit())
	for i: int in LobbyMen.PLACES:
		_spots.append(_build_spot(stage, FIRST + i * NEXT))
	_build_side(stage)
	UiKit.plate(stage, Rect2(-2000, FOOT, 6000, 400), Color(0.03, 0.045, 0.08, 0.94), 0.0)
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_foot)


func _build_side(stage: Control) -> void:
	_side = Control.new()
	_side.position = SIDE.position
	_side.size = SIDE.size
	stage.add_child(_side)
	UiKit.round_off(UiKit.plate(_side, Rect2(Vector2.ZERO, SIDE.size), Color(0.031, 0.047, 0.086, 0.96), 0.0), 14)
	UiKit.placed(_side, "Invite friends", 50, Rect2(28, 14, 420, 70), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_list = FriendList.new()
	_side.add_child(_list)
	_list.build(Rect2(0, 92, SIDE.size.x, ROWS * FriendList.HIGH + 40), ROWS)
	_list.pointed.connect(func(row: int) -> void: _go_to(row + 1))
	_list.pressed.connect(func(who: Friend) -> void: friend_pressed.emit(who))
	_none = UiKit.paragraph(_side, "Nobody here yet.\nPlay with a friend once, and after that you invite them from here.", 32, Rect2(40, 250, 400, 200), UiKit.SOFT)
	UiKit.placed(_side, "First time with a friend? Send them\nyour code, or paste theirs. Same thing.", 30, Rect2(28, 736, 424, 90), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_copy = UiKit.pill(_side, "Copy my code", 34, Rect2(24, 836, 210, 76), BUTTON, Color.WHITE, 8)
	_copy.pressed.connect(copy)
	_making = Spinner.put(_side, Vector2(56, 874), 40)
	_code = UiKit.pill(_side, "Paste theirs", 34, Rect2(246, 836, 210, 76), BUTTON, Color.WHITE, 8)
	_code.pressed.connect(paste_code)
	_copy.mouse_entered.connect(func() -> void: _go_to(_list.lines.size() + 1))
	_code.mouse_entered.connect(func() -> void: _go_to(_list.lines.size() + 2))


func _build_spot(stage: Control, x: float) -> Spot:
	var spot := Spot.new()
	spot.box = Control.new()
	spot.box.position.x = x
	spot.box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(spot.box)
	spot.name = UiKit.placed(spot.box, "", 54, Rect2(-NAME_ROOM * 0.5, 176, NAME_ROOM, 66), Color.WHITE, UiKit.HEAVY)
	spot.name.add_theme_constant_override("outline_size", 12)
	spot.name.add_theme_color_override("font_outline_color", Color(UiKit.NIGHT, 0.6))
	spot.state = UiKit.placed(spot.box, "", 28, Rect2(0, 242, 0, 38), Color.WHITE, UiKit.HEAVY)
	spot.line = UiKit.round_off(UiKit.plate(spot.box, Rect2(-120, 872, 240, 8), Color.WHITE, 0.0), 4)
	spot.below = UiKit.placed(spot.box, "", 28, Rect2(-150, 886, 300, 42), Color.WHITE)
	spot.below.add_theme_constant_override("outline_size", 10)
	spot.below.add_theme_color_override("font_outline_color", Color(UiKit.NIGHT, 0.7))
	spot.empty = Dashes.new()
	spot.empty.position = Vector2(x, 0) + SPOT.position
	spot.empty.size = SPOT.size
	spot.empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(spot.empty)
	spot.crest = UiKit.picture(spot.empty, null, Rect2(SPOT.size.x * 0.5 - 70, 150, 140, 140))
	spot.spinner = Spinner.put(spot.empty, Vector2(SPOT.size.x * 0.5, 350), 64)
	return spot


func open() -> void:
	_photo.texture = load(PICTURE) as Texture2D
	for spot: Spot in _spots:
		spot.seen = -1
	_men.open()
	if _online != null:
		refresh(_online)


func close() -> void:
	_men.close()
	_photo.texture = null


func refresh(online: Online, copied: bool = false) -> void:
	_online = online
	_copied = copied
	var link: Link = online.link()
	if link == null:
		return
	var hosting: bool = online.host != null
	var here: Array[Person] = link.people
	_status.text = online.status.replace("\n", " ")
	var making: bool = hosting and online.phone.is_making()
	_status.modulate = Color(1.0, 0.62, 0.55) if online.failed else Color.WHITE
	_status.add_theme_font_size_override("font_size", 40 if making else 32)
	_status.add_theme_color_override("font_color", UiKit.GOLD if making else UiKit.SOFT)
	_spinner.visible = hosting and (online.phone.is_making() or not online.expected().is_empty()) and not online.failed
	_status.position.x = 134.0 if _spinner.visible else 70.0
	_title.text = Menu.plain(here[0].title()) + ("'s lobby" if here[0].name != "" else " hosts")
	_side.visible = hosting and here.size() < Link.MOST_PEOPLE
	var coming: Array[Friend] = online.expected()
	for i: int in _spots.size():
		var next: int = i - here.size()
		# The last spot is behind the friends.
		var free: bool = next >= 0 and hosting and i < _spots.size() - 1
		_show_spot(i, here[i] if next < 0 else null, coming[next] if free and next < coming.size() else null, free)
	if _side.visible:
		_fill_side()
	var could: bool = _start.visible
	_start.visible = hosting and can_go()
	if _start.visible and not could or not _is_there(_at):
		_at = 0 if _start.visible else 1 if not _list.lines.is_empty() else _list.lines.size() + 1
	_show_choice()
	name_keys()


func _fill_side() -> void:
	var lines: Array[FriendList.Line] = []
	var inside: Array[Friend] = []
	for who: Friend in _online.phone.friends():
		if who.room != null:
			inside.append(who)
			continue
		var line := FriendList.Line.new(who)
		if _online.is_fetching(who):
			line.words = "Calling..."
			line.button = "Cancel"
			line.spins = true
		elif who.invited:
			line.words = "Invited"
			line.button = "Cancel"
			line.spins = true
		elif who.is_on():
			line.button = "Invite"
		lines.append(line)
	_list.fill(lines)
	_none.visible = lines.is_empty() and inside.is_empty()
	var making: bool = _online.phone.is_making()
	_copy.disabled = _online.phone.code == ""
	_making.visible = making
	_copy.text = "     Making it" if making else "Copied" if _copied else "Copy my code"


func _show_spot(i: int, who: Person, coming: Friend, free: bool) -> void:
	var spot: Spot = _spots[i]
	spot.box.visible = who != null or coming != null
	spot.empty.visible = who == null and free
	spot.crest.visible = coming != null
	spot.spinner.visible = coming != null
	spot.line.visible = who != null
	spot.below.visible = who != null
	_men.put(i, who.club if who != null else -1)
	if who == null:
		spot.seen = -1
		if coming != null:
			spot.name.text = Menu.plain(coming.name) if coming.name != "" else "Your friend"
			UiKit.shrink(spot.name, NAME_ROOM, 54)
			spot.crest.texture = League.club(coming.club).crest if coming.name != "" else null
			_tag(spot, "INVITED" if coming.invited else "CALLING", UiKit.GOLD, UiKit.INK)
		return
	var you: bool = who == _online.link().myself
	spot.name.text = Menu.plain(who.title())
	UiKit.shrink(spot.name, NAME_ROOM, 54)
	var status: String = who.status()
	var fine: bool = status == "READY"
	_tag(spot, status, UiKit.GREEN if fine else QUIET, UiKit.INK if fine else UiKit.SOFT)
	(spot.line.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = SkaterView.YOUR_RING if you else SkaterView.FRIEND_RINGS[who.place]
	spot.below.text = "Host" if who.place == 0 else "%d ms" % who.ping
	if spot.seen >= 0 and spot.seen != who.cellies and who.celly > 0:
		_men.celebrate(i, who.celly)
	spot.seen = who.cellies


func _tag(spot: Spot, words: String, colour: Color, ink: Color) -> void:
	spot.state.text = words
	var tag: StyleBoxFlat = UiKit.panel(colour, 0.0, 18.0)
	tag.content_margin_top = 1
	tag.content_margin_bottom = 1
	tag.set_corner_radius_all(6)
	spot.state.add_theme_stylebox_override("normal", tag)
	spot.state.add_theme_color_override("font_color", ink)
	spot.state.size = Vector2(spot.state.get_minimum_size().x, 38)
	spot.state.position.x = -spot.state.size.x * 0.5


# ---- the host's choice ----

func _is_there(which: int) -> bool:
	if which == 0:
		return _start.visible
	return _side.visible and which > 0 and which <= _list.lines.size() + 2


func _go_to(which: int) -> void:
	if which == _at or not _is_there(which):
		return
	_at = which
	UiKit.tick()
	_show_choice()
	name_keys()


func _show_choice() -> void:
	var friends: int = _list.lines.size()
	_list.go_to(_at - 1 if _at >= 1 and _at <= friends else -1)
	for pair: Array in [[_copy, friends + 1], [_code, friends + 2], [_start, 0]]:
		var on: bool = _at == pair[1]
		UiKit.tint(pair[0], Color.WHITE if on else BUTTON, UiKit.INK if on else Color.WHITE, 8 if pair[0] != _start else 10)
	_copy.modulate.a = 0.5 if _copy.disabled and not _making.visible else 1.0


## Pressed while nobody is ready it does nothing.
func can_go() -> bool:
	if _online == null or _online.link() == null:
		return false
	return _online.host == null or _online.host.all_ready()


func name_keys() -> void:
	# A key that is being clicked has to stay where it is, so only when something is different.
	var hosting: bool = _online != null and _online.host != null
	var ready_now: bool = _online != null and _online.link() != null and _online.link().myself.stage == Link.Stage.READY
	var presses: String = _choice_words() if hosting else "" if not can_go() else "Not ready" if ready_now else "Ready"
	var now: Array = [Pad.on, presses, _side.visible, hosting, Pad.back_name(), game]
	if now == _said:
		return
	_said = now
	for old: Node in _foot.get_children():
		_foot.remove_child(old)
		old.queue_free()
	if _online == null or _online.link() == null:
		return
	var pad: bool = Pad.on
	var x: float = 70.0
	if presses != "":
		x = UiKit.hint(_foot, FOOT, x, Pad.name_of(Pad.ACCEPT) if pad else "Enter", presses, accept)
	if _side.visible:
		x = UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_X) if pad else "C", "Copy my code", copy)
		x = UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_RIGHT_SHOULDER) if pad else "V", "Paste their code", paste_code)
	if hosting:
		x = UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_LEFT_SHOULDER) if pad else "Q", "Playing: %s" % game, func() -> void: game_turned.emit(1))
	x = UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_Y) if pad else "N", "Change name", ask_name)
	x = UiKit.hint(_foot, FOOT, x, "\u2190 \u2192", "Celly", func() -> void: steer(Vector2i.RIGHT))
	UiKit.hint(_foot, FOOT, x, Pad.back_name(), "Leave", func() -> void: back_pressed.emit())


func _choice_words() -> String:
	if _at == 0:
		return "Start"
	var friends: int = _list.lines.size()
	if _at >= 1 and _at <= friends:
		return _list.lines[_at - 1].button
	return ""


func accept() -> void:
	if _online == null or _online.host == null:
		if can_go():
			go_pressed.emit()
		return
	var friends: int = _list.lines.size()
	if _at == 0:
		if can_go():
			go_pressed.emit()
	elif not _side.visible:
		return
	elif _at <= friends:
		_list.press()
	elif _at == friends + 1:
		copy()
	else:
		paste_code()


## Up and down goes through the host's friends. To the side is the next celly, or the one before,
## and everybody sees it.
func steer(way: Vector2i) -> void:
	var friends: int = _list.lines.size()
	if way.y != 0 and _online != null and _online.host != null:
		if _at > friends + 1 and way.y < 0:
			# The two about codes are side by side.
			_go_to(friends if friends > 0 else 0)
		elif _at <= friends:
			_go_to(_at + way.y)
		elif way.y < 0:
			_go_to(friends if friends > 0 else 0)
		return
	if way.x != 0 and _side.visible and _at > friends:
		_go_to(friends + (2 if way.x > 0 else 1))
		return
	var turn: int = way.x if way.x != 0 else way.y
	_kind = posmod(_kind - 1 + turn, Celly.COUNT) + 1 if _kind > 0 else 1
	celly_wanted.emit(_kind)


func copy() -> void:
	if _side.visible and not _copy.disabled:
		copy_pressed.emit()


func paste_code() -> void:
	if _side.visible:
		code_pressed.emit()


func roll(way: int) -> void:
	if _side.visible:
		_list.roll(way)


func ask_name() -> void:
	name_pressed.emit()
