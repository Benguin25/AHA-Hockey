class_name TeamSelect
extends Control
## First everybody picks a side with his controller, then the teams: your own and the one you
## play, or each his own when two play against each other. A living man from each stands face to face, and
## each side has a column of crests to cycle up and down, and three jerseys. The home team is on the left.

signal changed
signal clicked
signal finished
## The button at the bottom left: one step back.
signal left_pressed
## Online: you want to play for the other team.
signal side_pressed

const NAME_LETTERS: int = 125
const NAME_ROOM: float = 455.0
const PICTURES := "res://assets/menu/"
const SLIDE: float = 76.0
const SLIDE_TIME: float = 0.19
const WHEEL_GAP_MSEC: int = 110
const PLATE := Color(0.03, 0.05, 0.08, 0.75)
const INK := UiKit.INK
const TAG_TOP: float = 48.0
## The people of an online game, under the tag of their side.
const ROW_TOP: float = 118.0
const ROW: float = 52.0


## One side of the screen.
class Half:
	extends RefCounted
	var photo: TextureRect
	var tag: Label
	## A name and a status for each person.
	var rows: Array[Array] = []
	var city: Label
	var name: Label
	var ratings: Array[Label] = []
	var column: Control
	## What the people on this side play with, next to the tag.
	var icons: Icons
	var crests: Array[TextureRect] = []
	var arrows: Array[Button] = []
	var jerseys: Array[Button] = []
	var slide: Tween


## Small controllers in a row.
class Icons:
	extends Control
	var devices: Array[int] = []
	var colours: Array[Color] = []

	func _draw() -> void:
		for i: int in devices.size():
			SidePicker.draw_device(self, devices[i], Vector2(48 + i * 92, 28), 0.72, colours[i])


## What an online game shows here, and which sides are yours to pick.
class Table:
	extends RefCounted
	var names: Array[String] = ["Your side", "Other side"]
	var hands: Array[bool] = [true, false]
	## Who plays on each side, and which of them is you.
	var sides: Array[Array] = [[], []]
	var myself: Person
	var can_switch: bool = true
	var rules: String = ""
	var hint: String = ""
	var left_words: String = ""
	var next_words: String = ""
	var can_go: bool = true


var settings: GameSettings
## Who is being picked: 0 your team, 1 the other one.
var who: int = 0
## Whose press this is: the number of a controller, or LocalInput.KEYS.
var hand: int = LocalInput.KEYS
## They are still picking sides.
var picking: bool = false
var picker: SidePicker
## Two against each other: who is happy with his team, by side.
var _set: Array[bool] = [false, false]
var _halves: Array[Half] = []
var _versus_sign: Label
var _men: MenuMen
var _slot: Control
## What an online game adds. Null on your own.
var _table: Table
var _rules: Label
var _hint: Label
## Which keys change the jersey.
var _keys: Label
var _side: Button
var _side_key: Label
var _left: Button
var _left_key: Label
var _next: Button
var _ask: Label
var _turned_at: int = 0
var _opened_at: int = 0
## Your created player, who counts towards your team's ratings. Null for none.
var _star: CreatedPlayer
## Pictures stay in memory while this screen is open. Null while still loading.
var _kept: Dictionary[String, Texture2D] = {}


