class_name TeamSelect
extends Control
## Sides, teams and jerseys on one screen. Every controller has a row in the middle: left and right
## push it to a team and back, up and down change the team, and then he locks it in. Alone or together against the
## computer, its team comes after that. A living man from each stands face to face, and
## each side has a column of crests to cycle up and down, and three jerseys. The home team is on the left.

signal changed
signal clicked
signal finished
## The button at the bottom left: one step back.
signal left_pressed
## Online: you want to be on the left (0), on the right (1) or in the middle (Link.MIDDLE).
signal half_wanted(half: int)

const NAME_LETTERS: int = 125
const NAME_ROOM: float = 455.0
const PICTURES := "res://assets/menu/"
## Small pictures of the three jerseys of each team, side by side (tools/jersey_photos.gd).
const JERSEYS := "res://assets/menu/jerseys/"
const CARD := Vector2(108, 112)
const CARD_GAP: float = 10.0
const CARD_TOP: float = 944.0
const CARD_EDGE: float = 5.0
const CARD_BACK := Color(0.10, 0.13, 0.19, 0.95)
const SLIDE: float = 76.0
const SLIDE_TIME: float = 0.19
const WHEEL_GAP_MSEC: int = 110
const PLATE := Color(0.03, 0.05, 0.08, 0.75)
const INK := UiKit.INK
## How far the crests are from the middle, and where VS goes: over the devices, or between the crests.
const CRESTS: float = 230.0
const VS_TOP: float = 214.0
const VS_BETWEEN: float = 459.0
const TAG_TOP: float = 48.0
## The people of an online game, under the tag of their side.
const ROW_TOP: float = 118.0
const ROW: float = 52.0
## Everybody in the middle has a plate this big.
const PLATE_SIZE := Vector2(232, 58)
const PLATE_GAP: float = 10.0


## One jersey to pick: a picture with its name, and a white edge if it is worn.
class Card:
	extends RefCounted
	var box: Control
	var edge: Panel
	var photo: TextureRect
	var words: Label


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
	var crests: Array[TextureRect] = []
	var arrows: Array[Button] = []
	var jerseys: Array[Card] = []
	## Which keys change the jersey, one at each end of the pictures.
	var keys: Array[Label] = []
	var slide: Tween


## What an online game shows here, and which sides are yours to pick.
class Table:
	extends RefCounted
	var names: Array[String] = ["Your side", "Other side"]
	var hands: Array[bool] = [true, false]
	## Who plays on each side, and which of them is you.
	var sides: Array[Array] = [[], []]
	var myself: Person
	## Those who have no side yet, and where you are: 0 left, 1 right or Link.MIDDLE.
	var middle: Array[Person] = []
	var half: int = Link.MIDDLE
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
var picker: SidePicker
## Which half of the screen is locked in, left and right.
var _locked: Array[bool] = [false, false]
var _halves: Array[Half] = []
var _versus_sign: Label
var _men: MenuMen
var _slot: Control
## What an online game adds. Null on your own.
var _table: Table
var _rules: Label
var _hint: Label
var _side: Button
var _side_key: Label
## The names of those in the middle, online.
var _waiting: Array[Label] = []
var _random: Button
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
			if _table == null:
				_go_to(-1 if i == 0 else 1)
			elif _table.half != i:
				_want_half(i)
			else:
				_look_at(_sider(i)))
	var out: Button = UiKit.clear_button(stage, "Not playing", Rect2(850, 309, 220, 380))
	out.pressed.connect(func() -> void:
		if _table == null:
			_go_to(0)
		elif _table.half != Link.MIDDLE:
			_want_half(Link.MIDDLE))
	for i: int in 2:
		_build_half(stage, i)
	_ask = UiKit.placed(stage, "", 62, Rect2(660, 41, 600, 70), Color.WHITE, UiKit.HEAVY)
	_versus_sign = UiKit.placed(stage, "VS", 67, Rect2(860, VS_TOP, 200, 80), Color.WHITE, UiKit.HEAVY)
	_rules = UiKit.placed(stage, "", 32, Rect2(640, 112, 640, 92), UiKit.SOFT)
	_hint = UiKit.placed(stage, "", 34, Rect2(560, 887, 800, 52), Color.WHITE)
	for label: Label in [_rules, _hint]:
		label.add_theme_constant_override("outline_size", 12)
		label.add_theme_color_override("font_outline_color", Color(UiKit.NIGHT, 0.6))
	for label: Label in [_rules, _hint]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side = UiKit.pill(stage, "", 32, Rect2(865, 224, 190, 58), Color(0.16, 0.19, 0.24, 0.92), Color.WHITE)
	_side.pressed.connect(turn_to_other)
	for i: int in Link.MOST_PEOPLE:
		_waiting.append(UiKit.placed(stage, "", 34, Rect2(Vector2(960.0 - PLATE_SIZE.x * 0.5, 0), PLATE_SIZE), UiKit.INK, UiKit.HEAVY))
	_random = UiKit.pill(stage, "", 32, Rect2(865, 706, 190, 54), Color(0.16, 0.19, 0.24, 0.92), Color.WHITE)
	_random.accessibility_name = "Random team"
	_random.pressed.connect(roll_dice)
	picker = SidePicker.new()
	picker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(picker)
	Input.joy_connection_changed.connect(_on_pads_changed)
	_side_key = UiKit.placed(stage, "", 30, Rect2(865, 284, 190, 40), UiKit.SOFT)
	_left = UiKit.pill(stage, "Back", 41, Rect2(67, 955, 310, 67), Color(0.16, 0.19, 0.24, 0.92), Color.WHITE)
	_left.pressed.connect(func() -> void: left_pressed.emit())
	_left_key = UiKit.placed(stage, "", 38, Rect2(377, 955, 66, 67), UiKit.SOFT)
	_next = UiKit.pill(stage, "Next", 54, Rect2(1573, 938, 280, 101), Color.WHITE, INK, 0)
	_next.pressed.connect(func() -> void:
		if _table == null:
			_go_on(true)
		else:
			finished.emit())
	name_keys()


