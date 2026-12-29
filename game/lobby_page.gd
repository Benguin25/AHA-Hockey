class_name LobbyPage
extends Control
## The online lobby: everybody who is in stands on the ice, with his name and whether he is ready
## over his head. An empty spot is an invite to copy.

## Ready for a friend. For the host it is on to the rules.
signal go_pressed
signal name_pressed
signal celly_wanted(kind: int)
signal invite_pressed
signal code_pressed
signal back_pressed

const PICTURE := "res://assets/menu/lobby.jpg"
const FOOT: float = 996.0
## Where a man stands on the screen, and how far the next one is.
const FIRST: float = 331.0
const NEXT: float = 419.5
const SPOT := Rect2(-145, 320, 290, 480)
const QUIET := Color(0.03, 0.05, 0.08, 0.80)
const BUTTON := Color(0.16, 0.19, 0.24, 0.92)
const NAME_ROOM: float = 390.0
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
	var add: Button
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
var _copy: Button
var _code: Button
var _foot: Control
var _spots: Array[Spot] = []
var _online: Online
var _kind: int = 0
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
	_copy = UiKit.pill(stage, "Copy invite", 42, Rect2(1600, 44, 250, 72), Color.WHITE, UiKit.INK, 8)
	_copy.pressed.connect(copy)
	_code = UiKit.pill(stage, "Paste friend code", 36, Rect2(1280, 44, 300, 72), BUTTON, Color.WHITE, 8)
	_code.pressed.connect(paste_code)
	for i: int in LobbyMen.PLACES:
		_spots.append(_build_spot(stage, FIRST + i * NEXT))
	UiKit.plate(stage, Rect2(-2000, FOOT, 6000, 400), Color(0.03, 0.045, 0.08, 0.94), 0.0)
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_foot)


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
	UiKit.placed(spot.empty, "+", 110, Rect2(0, 160, SPOT.size.x, 120), Color.WHITE, UiKit.HEAVY)
	UiKit.placed(spot.empty, "Invite", 40, Rect2(0, 276, SPOT.size.x, 52), Color.WHITE, UiKit.HEAVY)
	spot.add = UiKit.clear_button(spot.empty, "Invite", Rect2(Vector2.ZERO, SPOT.size))
	spot.add.pressed.connect(copy)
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


func refresh(online: Online) -> void:
	_online = online
	var link: Link = online.link()
	var hosting: bool = online.host != null
	_status.text = online.status.replace("\n", " ")
	_copy.visible = online.invite != "" and hosting
	_copy.text = "Copied" if online.invited else "Copy invite"
	_code.visible = hosting and link.people.size() < Link.MOST_PEOPLE
	var here: Array[Person] = []
	if link != null:
		here = link.people
	_title.text = Menu.plain(here[0].title()) + ("'s lobby" if here[0].name != "" else " hosts") if not here.is_empty() else "Lobby"
	for i: int in _spots.size():
		_show_spot(i, here[i] if i < here.size() else null, hosting and online.invite != "")
	name_keys()


func _show_spot(i: int, who: Person, can_invite: bool) -> void:
	var spot: Spot = _spots[i]
	spot.box.visible = who != null
	spot.empty.visible = who == null and can_invite
	_men.put(i, who.club if who != null else -1)
	if who == null:
		spot.seen = -1
		return
	var you: bool = who == _online.link().myself
	spot.name.text = Menu.plain(who.title())
	UiKit.shrink(spot.name, NAME_ROOM, 54)
	var status: String = who.status()
	var fine: bool = status == "READY"
	spot.state.text = status
	var tag: StyleBoxFlat = UiKit.panel(UiKit.GREEN if fine else QUIET, 0.0, 18.0)
	tag.content_margin_top = 1
	tag.content_margin_bottom = 1
	tag.set_corner_radius_all(6)
	spot.state.add_theme_stylebox_override("normal", tag)
	spot.state.add_theme_color_override("font_color", UiKit.INK if fine else UiKit.SOFT)
	spot.state.size = Vector2(spot.state.get_minimum_size().x, 38)
	spot.state.position.x = -spot.state.size.x * 0.5
	(spot.line.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = SkaterView.YOUR_RING if you else SkaterView.FRIEND_RINGS[who.place]
	spot.below.text = "Host" if who.place == 0 else "%d ms" % who.ping
	if spot.seen >= 0 and spot.seen != who.cellies and who.celly > 0:
		_men.celebrate(i, who.celly)
	spot.seen = who.cellies


## Pressed while nobody is ready it does nothing.
func can_go() -> bool:
	if _online == null or _online.link() == null:
		return false
	return _online.host == null or _online.host.all_ready()


func name_keys() -> void:
	# A key that is being clicked has to stay where it is, so only when something is different.
	var now: Array = [Pad.on, can_go(), _copy.visible, _code.visible, _online != null and _online.link() != null and _online.link().myself.stage == Link.Stage.READY, Pad.back_name()]
	if now == _said:
		return
	_said = now
	for old: Node in _foot.get_children():
		_foot.remove_child(old)
		old.queue_free()
	if _online == null or _online.link() == null:
		return
	var pad: bool = Pad.on
	var words: String = "Start" if _online.host != null else "Not ready" if _online.link().myself.stage == Link.Stage.READY else "Ready"
	var x: float = 70.0
	if can_go():
		x = UiKit.hint(_foot, FOOT, x, Pad.name_of(Pad.ACCEPT) if pad else "Enter", words, accept)
	x = UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_Y) if pad else "N", "Change name", ask_name)
	x = UiKit.hint(_foot, FOOT, x, "\u2191 \u2193", "Celly", func() -> void: steer(Vector2i.DOWN))
	if _copy.visible:
		x = UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_X) if pad else "C", "Copy invite", copy)
	if _code.visible:
		x = UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_RIGHT_SHOULDER) if pad else "V", "Paste friend code", paste_code)
	UiKit.hint(_foot, FOOT, x, Pad.back_name(), "Leave", func() -> void: back_pressed.emit())


func accept() -> void:
	if can_go():
		go_pressed.emit()


## The next celly, or the one before. Everybody sees it.
func steer(way: Vector2i) -> void:
	if way.y != 0:
		_kind = posmod(_kind - 1 + way.y, Celly.COUNT) + 1 if _kind > 0 else 1
		celly_wanted.emit(_kind)


func copy() -> void:
	if _copy.visible:
		invite_pressed.emit()


func paste_code() -> void:
	if _code.visible:
		code_pressed.emit()


func ask_name() -> void:
	name_pressed.emit()