func build(p_settings: GameSettings, men: MenuMen) -> void:
	settings = p_settings
	_men = men
	UiKit.cover(self, Color8(11, 14, 21))
	# The right half lies underneath, and the left one fades out over it.
	for left: bool in [false, true]:
		var half := Half.new()
		half.photo = UiKit.backdrop(self)
		var far := ShaderMaterial.new()
		far.shader = load("res://game/shaders/far_rink.gdshader") as Shader
		far.set_shader_parameter("left", left)
		half.photo.material = far
		if left:
			_halves.push_front(half)
		else:
			_halves.append(half)
	UiKit.fade(self, Rect2(), Vector2.DOWN, Vector2.ZERO, Color(UiKit.NIGHT, 0.92), Color(UiKit.NIGHT, 0.0), Vector2(0, 0.36))
	_slot = Control.new()
	_slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_slot)
	UiKit.fade(self, Rect2(), Vector2.DOWN, Vector2(0, 0.54), Color(0.012, 0.024, 0.055, 0.0), Color(0.012, 0.024, 0.055, 0.97), Vector2(0, 0.94))
	var stage: Control = UiKit.stage(self)
	for i: int in 2:
		var side: Button = UiKit.clear_button(stage, "Left team" if i == 0 else "Right team", Rect2(i * 960, 0, 960, 912))
		side.mouse_entered.connect(func() -> void: _look_at(_sider(i)))
		side.pressed.connect(func() -> void:
			if picking:
				_push(-1 if i == 0 else 1, true)
			else:
				_look_at(_sider(i)))
	for i: int in 2:
		_build_half(stage, i)
	_ask = UiKit.placed(stage, "", 62, Rect2(660, 41, 600, 70), Color.WHITE, UiKit.HEAVY)
	_versus_sign = UiKit.placed(stage, "VS", 67, Rect2(860, 451, 200, 80), Color.WHITE, UiKit.HEAVY)
	_rules = UiKit.placed(stage, "", 32, Rect2(640, 112, 640, 92), UiKit.SOFT)
	_hint = UiKit.placed(stage, "", 34, Rect2(560, 896, 800, 52), Color.WHITE)
	for label: Label in [_rules, _hint]:
		label.add_theme_constant_override("outline_size", 12)
		label.add_theme_color_override("font_outline_color", Color(UiKit.NIGHT, 0.6))
	for label: Label in [_rules, _hint]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side = UiKit.pill(stage, "", 32, Rect2(865, 224, 190, 58), Color(0.16, 0.19, 0.24, 0.92), Color.WHITE)
	_side.pressed.connect(switch_side)
	picker = SidePicker.new()
	picker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(picker)
	Input.joy_connection_changed.connect(_on_pads_changed)
	_side_key = UiKit.placed(stage, "", 30, Rect2(865, 284, 190, 40), UiKit.SOFT)
	_left = UiKit.pill(stage, "Back", 41, Rect2(67, 955, 270, 67), Color(0.16, 0.19, 0.24, 0.92), Color.WHITE)
	_left.pressed.connect(func() -> void: left_pressed.emit())
	_left_key = UiKit.placed(stage, "", 38, Rect2(345, 955, 144, 67), UiKit.SOFT)
	_keys = UiKit.placed(stage, "", 38, Rect2(888, 955, 144, 67), UiKit.SOFT)
	name_keys()
	_next = UiKit.pill(stage, "Next", 67, Rect2(1641, 938, 212, 101), Color.WHITE, INK, 0)
	_next.pressed.connect(func() -> void:
		if picking:
			_sit_down()
		else:
			finished.emit())