func _build_half(stage: Control, i: int) -> void:
	var half: Half = _halves[i]
	half.tag = UiKit.placed(stage, "", 38, Rect2(67, TAG_TOP, 0, 55), Color.WHITE)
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
	half.column.position = Vector2(960.0 + (-CRESTS if i == 0 else CRESTS) - 180.0, 214)
	half.column.size = Vector2(360, 570)
	half.column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(half.column)
	var boxes: Array[Rect2] = [Rect2(137, 66, 86, 86), Rect2(61, 166, 238, 238), Rect2(137, 420, 86, 86)]
	for k: int in 3:
		half.crests.append(UiKit.picture(half.column, null, boxes[k]))
		if k != 1:
			var hit: Button = UiKit.clear_button(half.column, "", boxes[k])
			hit.pressed.connect(func() -> void: _click(i, func() -> void: cycle(_sider(i), k - 1)))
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
		arrow.pressed.connect(func() -> void: _click(i, func() -> void: cycle(_sider(i), way)))
		arrow.mouse_entered.connect(func() -> void: _look_at(_sider(i)))
		half.arrows.append(arrow)
	for k: int in 4:
		var x: float = (530.0 if i == 0 else 1030.0) + k * 90.0
		half.ratings.append(UiKit.placed(stage, "", 50, Rect2(x, 806, 90, 54), Color.WHITE, UiKit.HEAVY))
		UiKit.placed(stage, ["Overall", "Offense", "Defense", "Goalie"][k], 27, Rect2(x, 856, 90, 38), UiKit.SOFT)
	var wide: float = CARD.x * 3 + CARD_GAP * 2
	var from: float = 960.0 + (-288.0 if i == 0 else 288.0) - wide * 0.5
	for k: int in League.Wear.size():
		half.jerseys.append(_build_card(stage, i, k, Vector2(from + k * (CARD.x + CARD_GAP), CARD_TOP)))
	for x: float in [from - 54.0, from + wide + 4.0]:
		half.keys.append(UiKit.placed(stage, "", 38, Rect2(x, CARD_TOP, 50, CARD.y), UiKit.SOFT))


func _build_card(stage: Control, i: int, k: int, at: Vector2) -> Card:
	var words: String = ["Home", "Away", "Special"][k]
	var card := Card.new()
	card.box = Control.new()
	card.box.position = at
	card.box.size = CARD
	card.box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(card.box)
	var whole := Rect2(Vector2.ZERO, CARD)
	card.edge = UiKit.plate(card.box, whole.grow(CARD_EDGE), Color.WHITE, 0.0)
	UiKit.plate(card.box, whole, CARD_BACK, 0.0)
	card.photo = UiKit.picture(card.box, null, Rect2(2, 4, CARD.x - 4, 78))
	card.words = UiKit.placed(card.box, words, 27, Rect2(0, CARD.y - 34, CARD.x, 32), Color.WHITE)
	var hit: Button = UiKit.clear_button(card.box, "%s jersey, %s" % [words, "left" if i == 0 else "right"], whole)
	hit.pressed.connect(func() -> void: _click(i, func() -> void: _put_on(_sider(i), k)))
	return card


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


