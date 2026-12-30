class_name PictureBox
extends Control
## A picture with a word on it to click. The one you point at pops out with a white edge.

signal pointed
signal pressed

const PICTURES := "res://assets/menu/"
const POP: float = 1.07
## A big one would cover its neighbours.
const BIG_POP: float = 1.02
const BIG: float = 800.0
const POP_TIME: float = 0.2
const DIM := Color(0.8, 0.8, 0.8)
const EDGE: float = 7.0

var _edge: Panel
var _photo: TextureRect
## The words, and how high they usually are.
var _words: Array[Label] = []
var _heights: Array[float] = []


## Under the word there is room for a line of help.
func build(words: String, picture: String, box: Rect2, letters: int, help: String = "") -> void:
	position = box.position
	size = box.size
	pivot_offset = box.size * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var whole := Rect2(Vector2.ZERO, box.size)
	_edge = UiKit.plate(self, whole.grow(EDGE), Color.WHITE, 0.0)
	var white: StyleBoxFlat = _edge.get_theme_stylebox("panel") as StyleBoxFlat
	white.shadow_color = Color(0, 0, 0, 0.7)
	white.shadow_size = 44
	white.shadow_offset = Vector2(0, 20)
	_photo = UiKit.picture(self, load(PICTURES + picture + ".jpg") as Texture2D, whole)
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	UiKit.fade(self, whole, Vector2.DOWN, Vector2(0, 0.54 if help == "" else 0.3), Color(0, 0.015, 0.055, 0.0), Color(0, 0.015, 0.055, 0.92))
	var high: float = letters * 1.05
	var below: float = 26.0 if help == "" else 88.0
	_words.append(UiKit.placed(self, words, letters, Rect2(29, box.size.y - below - high, box.size.x - 40, high), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
	if help != "":
		_words.append(UiKit.placed(self, help, 34, Rect2(32, box.size.y - 84, box.size.x - 40, 52), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT))
	for label: Label in _words:
		_heights.append(label.position.y)
	var button: Button = UiKit.clear_button(self, words, whole)
	button.mouse_entered.connect(func() -> void: pointed.emit())
	button.pressed.connect(func() -> void: pressed.emit())


## A wide box cuts a lot off a tall picture: this is how far down it starts, 0 to 1.
func show_from(top: float) -> void:
	var whole: Texture2D = _photo.texture
	var cut := AtlasTexture.new()
	cut.atlas = whole
	var high: float = whole.get_width() * size.y / size.x
	cut.region = Rect2(0, minf(top * whole.get_height(), whole.get_height() - high), whole.get_width(), high)
	_photo.texture = cut


## Makes room for something under the words.
func lift(by: float) -> void:
	for i: int in _words.size():
		_words[i].position.y = _heights[i] - by


func light(on: bool, at_once: bool = false) -> void:
	z_index = 1 if on else 0
	_edge.visible = on
	var big: float = 1.0 if not on else BIG_POP if size.x > BIG else POP
	var tint: Color = Color.WHITE if on else DIM
	if at_once:
		scale = Vector2.ONE * big
		_photo.modulate = tint
		return
	var grow: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_property(self, "scale", Vector2.ONE * big, POP_TIME)
	grow.tween_property(_photo, "modulate", tint, POP_TIME).set_trans(Tween.TRANS_LINEAR)
