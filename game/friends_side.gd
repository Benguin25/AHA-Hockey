class_name FriendsSide
extends Control
## Your friends, over the right side of the main screen: one button to invite or join each, and the
## two about codes for somebody new. Everything happens in here, so the main screen never goes away.

## The host's own code, a friend's code, and a friend from the list.
signal copy_pressed
signal code_pressed
signal friend_pressed(who: Friend)
signal friend_removed(who: Friend)
signal back_pressed
## Everybody out.
signal close_pressed

const PANEL := Color(0.031, 0.047, 0.086)
const BUTTON := Color(0.165, 0.18, 0.212)
const WRONG := Color(1.0, 0.62, 0.55)
const LEFT: float = 1330.0
const INSIDE: float = 1374.0
const WIDE: float = 502.0
const ROWS: int = 5
const FOOT: float = 984.0
const SLIDE_TIME: float = 0.18

var _panel: Control
var _list: FriendList
var _none: Label
var _new: Label
var _wrong: Label
var _copy: Button
var _code: Button
var _making: Spinner
## What Enter presses: the friends, and then the two about codes.
var _at: int = 0
## Remove was pressed on him once.
var _sure: Friend
var _copied: bool = false
var _foot: Control
var _online: Online
## What the keys at the bottom are about.
var _said: Array = []