## A new game starts here: everybody is in the middle.
func gather() -> void:
	picker.list_devices(true)
	picker.chip_of(hand)
	_locked = [false, false]
	_seat()
	refresh()


## Somebody unplugged his controller, or one more is there.
func _on_pads_changed(device: int, on: bool) -> void:
	if not on:
		picker.forget(device)
	if _table != null or not is_visible_in_tree():
		return
	picker.list_devices()
	_seat()
	refresh()


func _is_playing() -> bool:
	return picker.chip_of(hand).place != 0


func _is_empty() -> bool:
	return _table == null and picker.who_plays().is_empty()


## One step to the left or the right: from a team to the middle, and on to the other one.
func _push(way: int) -> void:
	_go_to(clampi(picker.chip_of(hand).place + way, -1, 1))


func _go_to(place: int) -> void:
	var chip: SidePicker.Chip = picker.chip_of(hand)
	if chip.place == place:
		return
	if chip.place != 0 and _locked[_half_of(chip)]:
		chip.shake = 1.0
	elif picker.put(hand, place):
		UiKit.tick()
		_seat()
	refresh()


static func _half_of(chip: SidePicker.Chip) -> int:
	return int(chip.place > 0)


## Who plays with what, and against whom. The teams stay where they are on the screen.
func _seat() -> void:
	var all: Array[SidePicker.Chip] = picker.who_plays()
	settings.holding.clear()
	settings.sitting.clear()
	settings.colours.clear()
	for chip: SidePicker.Chip in all:
		settings.holding.append(chip.device)
		settings.colours.append(chip.colour)
		settings.sitting.append(int(chip.place != all[0].place))
	settings.sharing = GameSettings.Sharing.OFF if all.size() < 2 else GameSettings.Sharing.VERSUS if picker.is_versus() else GameSettings.Sharing.COOP
	if not all.is_empty():
		settings.take_side(all[0].place > 0)
	for i: int in 2:
		_locked[i] = _locked[i] and all.any(func(chip: SidePicker.Chip) -> bool: return _half_of(chip) == i)
	changed.emit()


## Against each other each side picks its own team, both at once.
func _is_versus() -> bool:
	return _table == null and settings.sharing == GameSettings.Sharing.VERSUS


## Which team this press is about, or -1 if it is somebody who has none to pick.
func _side_to_pick() -> int:
	if _table != null:
		return who
	if not _is_playing():
		picker.chip_of(hand).shake = 1.0
		return -1
	if not _is_versus():
		return who
	var half: int = _half_of(picker.chip_of(hand))
	return -1 if _locked[half] else _sider(half)


## The mouse picks any team, unless its owner plays against somebody. If nobody plays yet,
## this is the team he wants.
func _click(i: int, what: Callable) -> void:
	if _table == null:
		if _is_empty():
			_go_to(-1 if i == 0 else 1)
		if _is_playing() and _is_versus() and _half_of(picker.chip_of(hand)) != i or _locked[i]:
			return
	what.call()


func _may(side: int) -> bool:
	return _table == null or _table.hands[side]


## Every picture starts loading at once, so cycling never waits.
func open(p_who: int = 0) -> void:
	who = p_who
	_opened_at = Time.get_ticks_msec()
	for which: int in League.size():
		for file: String in [rink_picture(which), jersey_picture(which)]:
			if not _kept.has(file):
				_kept[file] = null
				ResourceLoader.load_threaded_request(file)
	if _table == null:
		picker.list_devices()
		_seat()
		_locked = [false, false]
		if p_who == 1 and not _is_versus() and not _is_empty():
			_locked[_sider(0)] = true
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
		for card: Card in half.jerseys:
			card.photo.texture = null


static func rink_picture(which: int) -> String:
	return "%srink_%s.jpg" % [PICTURES, League.CLUBS[which].get_file().get_basename()]


static func jersey_picture(which: int) -> String:
	return "%s%s.webp" % [JERSEYS, League.CLUBS[which].get_file().get_basename()]


func _photo(file: String) -> Texture2D:
	if not _kept.has(file):
		_kept[file] = load(file) as Texture2D
	elif _kept[file] == null:
		_kept[file] = ResourceLoader.load_threaded_get(file) as Texture2D
	return _kept[file]


