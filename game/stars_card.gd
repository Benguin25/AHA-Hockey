class_name StarsCard
extends CanvasLayer
## The three stars after a game: the best goal or hit of it, and then their names as they skate out.

const CARD := Vector2(560, 176)
const TOP: float = 792.0
const NAMES: Array[String] = ["1st star", "2nd star", "3rd star"]
## What is said about a man, in this order, as far as there is room.
const SAID: Array[Array] = [["goal", "goal", "goals"], ["assist", "assist", "assists"], ["save", "save", "saves"], ["smash", "huge hit", "huge hits"], ["hit", "hit", "hits"], ["steal", "steal", "steals"], ["block", "block", "blocks"]]

var _stage: Control
var _root: Control
var _title: Label
## One for each star, best first.
var _plates: Array[Control] = []
var stars: Array[Vector2i] = []


func build() -> void:
	visible = false
	layer = 5
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)


## What he did, in a few words.
static func told(did: Dictionary) -> String:
	var words := PackedStringArray()
	for one: Array in SAID:
		var many: int = int(did.get(one[0], 0))
		if many > 0 and words.size() < 3:
			words.append("%d %s" % [many, one[1] if many == 1 else one[2]])
	return ", ".join(words) if not words.is_empty() else "Solid all night"


## Nobody is named yet.
func open(best: Array[Vector2i], stats: MatchStats) -> void:
	stars = best
	_plates.clear()
	for child: Node in _root.get_children():
		child.queue_free()
	UiKit.fade(_root, Rect2(), Vector2.DOWN, Vector2(0, 0.55), Color(UiKit.NIGHT, 0.0), Color(UiKit.NIGHT, 0.95))
	_stage = UiKit.stage(_root)
	_title = UiKit.placed(_stage, "Three stars", 92, Rect2(70, TOP - 118, 900, 104), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in stars.size():
		var kit: TeamData = League.team(stars[i].x)
		var goalie: bool = stars[i].y == MatchStats.GOALIE
		var all := Control.new()
		all.mouse_filter = Control.MOUSE_FILTER_IGNORE
		all.visible = false
		_stage.add_child(all)
		_plates.append(all)
		var at := Vector2(70 + i * (CARD.x + 50), TOP)
		UiKit.round_off(UiKit.plate(all, Rect2(at, CARD), Color(0.03, 0.045, 0.09, 0.94), 0.0), 10)
		UiKit.plate(all, Rect2(at + Vector2(0, 12), Vector2(8, CARD.y - 24)), UiKit.GOLD, 0.0)
		UiKit.picture(all, kit.crest, Rect2(at + Vector2(24, 24), Vector2(128, 128)))
		UiKit.placed(all, NAMES[i], 30, Rect2(at + Vector2(172, 16), Vector2(370, 38)), UiKit.GOLD, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
		var name: String = kit.nickname + " goalie" if goalie else "%s  #%d" % [kit.player_names[stars[i].y], kit.player_numbers[stars[i].y]]
		UiKit.shrink(UiKit.placed(all, name, 52, Rect2(at + Vector2(172, 54), Vector2(370, 60)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT), 370, 52)
		UiKit.shrink(UiKit.placed(all, told(stats.men.get(stars[i], {})), 34, Rect2(at + Vector2(172, 114), Vector2(370, 44)), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT), 370, 34)
	visible = true


## Over the best goal or hit of the game, before they come out.
func show_clip() -> void:
	_title.text = "Best moment of the game"
	_title.position.y = TOP + 60


## He comes onto the ice now.
func reveal(which: int) -> void:
	_title.text = "Three stars"
	_title.position.y = TOP - 118
	_plates[which].visible = true


func close() -> void:
	visible = false
