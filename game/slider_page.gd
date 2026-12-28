class_name SliderPage
extends MenuList
## All the gameplay sliders on one screen, 0 to 100, in two columns with the presets
## on top. Drag a bar, or go up and down to one and turn it left and right.

signal changed

const COLUMNS: int = 2
const COLUMN: float = 830.0
const COLUMN_GAP: float = 58.0
const FIRST: float = 306.0
const LINE: float = 62.0
const STYLE_AT: float = 204.0
const NAME_WIDE: float = 330.0
const BAR_AT: float = 340.0
const BAR_WIDE: float = 380.0
const BAR_TALL: float = 14.0
const NUMBER_WIDE: float = 90.0
const LOW: float = 938.0

var _settings: GameSettings
var _sliders: Array[RuleSlider] = []
var _style: Label
var _photo: TextureRect
var _plates: Array[Panel] = []
var _bars: Array[Panel] = []
var _knobs: Array[Panel] = []
## Which one the mouse is dragging, or -1.
var _dragging: int = -1


func build_for(settings: GameSettings) -> void:
	_settings = settings
	_sliders = GameSettings.sliders().all.duplicate()
	var referee := RuleSlider.new()
	referee.words = "Penalties"
	referee.help = "How much the referee calls."
	referee.picture = "penalties"
	referee.stops = true
	_sliders.append(referee)
	UiKit.cover(self, Color8(11, 15, 23))
	_photo = UiKit.backdrop(self)
	_photo.modulate = Color(0.55, 0.55, 0.55)
	UiKit.fade(self, Rect2(), Vector2.DOWN, Vector2.ZERO, Color(UiKit.NIGHT, 0.80), Color(UiKit.NIGHT, 0.88))
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Sliders", 101, Rect2(LEFT, 77, 700, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(stage, "50 is the normal game", 36, Rect2(LEFT + COLUMN + COLUMN_GAP, STYLE_AT, COLUMN, LINE), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_names.append(UiKit.placed(stage, "Style", 52, Rect2(LEFT, STYLE_AT, NAME_WIDE, LINE), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
	_values.append(UiKit.placed(stage, "", 52, Rect2(LEFT + BAR_AT + 60, STYLE_AT, BAR_WIDE - 120, LINE), Color.WHITE, UiKit.HEAVY))
	_plates.append(null)
	_bars.append(null)
	_knobs.append(null)
	var whole: Button = UiKit.clear_button(stage, "Style", Rect2(LEFT - 20, STYLE_AT, COLUMN + 40, LINE))
	whole.mouse_entered.connect(_hover.bind(0))
	whole.pressed.connect(func() -> void:
		_go_to(0)
		steer(Vector2i.RIGHT))
	for way: int in [-1, 1]:
		var box := Rect2(LEFT + BAR_AT + (0.0 if way < 0 else BAR_WIDE - 60.0), STYLE_AT, 60, LINE)
		UiKit.placed(stage, "\u2039" if way < 0 else "\u203a", 60, box, Color.WHITE, UiKit.HEAVY)
		UiKit.clear_button(stage, "Back" if way < 0 else "Forward", box).pressed.connect(func() -> void:
			_go_to(0)
			steer(Vector2i(way, 0)))
	var tall: int = ceili(_sliders.size() / float(COLUMNS))
	for i: int in _sliders.size():
		var at := Vector2(LEFT + (i / tall) * (COLUMN + COLUMN_GAP), FIRST + (i % tall) * LINE)
		_plates.append(UiKit.plate(stage, Rect2(at - Vector2(20, 0), Vector2(COLUMN + 40, LINE)), Color(1, 1, 1, 0.09), 0.0))
		_names.append(UiKit.placed(stage, _sliders[i].words, 42, Rect2(at, Vector2(NAME_WIDE, LINE)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
		var low := Vector2(at.x + BAR_AT, at.y + (LINE - BAR_TALL) * 0.5)
		UiKit.plate(stage, Rect2(low, Vector2(BAR_WIDE, BAR_TALL)), Color(1, 1, 1, 0.18), 0.0)
		_bars.append(UiKit.plate(stage, Rect2(low, Vector2(BAR_WIDE, BAR_TALL)), UiKit.ICE, 0.0))
		# Where normal is.
		UiKit.plate(stage, Rect2(low + Vector2(BAR_WIDE * 0.5 - 1.5, -7), Vector2(3, BAR_TALL + 14)), Color(1, 1, 1, 0.45), 0.0)
		_knobs.append(UiKit.plate(stage, Rect2(low + Vector2(0, -9), Vector2(14, BAR_TALL + 18)), Color.WHITE, 0.0))
		_values.append(UiKit.placed(stage, "", 42, Rect2(at.x + COLUMN - NUMBER_WIDE, at.y, NUMBER_WIDE, LINE), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT))
		var button: Button = UiKit.clear_button(stage, _sliders[i].words, Rect2(at - Vector2(20, 0), Vector2(COLUMN + 40, LINE)))
		button.mouse_entered.connect(_hover.bind(i + 1))
		button.gui_input.connect(_drag.bind(i))
	_last = UiKit.placed(stage, "Back", 84, Rect2(LEFT, LOW, 300, 96), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_last.pivot_offset = Vector2(0, 48)
	var back: Button = UiKit.clear_button(stage, "Back", Rect2(LEFT - 20, LOW, 340, 96))
	back.mouse_entered.connect(_hover.bind(_sliders.size() + 1))
	back.pressed.connect(func() -> void:
		_go_to(_sliders.size() + 1)
		accept())
	_help = UiKit.placed(stage, "", 46, Rect2(500, LOW + 18, 1319, 60), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)


func open(p_line: int) -> void:
	line = p_line
	_dragging = -1
	_opened_at = Time.get_ticks_msec()
	_show_picture()
	refresh()


func close() -> void:
	_photo.texture = null


func refresh() -> void:
	if _settings == null:
		return
	_values[0].text = GameSettings.style_name(_settings.rules())
	for i: int in _sliders.size():
		var at: int = _value(i)
		_values[i + 1].text = _sliders[i].shown(at)
		var part: float = at / float(RuleSlider.MOST)
		_bars[i + 1].size.x = BAR_WIDE * part
		_knobs[i + 1].position.x = _bars[i + 1].position.x + BAR_WIDE * part - 7.0
		_plates[i + 1].visible = line == i + 1
	for i: int in _names.size():
		_names[i].modulate = Color.WHITE if i == line else RESTING
		_values[i].modulate = _names[i].modulate
	var last: bool = line > _sliders.size()
	_last.modulate = Color.WHITE if last else RESTING
	_last.scale = Vector2.ONE * (1.08 if last else 1.0)
	_help.text = "" if last else "Sim is closest to real hockey. Arcade is faster and wilder." if line == 0 else _sliders[line - 1].help


func _value(which: int) -> int:
	return _settings.refs if which == _sliders.size() - 1 else _settings.picks[which]


func _set_value(which: int, to: int) -> void:
	if clampi(to, 0, RuleSlider.MOST) == _value(which):
		return
	if which == _sliders.size() - 1:
		_settings.set_refs(to)
	else:
		_settings.set_slider(which, to)
	UiKit.tick()
	changed.emit()


func _hover(to: int) -> void:
	if _dragging < 0:
		super(to)


func _go_to(to: int) -> void:
	if to == line:
		return
	line = to
	UiKit.tick()
	_show_picture()
	refresh()


func _show_picture() -> void:
	var name: String = "style" if line == 0 or line > _sliders.size() else _sliders[line - 1].picture
	_photo.texture = load(PICTURES + name + ".jpg") as Texture2D


## The mouse on a bar. The button covers the whole line, so it is easy to grab.
func _drag(event: InputEvent, which: int) -> void:
	var click := event as InputEventMouseButton
	var moved := event as InputEventMouseMotion
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_dragging = which if click.pressed and click.position.x >= 20.0 + BAR_AT - 20.0 else -1
		_go_to(which + 1)
	if _dragging == which and (click != null or moved != null):
		var x: float = (event as InputEventMouse).position.x - 20.0 - BAR_AT
		_set_value(which, roundi(x / BAR_WIDE * RuleSlider.MOST / GameSettings.STEP) * GameSettings.STEP)


func steer(way: Vector2i) -> void:
	if way.y != 0:
		_go_to(posmod(line + way.y, _sliders.size() + 2))
	elif line == 0:
		UiKit.tick()
		_settings.next_style(way.x)
		changed.emit()
	elif line <= _sliders.size():
		_set_value(line - 1, _value(line - 1) + way.x * GameSettings.STEP)


func accept() -> void:
	if line == 0:
		steer(Vector2i.RIGHT)
	elif line > _sliders.size():
		clicked.emit()
		finished.emit()
