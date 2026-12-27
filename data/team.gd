class_name TeamData
extends Resource
## A made-up team: names, colours and roster. How it plays comes from
## which side they shoot and how good each of them is.

@export var city: String
@export var nickname: String
## Three letters for the score bug.
@export var short_name: String
@export var main_colour: Color
@export var trim_colour: Color
@export var accent_colour: Color
@export var pants_colour: Color
@export var helmet_colour: Color
@export var glove_colour: Color
## Colour of the name and number on the back, and of the edge round them.
@export var print_colour: Color
@export var print_edge: Color
## Reads on a dark background: score bug, ribbon boards, seats.
@export var brand_colour: Color
## The light on it in the menus.
@export var glow_colour := Color.WHITE
@export var crest: Texture2D
@export var special: Jersey
## Filled in when the special jersey is worn.
@export var design: Jersey.Design = Jersey.Design.PLAIN
@export var second_colour: Color
@export var player_names: PackedStringArray
@export var player_numbers: PackedInt32Array
## Places on the roster of those who shoot left. Everybody else shoots right.
@export var lefties: PackedInt32Array
## Six numbers for every skater in a row, as Skills.Skater orders them, and three for
## the goalie, who is the last man. Worked out from a real season (tools/rate_league.py).
@export var skater_skills: PackedInt32Array
@export var goalie_skills: PackedInt32Array
## Faces of the created players on it, by place on the roster.
var faces: Dictionary[int, int] = {}


func skaters() -> int:
	return skater_skills.size() / Skills.NAMES.size()


func skills_of(man: int) -> PackedInt32Array:
	var wide: int = Skills.NAMES.size()
	return skater_skills.slice(man * wide, (man + 1) * wide)


func all_skills() -> Array[PackedInt32Array]:
	var all: Array[PackedInt32Array] = []
	for man: int in skaters():
		all.append(skills_of(man))
	return all


## The team's ratings are the averages of its players.
func offense() -> int:
	return _average(Skills.OFFENSE)


func defense() -> int:
	return _average(Skills.DEFENSE)


func goalie() -> int:
	return Skills.sum_up(goalie_skills, [Skills.Goalie.REFLEXES, Skills.Goalie.POSITION, Skills.Goalie.GLOVE])


func _average(which: Array[int]) -> int:
	var sum: float = 0.0
	for man: int in skaters():
		sum += Skills.sum_up(skills_of(man), which)
	return roundi(sum / maxi(skaters(), 1))


func face_of(man: int, usual: int) -> int:
	return faces.get(man, usual)


## Puts a created player in this place. If a teammate wears his number, that one takes the
## number of the man who left.
func sign_up(man: int, player: CreatedPlayer) -> void:
	var taken: int = player_numbers.find(player.number)
	if taken >= 0:
		player_numbers[taken] = player_numbers[man]
	player_names[man] = player.name
	player_numbers[man] = player.number
	if man in lefties and not player.left:
		lefties.remove_at(lefties.find(man))
	elif player.left and man not in lefties:
		lefties.append(man)
	faces[man] = player.face
	for i: int in player.skills.size():
		skater_skills[man * player.skills.size() + i] = player.skills[i]
