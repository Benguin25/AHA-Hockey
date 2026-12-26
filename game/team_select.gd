class_name TeamSelect
extends Control
## Pick your team and the one you play. A man from each stands face to face, and
## each side has a column of crests to cycle up and down. The home team is on the left.

signal changed
signal clicked
signal finished

const PICTURES := "res://assets/menu/"
const SLIDE: float = 108.0
const SLIDE_TIME: float = 0.19
const WHEEL_GAP_MSEC: int = 110
const PLATE := Color(0.03, 0.05, 0.08, 0.75)
const INK := Color8(10, 13, 20)


## One side of the screen.
class Half:
	extends RefCounted
	var photo: TextureRect
	var tag: Label
	var city: Label
	var name: Label
	var column: Control
	var crests: Array[TextureRect] = []
	var arrows: Array[Button] = []
	var slide: Tween


var settings: GameSettings
## Who is being picked: 0 your team, 1 the other one.
var who: int = 0
var _halves: Array[Half] = []
var _ask: Label
var _turned_at: int = 0
## Pictures stay in memory while this screen is open.
var _kept: Dictionary[String, Texture2D] = {}


func build(p_settings: GameSettings) -> void:
	settings = p_settings
	UiKit.cover(self, Color8(11, 14, 21))
	# The right half lies underneath, and the left one fades out over it.
	for left: bool in [false, true]:
		var half := Half.new()
		half.photo = UiKit.backdrop(self)
		if left:
			var fade := ShaderMaterial.new()
			fade.shader = load("res://game/shaders/left_half.gdshader") as Shader
			half.photo.material = fade
			_halves.push_front(half)
		else:
			_halves.append(half)
	UiKit.fade(self, Rect2(), Vector2.DOWN, Vector2(0, 0.78), Color(0.012, 0.024, 0.055, 0.0), Color(0.012, 0.024, 0.055, 0.85))
	var stage: Control = UiKit.stage(self)
	for i: int in 2:
		var side: Button = UiKit.clear_button(stage, "Left team" if i == 0 else "Right team", Rect2(i * 960, 0, 960, 912))
		side.mouse_entered.connect(func() -> void: _look_at(_sider(i)))
		side.pressed.connect(func() -> void: _look_at(_sider(i)))
	for i: int in 2:
		_build_half(stage, i)
	_ask = UiKit.placed(stage, "", 62, Rect2(660, 41, 600, 70), Color.WHITE, UiKit.HEAVY)
	UiKit.placed(stage, "VS", 91, Rect2(860, 480, 200, 100), Color.WHITE, UiKit.HEAVY)
	var swap: Button = UiKit.pill(stage, "Swap sides", 41, Rect2(67, 955, 232, 67), Color(0.16, 0.19, 0.24, 0.92), Color.WHITE)
	swap.pressed.connect(func() -> void:
		settings.away = not settings.away
		_tell())
	var next: Button = UiKit.pill(stage, "Next", 67, Rect2(1641, 938, 212, 101), Color.WHITE, INK, 0)
	next.pressed.connect(func() -> void: finished.emit())


func _build_half(stage: Control, i: int) -> void:
	var half: Half = _halves[i]
	half.tag = UiKit.placed(stage, "", 38, Rect2(67, 48, 0, 55), Color.WHITE)
	half.city = UiKit.placed(stage, "", 43, Rect2(67, 105, 786, 52), UiKit.SOFT, UiKit.BOLD, _align(i))
	half.name = UiKit.placed(stage, "", 125, Rect2(67, 146, 786, 130), Color.WHITE, UiKit.HEAVY, _align(i))
	for label: Label in [half.city, half.name]:
		label.position.x = 67.0 if i == 0 else 1067.0
	half.column = Control.new()
	half.column.position = Vector2(528 if i == 0 else 1032, 134)
	half.column.size = Vector2(360, 792)
	half.column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(half.column)
	var boxes: Array[Rect2] = [Rect2(117, 89, 126, 126), Rect2(7, 223, 346, 346), Rect2(117, 578, 126, 126)]
	for k: int in 3:
		half.crests.append(UiKit.picture(half.column, null, boxes[k]))
		if k != 1:
			var hit: Button = UiKit.clear_button(half.column, "", boxes[k])
			hit.pressed.connect(func() -> void: cycle(_sider(i), k - 1))
			hit.mouse_entered.connect(func() -> void: _look_at(_sider(i)))
	for way: int in [-1, 1]:
		var arrow: Button = UiKit.pill(half.column, "", 40, Rect2(96, 0 if way < 0 else 715, 168, 77), Color(0.03, 0.05, 0.09, 0.72), Color.WHITE)
		arrow.accessibility_name = ("Left" if i == 0 else "Right") + (", team before" if way < 0 else ", next team")
		var line := Line2D.new()
		line.points = PackedVector2Array([Vector2(58, 38 - way * 11), Vector2(84, 38 + way * 11), Vector2(110, 38 - way * 11)])
		line.width = 9.0
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		line.antialiased = true
		arrow.add_child(line)
		arrow.pressed.connect(func() -> void: cycle(_sider(i), way))
		arrow.mouse_entered.connect(func() -> void: _look_at(_sider(i)))
		half.arrows.append(arrow)