func build() -> void:
	visible = false
	# Over the big pictures, which stand out from their page.
	z_index = 9
	UiKit.cover(self, Color(UiKit.NIGHT, 0.55))
	var away: Button = UiKit.clear_button(self, "Close", Rect2())
	away.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	away.pressed.connect(func() -> void: back_pressed.emit())
	_panel = UiKit.stage(self)
	# Wide screens go on to the right of it. A click beside the buttons does nothing.
	var back: Panel = UiKit.round_off(UiKit.plate(_panel, Rect2(LEFT, -2000, 4000, 5000), PANEL, 0.0), 0)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.placed(_panel, "Play with friends", 62, Rect2(INSIDE, 44, 520, 76), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_list = FriendList.new()
	_panel.add_child(_list)
	_list.build(Rect2(LEFT + 16, 150, 560, ROWS * FriendList.HIGH + 40), ROWS)
	_list.pointed.connect(func(row: int) -> void: _go_to(row))
	_list.pressed.connect(func(who: Friend) -> void: friend_pressed.emit(who))
	_none = UiKit.placed(_panel, "No friends yet", 36, Rect2(INSIDE, 160, WIDE, 60), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.plate(_panel, Rect2(INSIDE, 700, WIDE, 2), Color(1, 1, 1, 0.12), 0.0)
	_new = UiKit.placed(_panel, "Somebody new", 42, Rect2(INSIDE, 724, WIDE, 56), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_wrong = UiKit.paragraph(_panel, "", 28, Rect2(INSIDE, 712, WIDE, 80), WRONG, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_copy = UiKit.pill(_panel, "Copy my code", 40, Rect2(INSIDE, 800, WIDE, 84), BUTTON, Color.WHITE, 10)
	_copy.pressed.connect(copy)
	_making = Spinner.put(_panel, Vector2(INSIDE + 50, 842), 40)
	_code = UiKit.pill(_panel, "Paste a friend's code", 40, Rect2(INSIDE, 900, WIDE, 84), BUTTON, Color.WHITE, 10)
	_code.pressed.connect(paste_code)
	_copy.mouse_entered.connect(func() -> void: _go_to(_list.lines.size()))
	_code.mouse_entered.connect(func() -> void: _go_to(_list.lines.size() + 1))
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_foot)


func open(online: Online, copied: bool) -> void:
	_sure = null
	_at = 0
	if not visible:
		visible = true
		var slide: Tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		slide.tween_method(_put_aside, 620.0, 0.0, SLIDE_TIME)
	refresh(online, copied)


func _put_aside(far: float) -> void:
	_panel.offset_left = far - 960.0
	_panel.offset_right = far + 960.0


func refresh(online: Online, copied: bool) -> void:
	_online = online
	_copied = copied
	if online.host == null:
		return
	_fill()
	_wrong.text = online.status.replace("\n", " ") if online.failed else ""
	_new.visible = _wrong.text == ""
	_go_on(_at)


func _is_full() -> bool:
	return _online.host.people.size() >= Link.MOST_PEOPLE


func _fill() -> void:
	var lines: Array[FriendList.Line] = []
	for who: Friend in _online.phone.friends():
		var line := FriendList.Line.new(who)
		if who.room != null:
			line.words = "With you"
			line.dot = UiKit.GREEN
		elif _online.is_fetching(who):
			line.words = "Calling..."
			line.button = "Cancel"
			line.spins = true
		elif who.invited:
			line.words = "Invited"
			line.button = "Cancel"
			line.spins = true
		elif who.can_be_joined() and not _online.connected():
			line.button = "Join"
		elif who.is_on() and not _is_full():
			line.button = "Invite"
		if who == _sure:
			line.words = "Press again to remove"
		lines.append(line)
	_list.fill(lines)
	_none.visible = lines.is_empty()
	var making: bool = _online.phone.is_making()
	_copy.disabled = _online.phone.code == "" or _is_full()
	_code.disabled = _is_full()
	_making.visible = making
	_copy.text = "Making it" if making else "Copied" if _copied else "Copy my code"


# ---- what Enter presses ----

func _go_to(which: int) -> void:
	if which == _at:
		return
	if _sure != null:
		_sure = null
		_fill()
	UiKit.tick()
	_go_on(which)


func _go_on(which: int) -> void:
	var friends: int = _list.lines.size()
	_at = clampi(which, 0, friends + 1)
	_list.go_to(_at if _at < friends else -1)
	for pair: Array in [[_copy, friends], [_code, friends + 1]]:
		var on: bool = _at == pair[1]
		UiKit.tint(pair[0], Color.WHITE if on else BUTTON, UiKit.INK if on else Color.WHITE, 10)
	_copy.modulate.a = 0.5 if _copy.disabled and not _making.visible else 1.0
	_code.modulate.a = 0.5 if _code.disabled else 1.0
	name_keys()


func name_keys() -> void:
	if _online == null or _online.host == null:
		return
	# A key that is being clicked has to stay where it is, so only when something is different.
	var on_friend: bool = _at < _list.lines.size() and _list.lines[_at].who.room == null
	var now: Array = [Pad.on, on_friend, _online.connected(), Pad.back_name()]
	if now == _said:
		return
	_said = now
	for old: Node in _foot.get_children():
		_foot.remove_child(old)
		old.queue_free()
	var x: float = UiKit.hint(_foot, FOOT, INSIDE, Pad.back_name(), "Back", func() -> void: back_pressed.emit())
	# There is no room for both.
	if on_friend and not _online.connected():
		UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_X) if Pad.on else "X", "Remove", press_remove)
	elif _online.connected():
		UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_LEFT_SHOULDER) if Pad.on else "Q", "Close lobby", close_down)


func accept() -> void:
	var friends: int = _list.lines.size()
	if _at < friends:
		_list.press()
	elif _at == friends:
		copy()
	else:
		paste_code()


func steer(way: Vector2i) -> void:
	if way.y != 0:
		_go_to(clampi(_at + way.y, 0, _list.lines.size() + 1))


## Two presses take the chosen friend off the list.
func press_remove() -> void:
	var who: Friend = _list.chosen()
	if who == null or who.room != null:
		return
	if _sure == who:
		_sure = null
		friend_removed.emit(who)
		return
	_sure = who
	_fill()


func close_down() -> void:
	if _online.connected():
		close_pressed.emit()


func copy() -> void:
	if not _copy.disabled:
		copy_pressed.emit()


func paste_code() -> void:
	if not _code.disabled:
		code_pressed.emit()


func roll(way: int) -> void:
	_list.roll(way)