func _build_half(stage: Control, i: int) -> void:
	var half: Half = _halves[i]
	half.tag = UiKit.placed(stage, "", 38, Rect2(67, TAG_TOP, 0, 55), Color.WHITE)
	half.icons = Icons.new()
	half.icons.size = Vector2(190, 56)
	half.icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(half.icons)
	for k: int in Link.MOST_PEOPLE:
		half.rows.append([UiKit.placed(stage, "", 32, Rect2(67, 0, 0, 44), Color.WHITE), UiKit.placed(stage, "", 28, Rect2(67, 0, 0, 44), Color.WHITE)])
	half.city = UiKit.placed(stage, "", 52, Rect2(67, 734, 786, 60), Color.WHITE, UiKit.BOLD, _align(i))
	half.name = UiKit.placed(stage, "", NAME_LETTERS, Rect2(67, 776, 786, 130), Color.WHITE, UiKit.HEAVY, _align(i))
	for label: Label in [half.city, half.name]:
		label.position.x = 67.0 if i == 0 else 1067.0
	# It has to read on a white jersey and across its stripes.
	half.city.add_theme_constant_override("outline_size", 14)
	half.city.add_theme_color_override("font_outline_color", Color(UiKit.NIGHT, 0.7))
	half.column = Control.new()
	half.column.position = Vector2(617 if i == 0 else 942, 214)
	half.column.size = Vector2(360, 570)
	half.column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(half.column)
	var boxes: Array[Rect2] = [Rect2(137, 66, 86, 86), Rect2(61, 166, 238, 238), Rect2(137, 420, 86, 86)]
	for k: int in 3:
		half.crests.append(UiKit.picture(half.column, null, boxes[k]))
		if k != 1:
			var hit: Button = UiKit.clear_button(half.column, "", boxes[k])
			hit.pressed.connect(func() -> void: cycle(_sider(i), k - 1))
			hit.mouse_entered.connect(func() -> void: _look_at(_sider(i)))
	for way: int in [-1, 1]:
		var arrow: Button = UiKit.pill(half.column, "", 40, Rect2(120, 0 if way < 0 else 515, 120, 55), Color(0.03, 0.05, 0.09, 0.72), Color.WHITE)
		arrow.accessibility_name = ("Left" if i == 0 else "Right") + (", team before" if way < 0 else ", next team")
		var line := Line2D.new()
		line.points = PackedVector2Array([Vector2(41, 27 - way * 8), Vector2(60, 27 + way * 8), Vector2(79, 27 - way * 8)])
		line.width = 7.0
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		line.antialiased = true
		arrow.add_child(line)
		arrow.pressed.connect(func() -> void: cycle(_sider(i), way))
		arrow.mouse_entered.connect(func() -> void: _look_at(_sider(i)))
		half.arrows.append(arrow)
	for k: int in 4:
		var x: float = half.column.position.x + (-75.0 if i == 0 else 27.0) + k * 102.0
		half.ratings.append(UiKit.placed(stage, "", 50, Rect2(x, 806, 102, 54), Color.WHITE, UiKit.HEAVY))
		UiKit.placed(stage, ["Overall", "Offense", "Defense", "Goalie"][k], 30, Rect2(x, 856, 102, 38), UiKit.SOFT)
	for k: int in League.Wear.size():
		var words: String = ["Home", "Away", "Special"][k]
		var jersey: Button = UiKit.pill(stage, words, 38, Rect2((528 if i == 0 else 1032) + k * 122, 955, 116, 67), PLATE, Color.WHITE, 0)
		jersey.accessibility_name = "%s jersey, %s" % [words, "left" if i == 0 else "right"]
		jersey.pressed.connect(func() -> void: _put_on(_sider(i), k))
		half.jerseys.append(jersey)


static func _align(i: int) -> HorizontalAlignment:
	return HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT


## Which team stands on this half of the screen, or on which half this team stands.
func _sider(i: int) -> int:
	return 1 - i if settings.away else i


## Whose teams these are, and who may change what. No table for a game on your own.
func use(p_settings: GameSettings, table: Table, star: CreatedPlayer) -> void:
	settings = p_settings
	_star = star
	_table = table
	if table != null:
		picking = false


## Everybody pushes himself to a side. Fresh: they all start in the middle.
func pick_sides(fresh: bool) -> void:
	picking = true
	who = 0
	_set = [false, false]
	picker.list_devices(fresh)
	refresh()


## Somebody unplugged his controller, or one more is there.
func _on_pads_changed(device: int, on: bool) -> void:
	if not on:
		picker.forget(device)
	if _table != null or not is_visible_in_tree():
		return
	var before: int = picker.who_plays().size()
	picker.list_devices()
	if not picking and picker.who_plays().size() != before:
		pick_sides(false)
	refresh()


func _push(way: int, all_the_way: bool = false) -> void:
	if picker.put(hand, way) if all_the_way else picker.push(hand, way):
		UiKit.tick()
	refresh()


