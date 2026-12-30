class_name OnlinePage
extends Control
## Online: host a game, use a friend's code, copy your own, and your friends on the right.

signal host_chosen
signal pasted
signal copy_pressed
signal name_pressed
signal friend_pressed(who: Friend)
signal friend_removed(who: Friend)
signal back_chosen

enum Spot { HOST, PASTE, COPY, NAME, FRIENDS }

const FOOT: float = 996.0
const ROWS: int = 6
const PLATE := Color(0.031, 0.047, 0.086, 0.92)
const GREY := Color(1, 1, 1, 0.12)

var _at: Spot = Spot.HOST
var _tile: PictureBox
var _name: Button
var _help: Label
var _box: Panel
var _hint: Label
var _paste: Button
var _copy: Button
var _code: Label
var _code_title: Label
var _spinner: Spinner
var _list: FriendList
var _count: Label
var _none: Label
var _foot: Control
var _said: Array = []
## X was pressed on him once.
var _sure: Friend
var _online: Online


func build() -> void:
	UiKit.cover(self, MenuBoxes.BACK)
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Online", 101, Rect2(67, 40, 600, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(stage, "Your name", 40, Rect2(1260, 62, 280, 72), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_name = _button(stage, "", 42, Rect2(1563, 62, 290, 72), Spot.NAME, func() -> void: name_pressed.emit())
	_tile = PictureBox.new()
	stage.add_child(_tile)
	_tile.build("Host a game", "host", Rect2(77, 190, 1070, 420), 116, "Open a lobby, then invite friends.")
	_tile.show_from(0.06)
	_tile.pointed.connect(_point_at.bind(Spot.HOST))
	_tile.pressed.connect(func() -> void: host_chosen.emit())
	_build_codes(stage)
	UiKit.round_off(UiKit.plate(stage, Rect2(1190, 180, 663, 790), PLATE, 0.0), 14)
	UiKit.placed(stage, "Friends", 50, Rect2(1218, 192, 340, 70), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_count = UiKit.placed(stage, "", 30, Rect2(1525, 196, 300, 62), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_list = FriendList.new()
	stage.add_child(_list)
	_list.build(Rect2(1190, 270, 663, ROWS * FriendList.HIGH + 40), ROWS)
	_list.pointed.connect(_point_at_friend)
	_list.pressed.connect(func(who: Friend) -> void: friend_pressed.emit(who))
	_none = UiKit.paragraph(stage, "Nobody here yet.\nPlay with a friend once, and after that you invite them from here.", 34, Rect2(1230, 400, 583, 160), UiKit.SOFT)
	UiKit.placed(stage, "Whoever you play with once is saved here.", 28, Rect2(1218, 908, 607, 44), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.plate(stage, Rect2(-2000, FOOT, 6000, 400), Color(0.03, 0.045, 0.08, 0.94), 0.0)
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_foot)
	_show(true)


func _build_codes(stage: Control) -> void:
	UiKit.round_off(UiKit.plate(stage, Rect2(67, 646, 1090, 324), PLATE, 0.0), 14)
	_help = UiKit.placed(stage, "", 34, Rect2(101, 658, 1022, 50), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_box = UiKit.round_off(UiKit.plate(stage, Rect2(101, 712, 806, 88), Color(0.04, 0.06, 0.10, 0.88), 0.0), 10)
	_hint = UiKit.placed(stage, "Paste their code here", 40, Rect2(131, 712, 746, 88), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	var whole: Button = UiKit.clear_button(stage, "Paste their code", Rect2(101, 712, 806, 88))
	whole.mouse_entered.connect(_point_at.bind(Spot.PASTE))
	whole.pressed.connect(func() -> void: pasted.emit())
	_paste = _button(stage, "Paste", 44, Rect2(925, 712, 198, 88), Spot.PASTE, func() -> void: pasted.emit())
	UiKit.plate(stage, Rect2(101, 824, 1022, 2), Color(1, 1, 1, 0.12), 0.0)
	_code_title = UiKit.placed(stage, "Your code", 28, Rect2(101, 838, 1022, 40), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_code = UiKit.placed(stage, "", 40, Rect2(101, 880, 800, 64), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_spinner = Spinner.put(stage, Vector2(124, 912), 44)
	_copy = _button(stage, "Copy", 40, Rect2(925, 872, 198, 76), Spot.COPY, func() -> void: copy_pressed.emit())


func _button(stage: Control, words: String, letters: int, box: Rect2, spot: Spot, press: Callable) -> Button:
	var made: Button = UiKit.pill(stage, words, letters, box, GREY, Color.WHITE, 10)
	made.mouse_entered.connect(_point_at.bind(spot))
	made.pressed.connect(press)
	return made


func open() -> void:
	_think_again()
	_point_at(Spot.HOST)


func refresh(online: Online, player_name: String, copied: bool) -> void:
	_online = online
	_name.text = player_name if player_name != GameSettings.NO_NAME else "Pick one"
	var wrong: bool = online.failed and online.status != ""
	_help.text = online.status if wrong else "First time with a friend? Paste their code, or send them yours."
	_help.modulate = Color(1.0, 0.62, 0.55) if wrong else Color.WHITE
	UiKit.shrink(_help, 1022, 34)
	var phone: Phone = online.phone
	var making: bool = phone.is_making() or not phone.on
	_spinner.visible = making
	_code.position.x = 164.0 if making else 101.0
	_code.text = "Making your code..." if making else phone.code if phone.code != "" else "No network. Is this PC online?"
	UiKit.shrink(_code, 800, 40)
	_code_title.text = "Your code" if making or phone.is_open or phone.code == "" else "Your code. Your router is closed, so friends may have to send you theirs."
	_copy.disabled = phone.code == ""
	_copy.modulate.a = 0.35 if _copy.disabled else 1.0
	_copy.text = "Copied" if copied and not _copy.disabled else "Copy"
	var lines: Array[FriendList.Line] = []
	var here: int = 0
	for who: Friend in phone.friends():
		here += int(who.is_on())
		var words: String = ""
		if who.can_be_joined():
			words = "Join"
		elif who.is_on() and who.doing != Friend.Doing.GUEST and who.doing != Friend.Doing.HOSTING and who.doing != Friend.Doing.LOBBY:
			words = "Invite"
		var line := FriendList.Line.new(who, words, words == "Join")
		if who == _sure:
			line.words = "Press again to remove"
		lines.append(line)
	_list.fill(lines)
	_count.text = "%d online" % here if not lines.is_empty() else ""
	_none.visible = lines.is_empty()
	if _at == Spot.FRIENDS and lines.is_empty():
		_at = Spot.HOST
	_show(true)


func _point_at(spot: Spot) -> void:
	if spot == _at:
		return
	_at = spot
	_think_again()
	UiKit.tick()
	_show()


func _point_at_friend(row: int) -> void:
	if _at == Spot.FRIENDS and _list.at == row:
		return
	_at = Spot.FRIENDS
	_think_again()
	_list.go_to(row)
	UiKit.tick()
	_show()


## He is not taken off the list after all.
func _think_again() -> void:
	for line: FriendList.Line in _list.lines:
		if line.who == _sure:
			line.words = line.who.words()
	_sure = null
	_list.go_to(_list.at)


func _show(at_once: bool = false) -> void:
	if _at != Spot.FRIENDS and _list.at != -1:
		_list.go_to(-1)
	_tile.light(_at == Spot.HOST, at_once)
	for pair: Array in [[_name, Spot.NAME], [_paste, Spot.PASTE], [_copy, Spot.COPY]]:
		var on: bool = _at == pair[1]
		UiKit.tint(pair[0], Color.WHITE if on else GREY, UiKit.INK if on else Color.WHITE, 10)
	var line: StyleBoxFlat = _box.get_theme_stylebox("panel") as StyleBoxFlat
	line.set_border_width_all(4)
	line.border_color = Color.WHITE if _at == Spot.PASTE else Color(1, 1, 1, 0.3)
	name_keys()


func name_keys() -> void:
	var now: Array = [Pad.on, _at == Spot.FRIENDS, Pad.back_name()]
	if now == _said:
		return
	_said = now
	for old: Node in _foot.get_children():
		_foot.remove_child(old)
		old.queue_free()
	var x: float = UiKit.hint(_foot, FOOT, 70.0, Pad.name_of(Pad.ACCEPT) if Pad.on else "Enter", "Select", accept)
	if _at == Spot.FRIENDS:
		x = UiKit.hint(_foot, FOOT, x, Pad.name_of(JOY_BUTTON_X) if Pad.on else "X", "Remove from the list", press_square)
	UiKit.hint(_foot, FOOT, x, Pad.back_name(), "Back", func() -> void: back_chosen.emit())


## Two presses take the chosen friend off the list.
func press_square() -> void:
	var who: Friend = _list.chosen()
	if _at != Spot.FRIENDS or who == null:
		return
	if _sure == who:
		_sure = null
		friend_removed.emit(who)
		return
	_sure = who
	_list.lines[_list.at].words = "Press again to remove"
	_list.go_to(_list.at)


func roll(way: int) -> void:
	_list.roll(way)


func steer(way: Vector2i) -> void:
	if _at == Spot.FRIENDS:
		if way.y != 0:
			if way.y < 0 and _list.at <= 0:
				_point_at(Spot.NAME)
			elif _list.at + way.y < _list.lines.size():
				_point_at_friend(_list.at + way.y)
		elif way.x < 0:
			_point_at(Spot.HOST)
		return
	if way.y != 0:
		var down: Array[Spot] = [Spot.NAME, Spot.HOST, Spot.PASTE, Spot.COPY]
		if way.y > 0 and _at == Spot.NAME and not _list.lines.is_empty():
			_point_at_friend(0)
			return
		_point_at(down[clampi(down.find(_at) + way.y, 0, down.size() - 1)])
	elif way.x > 0 and _at != Spot.NAME and not _list.lines.is_empty():
		_point_at_friend(0)
	elif way.x < 0 and _at == Spot.NAME:
		_point_at(Spot.HOST)


func accept() -> void:
	match _at:
		Spot.HOST:
			host_chosen.emit()
		Spot.PASTE:
			pasted.emit()
		Spot.COPY:
			if not _copy.disabled:
				copy_pressed.emit()
		Spot.NAME:
			name_pressed.emit()
		Spot.FRIENDS:
			_list.press()
