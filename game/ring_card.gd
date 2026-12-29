class_name RingCard
extends Control
## A friend invites you, or wants to join you. Comes up over any screen, but never over a game.

signal said(yes: bool)

const BOX := Rect2(1190, 40, 680, 270)

var _crest: TextureRect
var _title: Label
var _words: Label
var _yes: Button
var _no: Button


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var stage: Control = UiKit.stage(self)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back: Panel = UiKit.round_off(UiKit.plate(stage, BOX, Color(0.031, 0.047, 0.086, 0.98), 0.0), 14)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	var edge: StyleBoxFlat = back.get_theme_stylebox("panel") as StyleBoxFlat
	edge.border_width_left = 12
	edge.border_color = UiKit.ICE
	edge.shadow_color = Color(0, 0, 0, 0.6)
	edge.shadow_size = 30
	_crest = UiKit.picture(stage, null, Rect2(1226, 66, 104, 104))
	_title = UiKit.placed(stage, "", 50, Rect2(1352, 62, 490, 60), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_words = UiKit.placed(stage, "", 32, Rect2(1352, 122, 490, 44), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_yes = UiKit.pill(stage, "", 38, Rect2(1226, 204, 300, 76), Color.WHITE, UiKit.INK, 10)
	_no = UiKit.pill(stage, "Not now", 38, Rect2(1542, 204, 300, 76), Color(1, 1, 1, 0.14), Color.WHITE, 10)
	_yes.pressed.connect(func() -> void: said.emit(true))
	_no.pressed.connect(func() -> void: said.emit(false))


func refresh(ring: Online.Ring) -> void:
	if ring == null:
		visible = false
		return
	var who: Friend = ring.who
	_crest.texture = League.club(who.club).crest
	_title.text = "%s wants to join you" % who.name if ring.asks else "%s invited you" % who.name
	UiKit.shrink(_title, 490, 50)
	_words.text = "You host, and a lobby opens." if ring.asks else "%d of %d in the lobby" % [who.people, Link.MOST_PEOPLE]
	name_keys(ring.asks)
	visible = true


func name_keys(asks: bool) -> void:
	_yes.text = "%s   %s" % [Pad.name_of(JOY_BUTTON_Y) if Pad.on else "Y", "Accept" if asks else "Join"]
	_no.text = "%s   Not now" % (Pad.name_of(JOY_BUTTON_X) if Pad.on else "X")