## The sides are picked: who plays with what, and against whom.
func _sit_down() -> void:
	var all: Array[SidePicker.Chip] = picker.who_plays()
	if all.is_empty():
		return
	clicked.emit()
	settings.holding.clear()
	for chip: SidePicker.Chip in all:
		settings.holding.append(chip.device)
	settings.sharing = GameSettings.Sharing.OFF if all.size() < 2 else GameSettings.Sharing.VERSUS if picker.is_versus() else GameSettings.Sharing.COOP
	settings.take_side(all[0].place > 0)
	picking = false
	who = 0
	changed.emit()
	refresh()


## Two against each other each pick their own team, both at once.
func _is_versus() -> bool:
	return _table == null and not picking and settings.sharing == GameSettings.Sharing.VERSUS


## Whose team this press is about, or -1 if it is somebody who does not play.
func _side_of_hand() -> int:
	return picker.number_of(hand)


func _may(side: int) -> bool:
	return _table == null or _table.hands[side]


## Every picture starts loading at once, so cycling never waits.
func open(p_who: int = 0) -> void:
	who = p_who
	_set = [false, false]
	_opened_at = Time.get_ticks_msec()
	for which: int in League.size():
		var file: String = rink_picture(which)
		if not _kept.has(file):
			_kept[file] = null
			ResourceLoader.load_threaded_request(file)
	refresh()
	_men.sit(_slot)
	_men.open(true)


func close() -> void:
	_men.close()
	# A picture that was asked for has to be taken, or it stays in memory.
	for file: String in _kept:
		if _kept[file] == null:
			ResourceLoader.load_threaded_get(file)
	_kept.clear()
	for half: Half in _halves:
		half.photo.texture = null


static func rink_picture(which: int) -> String:
	return "%srink_%s.jpg" % [PICTURES, League.CLUBS[which].get_file().get_basename()]


func _photo(which: int) -> Texture2D:
	var file: String = rink_picture(which)
	if not _kept.has(file):
		_kept[file] = load(file) as Texture2D
	elif _kept[file] == null:
		_kept[file] = ResourceLoader.load_threaded_get(file) as Texture2D
	return _kept[file]


func _team(side: int) -> int:
	return settings.team if side == 0 else settings.foe


func refresh() -> void:
	if not _may(who):
		who = 0
	_ask.text = "Pick your side" if picking else "Pick your teams" if _is_versus() else "Pick your team" if who == 0 else "Who do you play?"
	picker.visible = picking
	_versus_sign.visible = not picking
	_show_table()
	for i: int in 2:
		var side: int = _sider(i)
		var half: Half = _halves[i]
		var kit: TeamData = League.club(_team(side))
		var picked: bool = side == who and _may(side) or _is_versus()
		var mine: bool = _may(side) and not picking
		half.photo.texture = _photo(_team(side))
		_men.dress(i, _team(side), settings.wear[side] as League.Wear)
		half.city.text = kit.city
		half.name.text = kit.nickname
		# The longest ones would run into the ratings.
		var wide: float = half.name.get_theme_font(&"font").get_string_size(kit.nickname, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_LETTERS).x
		half.name.add_theme_font_size_override("font_size", floori(NAME_LETTERS * minf(1.0, NAME_ROOM / wide)))
		if side == 0 and _star != null:
			kit = kit.duplicate() as TeamData
			kit.sign_up(0, _star)
		var shown: Array[int] = kit.shown_ratings()
		for k: int in shown.size():
			half.ratings[k].text = str(shown[k])
		var here: Array[int] = []
		if _table == null:
			for chip: SidePicker.Chip in picker.who_plays():
				if chip.place == (-1 if i == 0 else 1):
					here.append(chip.device)
		if picking:
			half.tag.text = "Home" if i == 0 else "Away"
			picked = not here.is_empty()
		else:
			half.tag.text = ([["You", "Computer"], ["Player 1", "Player 2"], ["You two", "Computer"]][settings.sharing][side] if _table == null else _table.names[side]) + (", home" if i == 0 else ", away")
		var happy: bool = _is_versus() and _set[side]
		if happy:
			half.tag.text += ", ready"
		_put_tag(half.tag, i, 0.0, UiKit.GREEN if happy else Color.WHITE if picked else PLATE, INK if picked else Color.WHITE)
		_show_icons(half, i, [] as Array[int] if picking else here)
		_show_people(half, i, side)
		half.crests[0].texture = League.club(League.next(_team(side), -1)).crest
		half.crests[1].texture = kit.crest
		half.crests[2].texture = League.club(League.next(_team(side), 1)).crest
		for k: int in [0, 2]:
			half.crests[k].modulate.a = 0.7 if picked else 0.22
			half.crests[k].visible = mine
		half.crests[1].visible = not picking
		for arrow: Button in half.arrows:
			arrow.modulate.a = 1.0 if picked else 0.45
			arrow.visible = mine
		for k: int in half.jerseys.size():
			var worn: bool = k == settings.wear[side]
			UiKit.tint(half.jerseys[k], Color.WHITE if worn else PLATE, INK if worn else Color.WHITE)
			half.jerseys[k].modulate.a = 1.0 if picked else 0.6
			half.jerseys[k].visible = (mine or worn) and not picking


