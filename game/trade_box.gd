class_name TradeBox
extends Control
## Your pro wants to go somewhere else: name up to three teams.

signal clicked
signal asked(teams: Array[int])

const WIDE: float = 1000.0
const TALL: float = 640.0
const ROW: float = 82.0
const GREY := Color(1, 1, 1, 0.12)
## The two buttons come after the teams.
const ASK: int = ProCareer.MOST_WISHES
const LEAVE: int = ASK + 1

var _picks: Array[int] = []
var _own: int = 0
var _line: int = 0
var _plates: Array[Panel] = []
var _names: Array[Label] = []
var _values: Array[Label] = []
var _crests: Array[TextureRect] = []
var _arrows: Array[Label] = []
var _buttons: Array[Button] = []


func build() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.cover(self, Color(UiKit.NIGHT, 0.82))
	var stage: Control = UiKit.stage(self)
	var at := Vector2(960.0 - WIDE * 0.5, 540.0 - TALL * 0.5)
	UiKit.round_off(UiKit.plate(stage, Rect2(at, Vector2(WIDE, TALL)), Color8(16, 23, 38), 0.0), 14)
	UiKit.placed(stage, "Ask for a trade", 70, Rect2(at + Vector2(50, 24), Vector2(WIDE - 100, 84)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	var help: Label = UiKit.placed(stage, "Name up to three teams. The better you're playing, the likelier one says yes. You hear back in a few games, and the coach and the fans won't like it.",
		32, Rect2(at + Vector2(50, 108), Vector2(WIDE - 100, 90)), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# It grew to fit one long line before it could wrap.
	help.custom_minimum_size = Vector2.ZERO
	help.set_deferred("size", Vector2(WIDE - 100, 90))
	for i: int in ProCareer.MOST_WISHES:
		var y: float = at.y + 224 + i * ROW
		_plates.append(UiKit.round_off(UiKit.plate(stage, Rect2(at.x + 40, y, WIDE - 80, ROW - 8), Color.WHITE, 0.0), 8))
		_names.append(UiKit.placed(stage, ["First choice", "Second choice", "Third choice"][i], 38, Rect2(at.x + 66, y, 320, ROW - 8), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
		_crests.append(UiKit.picture(stage, null, Rect2(at.x + 400, y + 5, ROW - 18, ROW - 18)))
		_values.append(UiKit.placed(stage, "", 38, Rect2(at.x + 530, y, 350, ROW - 8), Color.WHITE, UiKit.HEAVY))
		var hover: Button = UiKit.clear_button(stage, "", Rect2(at.x + 40, y, WIDE - 80, ROW - 8))
		hover.mouse_entered.connect(_go_to.bind(i))
		hover.pressed.connect(func() -> void:
			_go_to(i)
			accept())
		for way: int in [-1, 1]:
			var box := Rect2(at.x + (470 if way < 0 else 880), y, 60, ROW - 8)
			_arrows.append(UiKit.placed(stage, "\u2039" if way < 0 else "\u203a", 40, box, Color.WHITE, UiKit.HEAVY))
			UiKit.clear_button(stage, "Another team", box).pressed.connect(func() -> void:
				_go_to(i)
				_turn(way))
	for i: int in 2:
		var button: Button = UiKit.pill(stage, ["Ask", "Never mind"][i], 42, Rect2(at.x + 50 + i * 276, at.y + TALL - 120, 260, 80), GREY, Color.WHITE, 8)
		button.mouse_entered.connect(_go_to.bind(ASK + i))
		button.pressed.connect(func() -> void:
			_go_to(ASK + i)
			accept())
		_buttons.append(button)


func open(own: int) -> void:
	_own = own
	_picks = [League.next(own, 1), -1, -1]
	_line = 0
	visible = true
	refresh()


func refresh() -> void:
	for i: int in _picks.size():
		var here: bool = i == _line
		_plates[i].visible = here
		_values[i].text = "Nobody else" if _picks[i] < 0 else League.club(_picks[i]).nickname
		_crests[i].texture = null if _picks[i] < 0 else League.club(_picks[i]).crest
		for label: Label in [_names[i], _values[i], _arrows[i * 2], _arrows[i * 2 + 1]] as Array[Label]:
			label.add_theme_color_override("font_color", UiKit.INK if here else Color.WHITE)
	for i: int in _buttons.size():
		var on: bool = _line == ASK + i
		UiKit.tint(_buttons[i], Color.WHITE if on else GREY, UiKit.INK if on else Color.WHITE, 8)


func _go_to(to: int) -> void:
	if to != _line:
		_line = to
		UiKit.tick()
		refresh()


## Not his own team, and no team twice. The second and the third may be nobody.
func _turn(way: int) -> void:
	for i: int in League.SIZES[0] + 1:
		_picks[_line] = wrapi(_picks[_line] + way, 0 if _line == 0 else -1, League.SIZES[0])
		if _picks[_line] < 0 or _picks[_line] != _own and _picks.count(_picks[_line]) == 1:
			break
	UiKit.tick()
	refresh()


func steer(way: Vector2i) -> void:
	if way.y != 0:
		_go_to(ASK - 1 if _line >= ASK and way.y < 0 else mini(_line + way.y, ASK) if _line < ASK and _line + way.y >= 0 else _line)
	elif _line < ASK:
		_turn(way.x)
	else:
		_go_to(LEAVE if _line == ASK else ASK)


func accept() -> void:
	clicked.emit()
	if _line < ASK:
		_turn(1)
		return
	visible = false
	if _line == ASK:
		var teams: Array[int] = []
		teams.assign(_picks.filter(func(which: int) -> bool: return which >= 0))
		asked.emit(teams)


## True if it was open.
func cancel() -> bool:
	var was: bool = visible
	visible = false
	return was
