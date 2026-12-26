class_name FaceToFace
extends Control
## A man from each team in his own rink, with giant scores above them and room in
## the dark middle for whatever the screen is about. The home team is on the left.

var _photos: Array[TextureRect] = []
var _scores: Array[Label] = []
var _names: Array[Label] = []
var _men: MenuMen
var _slot: Control


## Returns the stage to put the rest of the screen on.
func build(men: MenuMen) -> Control:
	_men = men
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.cover(self, Color8(11, 14, 21))
	for left: bool in [false, true]:
		var photo: TextureRect = UiKit.backdrop(self)
		if left:
			var half := ShaderMaterial.new()
			half.shader = load("res://game/shaders/left_half.gdshader") as Shader
			photo.material = half
		_photos.append(photo)
	_slot = Control.new()
	_slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_slot)
	UiKit.fade(self, Rect2(), Vector2.DOWN, Vector2(0, 0.76), Color(UiKit.NIGHT, 0.0), Color(UiKit.NIGHT, 0.85))
	# The middle is dark, so words read whatever the rink looks like.
	var stage: Control = UiKit.stage(self)
	var none := Color(UiKit.NIGHT, 0.0)
	var dark := Color(UiKit.NIGHT, 0.86)
	UiKit.fade(stage, Rect2(480, -200, 180, 1480), Vector2.RIGHT, Vector2.ZERO, none, dark)
	UiKit.plate(stage, Rect2(660, -200, 600, 1480), dark, 0.0)
	UiKit.fade(stage, Rect2(1260, -200, 180, 1480), Vector2.RIGHT, Vector2.ZERO, dark, none)
	for i: int in 2:
		var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		var x: float = 67.0 if i == 0 else 1253.0
		_scores.append(UiKit.placed(stage, "", 230, Rect2(x, 24, 600, 226), Color.WHITE, UiKit.HEAVY, align))
		_names.append(UiKit.placed(stage, "", 62, Rect2(x, 246, 600, 66), Color.WHITE, UiKit.HEAVY, align))
	return stage


## The teams that play now. No score in a game that does not count.
func open(score: Array[int]) -> void:
	for i: int in 2:
		var side: int = League.now.home if i == 0 else 1 - League.now.home
		_photos[1 - i].texture = load(TeamSelect.rink_picture(League.now.clubs[side])) as Texture2D
		_men.dress(i, League.now.clubs[side], League.now.wear[side] as League.Wear)
		_scores[i].text = str(score[side]) if not score.is_empty() else ""
		_names[i].text = League.team(side).nickname
	_men.sit(_slot)
	_men.open()


func close() -> void:
	_men.close()
	for photo: TextureRect in _photos:
		photo.texture = null