func _show_icons(half: Half, i: int, devices: Array[int]) -> void:
	half.icons.devices = devices
	half.icons.colours.clear()
	for device: int in devices:
		half.icons.colours.append(SidePicker.COLOURS[maxi(picker.number_of(device), 0)])
	half.icons.position = Vector2(half.tag.position.x + half.tag.size.x + 10.0 if i == 0 else half.tag.position.x - 10.0 - 92.0 * devices.size(), TAG_TOP)
	half.icons.queue_redraw()


func _show_table() -> void:
	var online: bool = _table != null
	_rules.visible = online
	_hint.visible = online or picking
	_keys.visible = _may(0) and not picking
	_side.visible = _table.can_switch if online else not picking
	_side.text = "Switch side" if online else "Pick sides"
	_side_key.visible = _side.visible
	_left.text = _table.left_words if online else "Back"
	name_keys()
	_next.text = _table.next_words if online else "Next"
	var playing: Array[SidePicker.Chip] = picker.who_plays()
	_next.disabled = not _table.can_go if online else picking and playing.is_empty()
	if picking:
		_hint.text = "Push left or right to pick a side" if playing.is_empty() else "Against the computer. Somebody else can join in" if playing.size() == 1 \
			else "Against each other" if picker.is_versus() else "Together against the computer"
	_next.modulate.a = 0.35 if _next.disabled else 1.0
	if online:
		_rules.text = _table.rules.replace("\n", ".  ")
		_hint.text = _table.hint.replace("\n", " ")
		if not _table.hands[0]:
			_ask.text = "The host picks" if _table.myself == null or _table.myself.team == 0 else "Your friend picks"


## Everybody on this side: his name on the colour of his ring, how far he is, and his connection.
func _show_people(half: Half, i: int, side: int) -> void:
	for k: int in half.rows.size():
		var name: Label = half.rows[k][0]
		var state: Label = half.rows[k][1]
		var there: bool = _table != null and k < _table.sides[side].size()
		name.visible = there
		state.visible = there
		if not there:
			continue
		var who_it_is: Person = _table.sides[side][k]
		var you: bool = who_it_is == _table.myself
		name.text = who_it_is.title() + (" (you)" if you else "")
		_put_tag(name, i, 0.0, SkaterView.YOUR_RING if you else SkaterView.FRIEND_RINGS[who_it_is.place], Color.WHITE, 44.0)
		var status: String = who_it_is.status()
		state.text = status.left(1) + status.substr(1).to_lower()
		if who_it_is.place == 0:
			state.text += ", host"
		elif who_it_is.ping > 0:
			state.text += ",  %d ms  %s" % [who_it_is.ping, LineQuality.WORDS[who_it_is.line].to_lower()]
		var fine: bool = status == "READY"
		_put_tag(state, i, name.size.x + 8.0, UiKit.GREEN if fine else UiKit.GOLD, INK, 44.0)
		name.position.y = ROW_TOP + k * ROW
		state.position.y = name.position.y