## One of the three on a team's picture.
func _jersey_photo(which: int, wear: int) -> Texture2D:
	var part := AtlasTexture.new()
	part.atlas = _photo(jersey_picture(which))
	var wide: float = part.atlas.get_width() / 3.0
	part.region = Rect2(wide * wear, 0, wide, part.atlas.get_height())
	return part


func _team(side: int) -> int:
	return settings.team if side == 0 else settings.foe


func refresh() -> void:
	if _table == null:
		who = int(not _is_versus() and _locked[_sider(0)])
	elif not _may(who):
		who = 0
	var empty: bool = _is_empty()
	var nowhere: bool = _table != null and _table.half == Link.MIDDLE
	_ask.text = "Pick a side" if empty or nowhere else "Pick your teams" if _is_versus() else "Pick your team" if who == 0 else "Pick the CPU's team"
	picker.visible = _table == null
	_random.visible = _table == null
	_random.modulate.a = 0.35 if empty else 1.0
	_versus_sign.position.y = VS_TOP if _table == null or not _table.middle.is_empty() else VS_BETWEEN
	_show_table()
	for i: int in 2:
		var side: int = _sider(i)
		var half: Half = _halves[i]
		var kit: TeamData = League.club(_team(side))
		var locked: bool = _table == null and _locked[i]
		var picked: bool = not empty and (side == who and _may(side) or _is_versus())
		var mine: bool = _may(side) and not locked
		half.photo.texture = _photo(rink_picture(_team(side)))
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
		half.tag.text = (_name_side(side) if _table == null else _table.names[side]) + (", home" if i == 0 else ", away")
		if empty:
			half.tag.text = "Home" if i == 0 else "Away"
		if locked:
			half.tag.text += ", locked in"
		_put_tag(half.tag, i, 0.0, UiKit.GREEN if locked else Color.WHITE if picked else PLATE, INK if picked or locked else Color.WHITE)
		_show_people(half, i, side)
		half.crests[0].texture = League.club(League.next(_team(side), -1)).crest
		half.crests[1].texture = kit.crest
		half.crests[2].texture = League.club(League.next(_team(side), 1)).crest
		for k: int in [0, 2]:
			half.crests[k].modulate.a = 0.7 if picked else 0.22
			half.crests[k].visible = mine
		for arrow: Button in half.arrows:
			arrow.modulate.a = 1.0 if picked else 0.45
			arrow.visible = mine
		for k: int in half.jerseys.size():
			var worn: bool = k == settings.wear[side]
			var card: Card = half.jerseys[k]
			card.photo.texture = _jersey_photo(_team(side), k)
			card.edge.visible = worn
			card.words.add_theme_color_override("font_color", Color.WHITE if worn else UiKit.SOFT)
			card.box.modulate.a = 1.0 if worn and (picked or locked) else 0.75 if picked else 0.5
			card.box.visible = mine or worn
		for key: Label in half.keys:
			key.visible = mine and picked


func _show_table() -> void:
	var online: bool = _table != null
	_rules.visible = online
	# Alone on a side the host picks the computer's team too.
	_side.visible = online and _table.hands[0] and _table.hands[1]
	_side.text = "CPU's team" if who == 0 else "Your team"
	for i: int in _waiting.size():
		_waiting[i].visible = online and i < _table.middle.size()
		if _waiting[i].visible:
			_show_waiting(_waiting[i], _table.middle[i], (i - (_table.middle.size() - 1) * 0.5) * (PLATE_SIZE.y + PLATE_GAP))
	_side_key.visible = _side.visible
	name_keys()
	_next.disabled = not _table.can_go if online else _is_empty()
	# Only online has something to say here: who is ready.
	_hint.visible = online
	_next.modulate.a = 0.35 if _next.disabled else 1.0
	if online:
		_rules.text = _table.rules.replace("\n", ".  ")
		_hint.text = _table.hint.replace("\n", " ")
		if not _table.hands[0] and _table.half != Link.MIDDLE:
			_ask.text = "The host picks" if _table.myself == null or _table.myself.team == 0 else "Your friend picks"


## He can go both ways from here.
func _show_waiting(label: Label, person: Person, down: float) -> void:
	label.position.y = SidePicker.MIDDLE.y + down - PLATE_SIZE.y * 0.5
	label.text = "\u2039  %s  \u203a" % Menu.plain(person.title())
	var plate: StyleBoxFlat = UiKit.panel(SkaterView.YOUR_RING if person == _table.myself else SkaterView.FRIEND_RINGS[person.place])
	plate.set_corner_radius_all(8)
	label.add_theme_stylebox_override("normal", plate)
	label.add_theme_color_override("font_color", Color.WHITE)
	UiKit.shrink(label, PLATE_SIZE.x - 20.0, 34)


