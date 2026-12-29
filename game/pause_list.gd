class_name PauseList
extends Control
## The pause: the two teams face to face with the score, and the list between them.

signal chosen(which: Item)

enum Item { RESUME, REPLAY, NEW_GAME, SETTINGS, CONTROLS, MAIN_MENU }

const WORDS: Array[String] = ["Resume", "Instant replay", "New game", "Settings", "Controls", "Main menu"]
const TOP: float = 343.0
const ROW: float = 120.0
const LOWEST: float = 1010.0
const PERIODS: Dictionary[String, String] = {"1ST": "1st period", "2ND": "2nd period", "3RD": "3rd period", "OT": "Overtime", "SO": "Shootout"}
const DIM := Color(1, 1, 1, 0.6)

var _at: Item = Item.RESUME
var _buttons: Array[Button] = []
var _scene: FaceToFace
var _score: Array[int] = []
var _time: Label
var _friend: Label
var _opened_at: int = 0


func build(men: MenuMen) -> void:
	_scene = FaceToFace.new()
	add_child(_scene)
	var stage: Control = _scene.build(men)
	UiKit.placed(stage, "Paused", 144, Rect2(560, 62, 800, 150), Color.WHITE, UiKit.HEAVY)
	_time = UiKit.placed(stage, "", 42, Rect2(560, 216, 800, 52), UiKit.SOFT)
	_friend = UiKit.placed(stage, "", 38, Rect2(260, 268, 1400, 48), Color.WHITE)
	for i: int in WORDS.size():
		var button: Button = UiKit.pill(stage, WORDS[i], 86, Rect2(600, 0, 720, ROW), Color.WHITE, UiKit.INK, 0)
		button.mouse_entered.connect(func() -> void:
			if Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC and i != _at:
				UiKit.tick()
				_go_to(i))
		button.pressed.connect(func() -> void: chosen.emit(i as Item))
		_buttons.append(button)


## Practice has no score, and only a single game on your own can be started again.
func set_game(sim: MatchSim, can_restart: bool, can_replay: bool = false) -> void:
	var y: float = TOP
	var row: float = minf(ROW, (LOWEST - TOP) / (WORDS.size() - int(not can_restart) - int(not can_replay)))
	for i: int in WORDS.size():
		_buttons[i].visible = (can_restart or i != Item.NEW_GAME) and (can_replay or i != Item.REPLAY)
		if _buttons[i].visible:
			_buttons[i].position.y = y
			_buttons[i].size.y = row
			y += row
	var counts: bool = sim != null and sim.config.periods > 0
	_score.clear()
	if counts:
		_score.assign(sim.score)
	_time.text = "%s, %s left" % [PERIODS.get(Hud.period_name(sim), Hud.period_name(sim)), Hud.clock_text(sim)] if counts else ""
	_at = Item.RESUME


## Also when he comes back from the settings, on the line he left.
func open() -> void:
	_opened_at = Time.get_ticks_msec()
	_scene.open(_score)
	_go_to(_at)


func close() -> void:
	_scene.close()


## Everybody else in the game and what they are doing, or nothing.
func show_friend(words: String) -> void:
	_friend.text = words


func _go_to(which: int) -> void:
	_at = which as Item
	for i: int in _buttons.size():
		UiKit.tint(_buttons[i], Color.WHITE if i == _at else Color(1, 1, 1, 0), UiKit.INK if i == _at else DIM)


func steer(way: Vector2i) -> void:
	if way.y == 0:
		return
	var to: int = _at
	while true:
		to = posmod(to + way.y, WORDS.size())
		if _buttons[to].visible:
			break
	UiKit.tick()
	_go_to(to)


func accept() -> void:
	chosen.emit(_at)
