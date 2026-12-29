class_name CellyPage
extends Control
## Every celly as a picture, all at once, worn by your own team. The one you are on is done
## by a living man next to them. Pick one, then the button it goes on. Four have a button.

signal clicked
signal finished

const COLUMNS: int = 4
const LEFT: float = 101.0
const TOP: float = 238.0
const CARD := Vector2(238, 210)
const GAP: float = 16.0
const PHOTO: float = 164.0
const SLOT_TOP: float = 934.0
const SLOT_TALL: float = 86.0
const RESTING := Color(0.07, 0.10, 0.17, 0.80)
const PICKED := Color(0.13, 0.33, 0.50, 0.96)
## On a controller the way he pushes is the button it goes on.
const WAYS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]


## A picture with its name, and the button it is on.
class Card:
	extends RefCounted
	var plate: Panel
	var edge: Panel
	var photo: TextureRect
	var name: Label
	var badge: Panel
	var key: Label


## Which one he is on, counted from 0. After the last one comes Back.
var at: int = 0
## Set while he chooses a button for it.
var placing: bool = false
## The button he is on then, with the keyboard.
var slot_at: int = 0
var _settings: GameSettings
var _men: MenuMen
var _changed: Callable
var _photo: TextureRect
var _seat: Control
var _cards: Array[Card] = []
var _slots: Array[Card] = []
var _big: Label
var _help: Label
var _back: Button
var _back_key: Label
var _shown: int = 0
var _opened_at: int = 0
## Whose jersey the pictures show.
var _worn := Vector2i(-1, -1)