## Online you go to the other team. Here everybody picks a side again.
func switch_side() -> void:
	if _table == null:
		if not picking:
			clicked.emit()
			pick_sides(false)
	elif _table.can_switch:
		clicked.emit()
		side_pressed.emit()


## A word on a plate, this far in from the edge of its half.
func _put_tag(tag: Label, i: int, from_edge: float, colour: Color, ink: Color, tall: float = 55.0) -> void:
	var plate: StyleBoxFlat = UiKit.panel(colour)
	plate.content_margin_left = 22
	plate.content_margin_right = 22
	tag.add_theme_stylebox_override("normal", plate)
	tag.add_theme_color_override("font_color", ink)
	tag.size = Vector2(tag.get_minimum_size().x, tall)
	tag.position.x = 67.0 + from_edge if i == 0 else 1853.0 - from_edge - tag.size.x


func cycle(side: int, way: int) -> void:
	if not _may(side):
		return
	who = side
	settings.cycle_team(side, way)
	_tell()
	var half: Half = _halves[_sider(side)]
	if half.slide != null:
		half.slide.kill()
	half.slide = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var home: Array[float] = [66.0, 166.0, 420.0]
	for k: int in 3:
		half.crests[k].position.y = home[k] + way * SLIDE
		half.slide.tween_property(half.crests[k], "position:y", home[k], SLIDE_TIME)


## The next jersey for the side being picked.
func change(way: int) -> void:
	if picking:
		return
	if _is_versus():
		var side: int = _side_of_hand()
		if side >= 0 and not _set[side]:
			_put_on(side, settings.wear[side] + way)
		return
	_put_on(who, settings.wear[who] + way)


func _put_on(side: int, jersey: int) -> void:
	if not _may(side):
		return
	who = side
	settings.put_on(side, jersey)
	_men.stir(_sider(side))
	_tell()


func _tell() -> void:
	UiKit.tick()
	changed.emit()
	refresh()


func _look_at(side: int) -> void:
	# A mouse that was already lying there when the screen opened picks nothing.
	if side != who and _may(side) and not picking and not _is_versus() and Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC:
		who = side
		UiKit.tick()
		refresh()


func steer(way: Vector2i) -> void:
	if picking:
		if way.x != 0:
			_push(way.x)
	elif _is_versus():
		var side: int = _side_of_hand()
		if side >= 0 and not _set[side] and way.y != 0:
			cycle(side, way.y)
	elif way.y != 0:
		cycle(who, way.y)
	elif way.x != 0:
		_look_at(_sider(1 if way.x > 0 else 0))


## The mouse wheel. One notch can arrive as several events.
func roll(way: int) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _turned_at >= WHEEL_GAP_MSEC:
		_turned_at = now
		steer(Vector2i(0, way))


func accept() -> void:
	if _table != null:
		if _table.can_go:
			finished.emit()
	elif picking:
		if picker.number_of(hand) >= 0:
			_sit_down()
		else:
			# He has no side yet.
			picker.chip_of(hand).shake = 1.0
	elif _is_versus():
		var side: int = _side_of_hand()
		if side < 0 or _set[side]:
			return
		_set[side] = true
		clicked.emit()
		refresh()
		if _set[0] and _set[1]:
			finished.emit()
	elif who == 0:
		who = 1
		clicked.emit()
		refresh()
	else:
		finished.emit()


## True if there was a step back to take on this screen.
func go_back() -> bool:
	if picking or _table != null:
		return false
	var side: int = _side_of_hand()
	if _is_versus() and side >= 0 and _set[side]:
		_set[side] = false
	elif who == 0:
		pick_sides(false)
	who = 0
	refresh()
	return true


## Which keys or buttons change the jersey, the sides and go back.
func name_keys() -> void:
	_side_key.text = Pad.name_of(JOY_BUTTON_X) if Pad.on else "Tab"
	_left_key.text = Pad.back_name()
	_keys.text = "%s  %s" % [Pad.name_of(JOY_BUTTON_LEFT_SHOULDER), Pad.name_of(JOY_BUTTON_RIGHT_SHOULDER)] if Pad.on else "Q  E"