static func _align(i: int) -> HorizontalAlignment:
	return HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT


## Which team stands on this half of the screen, or on which half this team stands.
func _sider(i: int) -> int:
	return 1 - i if settings.away else i


## Every picture starts loading at once, so cycling never waits.
func open(p_who: int = 0) -> void:
	who = p_who
	for which: int in League.size():
		for white: bool in [false, true]:
			ResourceLoader.load_threaded_request(_picture(which, white))
	refresh()


func close() -> void:
	_kept.clear()
	for half: Half in _halves:
		half.photo.texture = null


static func _picture(which: int, white: bool) -> String:
	return "%s%s%s.jpg" % [PICTURES, League.CLUBS[which].get_file().get_basename(), "_white" if white else ""]


func _photo(which: int, white: bool) -> Texture2D:
	var file: String = _picture(which, white)
	if not _kept.has(file):
		_kept[file] = load(file) as Texture2D
	return _kept[file]


func _team(side: int) -> int:
	return settings.team if side == 0 else settings.foe


func refresh() -> void:
	_ask.text = "Pick your team" if who == 0 else "Who do you play?"
	var match_up: League.Matchup = settings.matchup()
	for i: int in 2:
		var side: int = _sider(i)
		var half: Half = _halves[i]
		var kit: TeamData = League.club(_team(side))
		var picked: bool = side == who
		half.photo.texture = _photo(_team(side), League.wears_white(match_up, side))
		half.city.text = kit.city
		half.name.text = kit.nickname
		half.tag.text = ("You" if side == 0 else "Computer") + (", home" if i == 0 else ", away")
		var plate: StyleBoxFlat = UiKit.panel(Color.WHITE if picked else PLATE)
		plate.content_margin_left = 22
		plate.content_margin_right = 22
		half.tag.add_theme_stylebox_override("normal", plate)
		half.tag.add_theme_color_override("font_color", INK if picked else Color.WHITE)
		half.tag.size = Vector2(half.tag.get_minimum_size().x, 55)
		half.tag.position.x = 67.0 if i == 0 else 1853.0 - half.tag.size.x
		half.crests[0].texture = League.club(League.next(_team(side), -1, _team(1 - side))).crest
		half.crests[1].texture = kit.crest
		half.crests[2].texture = League.club(League.next(_team(side), 1, _team(1 - side))).crest
		for k: int in [0, 2]:
			half.crests[k].modulate.a = 0.7 if picked else 0.22
		for arrow: Button in half.arrows:
			arrow.modulate.a = 1.0 if picked else 0.45


func cycle(side: int, way: int) -> void:
	who = side
	if side == 0:
		settings.team = League.next(settings.team, way, settings.foe)
	else:
		settings.foe = League.next(settings.foe, way, settings.team)
	_tell()
	var half: Half = _halves[_sider(side)]
	if half.slide != null:
		half.slide.kill()
	half.slide = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var home: Array[float] = [89.0, 223.0, 578.0]
	for k: int in 3:
		half.crests[k].position.y = home[k] + way * SLIDE
		half.slide.tween_property(half.crests[k], "position:y", home[k], SLIDE_TIME)


func _tell() -> void:
	clicked.emit()
	changed.emit()
	refresh()


func _look_at(side: int) -> void:
	if side != who:
		who = side
		refresh()


func steer(way: Vector2i) -> void:
	if way.y != 0:
		cycle(who, way.y)
	elif way.x != 0:
		_look_at(_sider(1 if way.x > 0 else 0))


## The mouse wheel. One notch can arrive as several events.
func roll(way: int) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _turned_at >= WHEEL_GAP_MSEC:
		_turned_at = now
		cycle(who, way)


func accept() -> void:
	if who == 0:
		who = 1
		clicked.emit()
		refresh()
	else:
		finished.emit()


## True if there was a step back to take on this screen.
func go_back() -> bool:
	if who == 0:
		return false
	who = 0
	refresh()
	return true