func build(settings: GameSettings, men: MenuMen, changed: Callable) -> void:
	_settings = settings
	_men = men
	_changed = changed
	UiKit.cover(self, Color8(11, 15, 23))
	_photo = UiKit.backdrop(self)
	_photo.modulate = Color(0.82, 0.82, 0.82)
	_seat = Control.new()
	_seat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_seat)
	UiKit.fade(self, Rect2(), Vector2.RIGHT, Vector2(0.45, 0), Color(UiKit.NIGHT, 0.95), Color(UiKit.NIGHT, 0.0), Vector2(0.72, 0))
	UiKit.fade(self, Rect2(), Vector2.DOWN, Vector2(0, 0.66), Color(UiKit.NIGHT, 0.0), Color(UiKit.NIGHT, 0.85))
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Cellies", 101, Rect2(LEFT, 52, 700, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_help = UiKit.placed(stage, "", 40, Rect2(LEFT, 158, 1010, 56), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in Celly.COUNT:
		_add_card(stage, i)
	for i: int in settings.cellies.size():
		_add_slot(stage, i)
	_big = UiKit.placed(stage, "", 130, Rect2(1119, 905, 734, 140), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	_back = UiKit.pill(stage, "Back", 43, Rect2(1713, 68, 140, 72), Color(0.12, 0.15, 0.20, 0.92), Color.WHITE)
	_back.pressed.connect(func() -> void: finished.emit())
	_back_key = UiKit.placed(stage, "", 38, Rect2(1553, 68, 150, 72), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)


func _add_card(stage: Control, i: int) -> void:
	var box := Rect2(Vector2(LEFT + i % COLUMNS * (CARD.x + GAP), TOP + i / COLUMNS * (CARD.y + GAP)), CARD)
	var card := Card.new()
	card.edge = UiKit.plate(stage, box.grow(5), UiKit.ICE, 0.05)
	card.plate = UiKit.plate(stage, box, RESTING, 0.05)
	card.photo = UiKit.picture(stage, null, Rect2(box.position + Vector2(10, 2), Vector2(CARD.x - 20, PHOTO)))
	card.name = UiKit.placed(stage, Celly.NAMES[i], 36, Rect2(box.position + Vector2(8, PHOTO), Vector2(CARD.x - 16, CARD.y - PHOTO)), Color.WHITE, UiKit.HEAVY)
	card.badge = UiKit.plate(stage, Rect2(box.position + Vector2(8, 8), Vector2(56, 48)), UiKit.GOLD, 0.05)
	card.key = UiKit.placed(stage, "", 36, Rect2(box.position + Vector2(8, 8), Vector2(56, 48)), UiKit.INK, UiKit.HEAVY)
	_cards.append(card)
	var button: Button = UiKit.clear_button(stage, Celly.NAMES[i], box)
	button.mouse_entered.connect(func() -> void:
		if not placing and Time.get_ticks_msec() - _opened_at > UiKit.SETTLE_MSEC:
			_go_to(i))
	button.pressed.connect(func() -> void:
		placing = false
		_go_to(i)
		accept())


func _add_slot(stage: Control, i: int) -> void:
	var box := Rect2(LEFT + i * (CARD.x + GAP), SLOT_TOP, CARD.x, SLOT_TALL)
	var slot := Card.new()
	slot.edge = UiKit.plate(stage, box.grow(5), UiKit.GOLD, 0.05)
	slot.plate = UiKit.plate(stage, box, RESTING, 0.05)
	slot.badge = UiKit.plate(stage, Rect2(box.position, Vector2(84, SLOT_TALL)), UiKit.GOLD, 0.05)
	slot.key = UiKit.placed(stage, "", 40, Rect2(box.position, Vector2(84, SLOT_TALL)), UiKit.INK, UiKit.HEAVY)
	slot.name = UiKit.placed(stage, "", 33, Rect2(box.position + Vector2(90, 0), Vector2(CARD.x - 94, SLOT_TALL)), Color.WHITE, UiKit.HEAVY)
	_slots.append(slot)
	var button: Button = UiKit.clear_button(stage, "Button %d" % (i + 1), box)
	button.mouse_entered.connect(func() -> void:
		if placing:
			slot_at = i
			refresh())
	button.pressed.connect(func() -> void:
		if placing:
			_put(i)
		else:
			_go_to(_settings.cellies[i] - 1))


func open() -> void:
	at = _settings.cellies[0] - 1
	placing = false
	_shown = 0
	_opened_at = Time.get_ticks_msec()
	_photo.texture = load(TeamSelect.rink_picture(_settings.team)) as Texture2D
	_men.sit(_seat)
	_men.open()
	name_keys()
	var wears := Vector2i(_settings.team, _settings.wear[0])
	if wears != _worn:
		_worn = wears
		await _men.take_pictures(_settings.team, _settings.dressed(0), func(kind: int, picture: Texture2D) -> void: _cards[kind - 1].photo.texture = picture)
		if not is_visible_in_tree():
			# He left before they were all taken.
			_worn = Vector2i(-1, -1)
			return
	refresh()


func close() -> void:
	_photo.texture = null
	_men.end_celly()
	_men.close()


func name_keys() -> void:
	_back_key.text = Pad.back_name()
	for i: int in _slots.size():
		_slots[i].key.text = _key_of(i)
		UiKit.shrink(_slots[i].key, 58.0, 40)
	refresh()


static func _key_of(slot: int) -> String:
	return Keys.fill("{celly_%d}" % (slot + 1))


func refresh() -> void:
	for i: int in _cards.size():
		var card: Card = _cards[i]
		var slot: int = _settings.cellies.find(i + 1)
		card.edge.visible = i == at
		(card.plate.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = PICKED if i == at else RESTING
		card.photo.modulate.a = 1.0 if i == at or slot >= 0 else 0.72
		card.badge.visible = slot >= 0
		card.key.visible = slot >= 0
		if slot >= 0:
			card.key.text = _key_of(slot)
			UiKit.shrink(card.key, 42.0, 36)
	for i: int in _slots.size():
		_slots[i].name.text = Celly.NAMES[_settings.cellies[i] - 1]
		UiKit.shrink(_slots[i].name, CARD.x - 98.0, 33)
		_slots[i].edge.visible = placing and (Pad.on or i == slot_at)
		(_slots[i].plate.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = PICKED if placing and i == slot_at and not Pad.on else RESTING
	_back.modulate.a = 1.0 if at == _cards.size() else 0.75
	UiKit.tint(_back, Color.WHITE if at == _cards.size() else Color(0.12, 0.15, 0.20, 0.92), UiKit.INK if at == _cards.size() else Color.WHITE, 40)
	if at < _cards.size():
		_big.text = Celly.NAMES[at]
		UiKit.shrink(_big, 734.0, 130)
	if placing:
		_help.text = "Push the D-pad the way you want it on" if Pad.on else "Which key? Press it, or click one below"
	else:
		_help.text = "Pick one with %s, then the D-pad way it goes on" % Pad.name_of(Pad.ACCEPT) if Pad.on else "Click one, or press the key you want it on"
	if at < _cards.size() and is_visible_in_tree() and _men.visible and not _men.is_busy() and _shown != at + 1:
		_shown = at + 1
		_men.show_celly(_settings.team, _settings.dressed(0), _shown)


func _go_to(to: int) -> void:
	if to == at:
		return
	at = to
	UiKit.tick()
	refresh()


func steer(way: Vector2i) -> void:
	if placing:
		if Pad.on:
			_put(WAYS.find(way))
		elif way.x != 0:
			slot_at = posmod(slot_at + way.x, _slots.size())
			UiKit.tick()
			refresh()
		return
	if at == _cards.size():
		# Back stands at the top right.
		_go_to(COLUMNS - 1 if way != Vector2i.UP else _cards.size() - 1)
		return
	var column: int = at % COLUMNS
	if way.x != 0:
		if way.x > 0 and column == COLUMNS - 1:
			_go_to(_cards.size())
		elif way.x > 0 or column > 0:
			_go_to(at + way.x)
	elif way.y < 0 and at < COLUMNS:
		_go_to(_cards.size())
	elif at + way.y * COLUMNS < _cards.size():
		_go_to(at + way.y * COLUMNS)


func accept() -> void:
	if at == _cards.size():
		clicked.emit()
		finished.emit()
	elif placing:
		_put(slot_at)
	else:
		placing = true
		slot_at = maxi(_settings.cellies.find(at + 1), 0)
		clicked.emit()
		refresh()


## On this button from now on. If it was on another, the two trade.
func _put(slot: int) -> void:
	_settings.put_celly(slot, at + 1)
	placing = false
	clicked.emit()
	_changed.call()
	refresh()


## True if he was choosing a button, and is not any more.
func cancel() -> bool:
	if not placing:
		return false
	placing = false
	refresh()
	return true


## The keys themselves, at any time. On a controller the D-pad moves about instead.
func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or at == _cards.size() or event.is_echo():
		return
	for i: int in _slots.size():
		if event.is_action_pressed("celly_%d" % (i + 1)):
			_put(i)
			get_viewport().set_input_as_handled()
			return
