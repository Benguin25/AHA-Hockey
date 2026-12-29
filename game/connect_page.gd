class_name ConnectPage
extends Control
## On the way into a friend's game: something turns while we wait, and if his router keeps us
## out, this is where he gets our code instead.

signal copy_pressed
signal try_pressed
signal back_pressed

const BOX := Rect2(360, 200, 1200, 640)
const GREY := Color(1, 1, 1, 0.12)

var _title: Label
var _words: Label
var _code_box: Panel
var _code: Label
var _copy: Button
var _spinner: Spinner
var _waits: Label
var _try: Button
var _back: Button
var _ring: ButtonRing
var _way: int = -1


func build() -> void:
	UiKit.cover(self, Color8(11, 15, 23))
	UiKit.backdrop(self).texture = load(PictureBox.PICTURES + "join.jpg") as Texture2D
	UiKit.cover(self, Color(UiKit.NIGHT, 0.72))
	var stage: Control = UiKit.stage(self)
	UiKit.round_off(UiKit.plate(stage, BOX, Color(0.031, 0.047, 0.086, 0.97), 0.0), 14)
	_title = UiKit.placed(stage, "", 78, Rect2(424, 236, 1072, 100), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_words = UiKit.placed(stage, "", 38, Rect2(424, 344, 1072, 150), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_code_box = UiKit.round_off(UiKit.plate(stage, Rect2(424, 500, 836, 96), Color(0.04, 0.06, 0.10, 0.88), 0.0), 10)
	var line: StyleBoxFlat = _code_box.get_theme_stylebox("panel") as StyleBoxFlat
	line.set_border_width_all(4)
	line.border_color = Color.WHITE
	_code = UiKit.placed(stage, "", 40, Rect2(450, 500, 784, 96), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_copy = UiKit.pill(stage, "Copy", 48, Rect2(1276, 500, 220, 96), Color.WHITE, UiKit.INK, 10)
	_spinner = Spinner.put(stage, Vector2(454, 654), 60)
	_waits = UiKit.placed(stage, "", 38, Rect2(510, 614, 986, 80), Color.WHITE, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_try = UiKit.pill(stage, "Try now", 40, Rect2(424, 736, 220, 72), Color.WHITE, UiKit.INK, 10)
	_back = UiKit.pill(stage, "Cancel", 40, Rect2(424, 736, 240, 72), GREY, Color.WHITE, 10)
	_ring = ButtonRing.new(stage)
	for button: Button in [_copy, _try, _back]:
		_ring.add(button, 10)
	_copy.pressed.connect(func() -> void: copy_pressed.emit())
	_try.pressed.connect(func() -> void: try_pressed.emit())
	_back.pressed.connect(func() -> void: back_pressed.emit())


func refresh(online: Online, copied: bool) -> void:
	var who: String = "your friend"
	if online.target != null and online.target.name != "":
		who = Menu.plain(online.target.name)
	var other: bool = online.way == Online.Way.OTHER_WAY
	var phone: Phone = online.phone
	_code_box.visible = other
	_code.visible = other
	_copy.visible = other
	_spinner.visible = online.way != Online.Way.NONE
	_waits.visible = _spinner.visible
	# The biggest thing on the page, as long as there is no code to copy.
	var across: float = 60.0 if other else 130.0
	_spinner.size = Vector2.ONE * across
	_spinner.position = Vector2(424, 624 if other else 516)
	_waits.position = Vector2(510 if other else 590, 614 if other else 541)
	_waits.add_theme_font_size_override("font_size", 38 if other else 56)
	_try.visible = online.returning()
	_back.text = "Stop trying" if online.returning() else "Cancel" if online.way != Online.Way.NONE else "Back"
	_back.position.x = 664.0 if _try.visible else 424.0
	_words.text = online.status
	match online.way:
		Online.Way.CALLING:
			_title.text = "Connecting"
			_words.text = "Finding a way to %s's game. This can take a few seconds." % who
			_waits.text = "Calling %s..." % who
		Online.Way.OTHER_WAY:
			_title.text = "Let's try it the other way"
			_words.text = "You could not get through to %s, so that game has to call yours.\nSend your code. Once it is pasted over there, you are in." % who
			if not phone.is_open and not phone.is_making():
				_words.text = "You could not get through to %s. Check that the game is open there.\nYour router is closed too. If both are, it only works in one house or with Tailscale." % who
			_code.text = phone.code if phone.code != "" else "Making your code..."
			UiKit.shrink(_code, 784, 40)
			_copy.text = "Copied" if copied else "Copy"
			_copy.disabled = phone.code == ""
			_copy.modulate.a = 0.35 if _copy.disabled else 1.0
			_waits.text = "Waiting for %s. You go in by yourself." % who
		Online.Way.ASKING:
			_title.text = "Asking %s" % who
			_waits.text = "Waiting for an answer..."
		Online.Way.ENTERING:
			_title.text = "Found it"
			_words.text = "You are connected to %s." % who
			_waits.text = "Going into the lobby..."
		Online.Way.RETURNING:
			_title.text = "Getting you back in"
			_waits.text = "Trying again and again..."
		_:
			_title.text = "Not connected"
	UiKit.shrink(_title, 1072, 78)
	if _way != online.way:
		_way = online.way
		open()
	else:
		_ring.refresh(_first())


func _first() -> Button:
	return _copy if _copy.visible and not _copy.disabled else _try if _try.visible else _back


func open() -> void:
	_ring.open(_first())


func steer(way: Vector2i) -> void:
	_ring.steer(way)


func accept() -> void:
	_ring.accept()
