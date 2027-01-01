class_name WaitPage
extends Control
## A friend who is in waits here while the host picks what to play. It is the host's main screen:
## the picture the host points at stands out, and everybody who is in is along the top.

signal leave_pressed

const PANEL := Color(0.031, 0.047, 0.086, 0.98)
const CARD := Rect2(520, 850, 880, 108)
const LEAVE_WIDE: float = 210.0

var _boxes: MenuBoxes
var _words: Label
var _leave: Button


func build() -> void:
	_boxes = MenuBoxes.new()
	_boxes.waiting = true
	_boxes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_boxes)
	_boxes.build()
	# Nothing of it can be pressed.
	var over: ColorRect = UiKit.cover(self, Color(0, 0, 0, 0))
	over.mouse_filter = Control.MOUSE_FILTER_STOP
	var stage: Control = UiKit.stage(self)
	stage.z_index = 9
	UiKit.round_off(UiKit.plate(stage, CARD, PANEL, 0.0), 14)
	Spinner.put(stage, CARD.position + Vector2(58, CARD.size.y * 0.5), 46)
	_words = UiKit.placed(stage, "", 46, Rect2(CARD.position + Vector2(104, 0), Vector2(CARD.size.x - 104 - LEAVE_WIDE - 36, CARD.size.y)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_leave = UiKit.pill(stage, "Leave", 38, Rect2(CARD.end - Vector2(LEAVE_WIDE + 20, 88), Vector2(LEAVE_WIDE, 68)), Color.WHITE, UiKit.INK, 10)
	_leave.pressed.connect(func() -> void: leave_pressed.emit())


func refresh(online: Online, star: CreatedPlayer) -> void:
	var link: Link = online.link()
	var here: Array[Person] = [link.myself]
	here.append_array(link.others())
	_boxes.show_people(here, [], Menu.plain(link.myself.title()), star)
	if online.setup() != null:
		_boxes.watch(online.setup().box as MenuBoxes.Box)
	var host: String = link.people[0].title()
	_words.text = online.status.replace("\n", " ").replace(host, Menu.plain(host)).trim_suffix(".")
	UiKit.shrink(_words, _words.size.x, 46)


func accept() -> void:
	leave_pressed.emit()


func steer(_way: Vector2i) -> void:
	pass
