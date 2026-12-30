class_name SongCard
extends CanvasLayer
## The name of the song behind the menus, with a button for the next one. It stays on the
## main screen, and shows for a few seconds on the others.

signal skipped

const BOX := Rect2(1254, 40, 386, 96)
## On the main screen, between the name of the game and your friends.
const MAIN_X: float = 252.0
const SHOWN_FOR: float = 6.0
const SLIDE: float = 0.35
const UP: float = 190.0

var _card: Control
var _title: Label
var _artist: Label
var _next: Button
var _left: float = 0.0
var _out: float = 0.0


func _ready() -> void:
	# On top of the menu.
	layer = 6
	visible = false
	var stage: Control = UiKit.stage(_page())
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.position = BOX.position
	stage.add_child(_card)
	UiKit.plate(_card, Rect2(Vector2.ZERO, BOX.size), Color(0.07, 0.09, 0.13, 0.94), 0.0).mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.plate(_card, Rect2(0, 0, 7, BOX.size.y), UiKit.ICE, 0.0).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = UiKit.placed(_card, "", 42, Rect2(24, 6, 226, 50), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_artist = UiKit.placed(_card, "", 30, Rect2(24, 52, 226, 38), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	for words: Label in [_title, _artist]:
		words.clip_text = true
	_next = UiKit.pill(_card, "", 32, Rect2(256, 20, 118, 56), Color(0.18, 0.22, 0.29), Color.WHITE)
	_next.accessibility_name = "Next song"
	_next.pressed.connect(func() -> void: skipped.emit())


func _page() -> Control:
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	return page


func show_song(song: Song) -> void:
	_title.text = song.title
	_artist.text = song.artist
	UiKit.shrink(_title, 220.0, 42)
	UiKit.shrink(_artist, 220.0, 30)
	_left = SHOWN_FOR
	show_key()


## The button says which key does the same.
func show_key() -> void:
	_next.text = Keys.fill("Skip  {next_song}")
	Hud._fit(_next, 104.0, 32)


## Once a frame. stays is for a screen with room for it all the time, hidden for one with none.
func follow(in_menu: bool, stays: bool, hidden: bool, dt: float) -> void:
	_left = maxf(_left - dt, 0.0)
	var out: bool = in_menu and not hidden and (stays or _left > 0.0)
	_out = move_toward(_out, float(out), dt / SLIDE) if in_menu else 0.0
	visible = _out > 0.0
	if in_menu and not hidden:
		_card.position.x = MAIN_X if stays else BOX.position.x
	_card.position.y = BOX.position.y - UP * (1.0 - smoothstep(0.0, 1.0, _out))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"next_song") and not get_viewport().gui_get_focus_owner() is LineEdit:
		skipped.emit()
		get_viewport().set_input_as_handled()