func _want_half(half: int) -> void:
	UiKit.tick()
	half_wanted.emit(half)


## Who plays for this side of a game at this PC.
func _name_side(side: int) -> String:
	var who: Array[String] = []
	for i: int in settings.sitting.size():
		if settings.sitting[i] == side:
			who.append(str(i + 1))
	if who.is_empty():
		return "Computer"
	if settings.sharing == GameSettings.Sharing.VERSUS:
		return "Player " + who[0] if who.size() == 1 else "Players " + ", ".join(who.slice(0, -1)) + " and " + who[-1]
	return ["You", "You two", "You three", "You four"][who.size() - 1]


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


## Square or Tab: online the computer's team instead of yours. Here any team at all.
func press_square() -> void:
	if _table != null:
		turn_to_other()
	else:
		roll_dice()


## A random team for whoever pressed it. His jersey stays the same one.
func roll_dice() -> void:
	var side: int = _side_to_pick()
	if side < 0:
		return
	settings.random_team(side)
	_men.stir(_sider(side))
	_tell()


func turn_to_other() -> void:
	if _side.visible:
		who = 1 - who
		UiKit.tick()
		refresh()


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
	var side: int = _side_to_pick()
	if side >= 0:
		_put_on(side, settings.wear[side] + way)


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
	if _table != null and side != who and _may(side) and Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC:
		who = side
		UiKit.tick()
		refresh()


func steer(way: Vector2i) -> void:
	if way.y != 0:
		var side: int = _side_to_pick()
		if side >= 0:
			cycle(side, way.y)
	elif _table == null:
		_push(way.x)
	elif way.x != 0:
		# From a side to the middle, and on to the other one.
		var place: int = clampi([-1, 1, 0][_table.half] + way.x, -1, 1)
		var half: int = [0, Link.MIDDLE, 1][place + 1]
		if half != _table.half:
			_want_half(half)


## The mouse wheel. One notch can arrive as several events.
func roll(way: int) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _turned_at >= WHEEL_GAP_MSEC:
		_turned_at = now
		steer(Vector2i(0, way))


func accept() -> void:
	if _table == null:
		_go_on(false)
	elif _table.can_go:
		finished.emit()


## Locks a team in, and goes on when all are. The Next button works for everybody.
func _go_on(mouse: bool) -> void:
	var playing: bool = _is_playing()
	if _is_empty() or not playing and not mouse:
		# He has no side yet.
		picker.chip_of(hand).shake = 1.0
		return
	if _is_versus():
		if playing:
			_locked[_half_of(picker.chip_of(hand))] = true
		else:
			_locked = [true, true]
		if _locked[0] and _locked[1]:
			finished.emit()
			return
	elif who == 1:
		finished.emit()
		return
	else:
		_locked[_sider(0)] = true
	clicked.emit()
	refresh()


## True if there was a step back to take on this screen: he unlocks his team, or the second
## one leaves.
func go_back() -> bool:
	if _table != null:
		return false
	var number: int = picker.number_of(hand)
	var half: int = _half_of(picker.chip_of(hand)) if _is_versus() else _sider(0)
	if _locked[half] and (number >= 0 or not _is_versus()):
		_locked[half] = false
	elif number >= 0 and settings.sharing != GameSettings.Sharing.OFF:
		picker.put(hand, 0)
		_seat()
	else:
		return false
	refresh()
	return true


## Which keys or buttons change the jersey, the sides, go back and go on.
func name_keys() -> void:
	var back: String = _table.left_words if _table != null else "Back"
	var next: String = _table.next_words if _table != null else "Next" if who == 1 else "Lock in"
	_side_key.text = Pad.name_of(JOY_BUTTON_X) if Pad.on else "Tab"
	_random.text = "%s  Random" % (Pad.name_of(JOY_BUTTON_X) if Pad.on else "Tab")
	_left.text = "%s  %s" % [Pad.back_name(), back] if Pad.on else back
	_left_key.text = "" if Pad.on else "Esc"
	_next.text = "%s  %s" % [Pad.name_of(Pad.ACCEPT), next] if Pad.on else next
	for half: Half in _halves:
		half.keys[0].text = Pad.name_of(JOY_BUTTON_LEFT_SHOULDER) if Pad.on else "Q"
		half.keys[1].text = Pad.name_of(JOY_BUTTON_RIGHT_SHOULDER) if Pad.on else "E"
