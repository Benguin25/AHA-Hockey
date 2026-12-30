class_name PickPage
extends Control
## Before a tournament with your own teams: everybody picks one, side by side.

signal clicked
signal club_wanted(club: int)
signal go_pressed
signal back_pressed

const WIDE: float = 432.0
const NEXT: float = 451.0
const LEFT: float = 67.0
const TOP: float = 190.0
const TALL: float = 690.0
const FOOT: float = 996.0
const GREY := Color(0.16, 0.19, 0.24, 0.92)

var _link: Link
var _sheet: Control
var _title: Label
var _status: Label
var _go: Button
var _back: Button
var _less: Button
var _more: Button
var _foot: Control


func build() -> void:
	UiKit.cover(self, MenuBoxes.BACK)
	var stage: Control = UiKit.stage(self)
	_title = UiKit.placed(stage, "Pick your team", 101, Rect2(LEFT, 44, 1100, 104), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stage.add_child(_sheet)
	_status = UiKit.placed(stage, "", 38, Rect2(LEFT, 905, 1100, 60), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_go = UiKit.pill(stage, "Ready", 56, Rect2(1533, 892, 320, 88), Color.WHITE, UiKit.INK, 10)
	_go.pressed.connect(accept)
	_back = UiKit.pill(stage, "Back", 43, Rect2(1713, 60, 140, 72), GREY, Color.WHITE)
	_back.pressed.connect(func() -> void: back_pressed.emit())
	_less = UiKit.pill(stage, "\u2039", 60, Rect2(0, 0, 70, 90), GREY, Color.WHITE)
	_less.pressed.connect(change.bind(-1))
	_more = UiKit.pill(stage, "\u203a", 60, Rect2(0, 0, 70, 90), GREY, Color.WHITE)
	_more.pressed.connect(change.bind(1))
	_less.accessibility_name = "Team before"
	_more.accessibility_name = "Next team"
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_foot)


func open(link: Link) -> void:
	_link = link
	refresh()
	name_keys()


func close() -> void:
	pass


func hosting() -> bool:
	return _link is HostLink


func can_go() -> bool:
	return not hosting() or _link.others().all(func(who: Person) -> bool: return who.stage == Link.Stage.READY)


func refresh() -> void:
	for child: Node in _sheet.get_children():
		child.queue_free()
	if _link == null or _link.night == null:
		return
	var night: Night = _link.night
	var middle := HORIZONTAL_ALIGNMENT_CENTER
	for i: int in _link.people.size():
		var who: Person = _link.people[i]
		var man: Night.Man = night.man_at(who.place)
		if man == null or man.club == Night.NOBODY:
			continue
		var x: float = LEFT + i * NEXT
		var you: bool = who == _link.myself
		var kit: TeamData = League.club(man.club)
		UiKit.plate(_sheet, Rect2(x, TOP, WIDE, TALL), Color(UiKit.ICE, 0.28) if you else Color(1, 1, 1, 0.07), 0.0)
		UiKit.shrink(UiKit.placed(_sheet, Menu.plain(who.title()), 60, Rect2(x, TOP + 16, WIDE, 76), Color.WHITE, UiKit.HEAVY, middle), WIDE - 40, 60)
		UiKit.picture(_sheet, kit.crest, Rect2(x + WIDE * 0.5 - 130, TOP + 116, 260, 260))
		UiKit.placed(_sheet, kit.city, 36, Rect2(x, TOP + 396, WIDE, 46), UiKit.SOFT, UiKit.BOLD, middle)
		UiKit.shrink(UiKit.placed(_sheet, kit.nickname, 64, Rect2(x, TOP + 436, WIDE, 78), Color.WHITE, UiKit.HEAVY, middle), WIDE - 40, 64)
		UiKit.placed(_sheet, "Overall %d" % kit.shown_ratings()[0], 38, Rect2(x, TOP + 520, WIDE, 48), UiKit.SOFT, UiKit.BOLD, middle)
		var fine: bool = who.place == 0 or who.stage == Link.Stage.READY
		UiKit.placed(_sheet, "Host" if who.place == 0 else "Ready" if fine else "Picking", 40, Rect2(x, TOP + 606, WIDE, 54), UiKit.GREEN if fine else UiKit.SOFT, UiKit.HEAVY, middle)
		if you:
			_less.position = Vector2(x + 8, TOP + 200)
			_more.position = Vector2(x + WIDE - 78, TOP + 200)
	var ready: bool = _link.myself.stage == Link.Stage.READY
	_go.text = "Start" if hosting() else "Not ready" if ready else "Ready"
	_go.modulate.a = 1.0 if can_go() else 0.4
	var slow := PackedStringArray()
	for who: Person in _link.others():
		if who.place > 0 and who.stage != Link.Stage.READY:
			slow.append(Menu.plain(who.title()))
	_status.text = "%d teams, %s. " % [night.many, "one game a round" if night.needed == 1 else SeasonPage.series_words(night.needed).to_lower()] \
		+ ("Everybody is ready." if slow.is_empty() and hosting() else "Waiting for %s." % (Link.list_names(slow) if not slow.is_empty() else "the host") if hosting() or ready else "")


func change(way: int) -> void:
	if _link != null and _link.night != null and _link.night.man_at(_link.myself.place) != null:
		UiKit.tick()
		club_wanted.emit(_link.night.next_free(_link.myself.place, way))


func swap_league() -> void:
	if _link != null and _link.night != null and _link.night.man_at(_link.myself.place) != null:
		UiKit.tick()
		club_wanted.emit(_link.night.other_league(_link.myself.place))


func steer(way: Vector2i) -> void:
	if way.x != 0:
		change(way.x)


func accept() -> void:
	if _link != null and can_go():
		clicked.emit()
		go_pressed.emit()


func name_keys() -> void:
	for child: Node in _foot.get_children():
		child.queue_free()
	if _link == null:
		return
	var x: float = UiKit.hint(_foot, FOOT, LEFT, "\u2190 \u2192", "Change team")
	if _link.night != null and _link.night.field == Night.Field.MIXED:
		x = UiKit.hint(_foot, FOOT, x, Pad.name_of(Pad.TRIGGER + JOY_AXIS_TRIGGER_RIGHT) if Pad.on else "L", "Other league", swap_league)
	x = UiKit.hint(_foot, FOOT, x, Pad.name_of(Pad.ACCEPT) if Pad.on else "Enter", "Start" if hosting() else "Ready", accept)
	UiKit.hint(_foot, FOOT, x, Pad.back_name(), "Back", func() -> void: back_pressed.emit())
