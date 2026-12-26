class_name PauseList
extends Control
## The pause: a list over the frozen game, and the score in the corner.

signal chosen(which: Item)

enum Item { RESUME, NEW_GAME, SETTINGS, CONTROLS, MAIN_MENU }

const WORDS: Array[String] = ["Resume", "New game", "Settings", "Controls", "Main menu"]
const LEFT: float = 101.0
const TOP: float = 252.0
const ROW: float = 125.0
const PERIODS: Dictionary[String, String] = {"1ST": "1st period", "2ND": "2nd period", "3RD": "3rd period", "OT": "Overtime", "SO": "Shootout"}

var _at: Item = Item.RESUME
var _names: Array[Label] = []
var _buttons: Array[Button] = []
var _score: Label
var _time: Label
var _friend: Label
var _opened_at: int = 0


func build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fade(self, Rect2(), Vector2.RIGHT, Vector2(0.24, 0), Color(UiKit.NIGHT, 0.95), Color(UiKit.NIGHT, 0.28), Vector2(0.64, 0))
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Paused", 101, Rect2(LEFT, 77, 1000, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in WORDS.size():
		var name: Label = UiKit.placed(stage, WORDS[i], 89, Rect2(LEFT, 0, 640, ROW), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
		name.pivot_offset = Vector2(0, ROW * 0.5)
		_names.append(name)
		var button: Button = UiKit.clear_button(stage, WORDS[i], Rect2(LEFT - 20, 0, 680, ROW))
		button.mouse_entered.connect(func() -> void:
			if Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC:
				_go_to(i))
		button.pressed.connect(func() -> void: chosen.emit(i as Item))
		_buttons.append(button)
	_score = UiKit.placed(stage, "", 168, Rect2(1019, 780, 800, 170), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	_time = UiKit.placed(stage, "", 46, Rect2(819, 950, 1000, 60), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_friend = UiKit.placed(stage, "", 46, Rect2(819, 720, 1000, 60), Color.WHITE, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)


## Practice has no score, and only a game on your own can be started again.
func open(sim: MatchSim, alone: bool) -> void:
	_opened_at = Time.get_ticks_msec()
	var y: float = TOP
	for i: int in WORDS.size():
		var here: bool = alone or i != Item.NEW_GAME
		_names[i].visible = here
		_buttons[i].visible = here
		if here:
			_names[i].position.y = y
			_buttons[i].position.y = y
			y += ROW
	var counts: bool = sim != null and sim.config.periods > 0
	_score.text = "%d \u2013 %d" % [sim.score[0], sim.score[1]] if counts else ""
	_time.text = "%s, %s left" % [PERIODS.get(Hud.period_name(sim), Hud.period_name(sim)), Hud.clock_text(sim)] if counts else ""
	_go_to(Item.RESUME)


## The friend's name and what he is doing, or nothing.
func show_friend(words: String) -> void:
	_friend.text = words


func _go_to(which: int) -> void:
	_at = which as Item
	for i: int in _names.size():
		_names[i].modulate.a = 1.0 if i == _at else 0.55
		_names[i].scale = Vector2.ONE * (1.06 if i == _at else 1.0)


func steer(way: Vector2i) -> void:
	if way.y == 0:
		return
	var to: int = _at
	while true:
		to = posmod(to + way.y, WORDS.size())
		if _names[to].visible:
			break
	_go_to(to)


func accept() -> void:
	chosen.emit(_at)
