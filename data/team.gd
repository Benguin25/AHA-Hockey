class_name TeamData
extends Resource
## A made-up team: names, colours and roster. How it plays comes from
## which side they shoot and how good each of them is.

const CORE: int = 9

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
## Its own building and goal horn.
@export var rink: RinkLook
@export var special: Jersey
## Filled in when the special jersey is worn.
@export var design: Jersey.Design = Jersey.Design.PLAIN
@export var second_colour: Color
@export var player_names: PackedStringArray
@export var player_numbers: PackedInt32Array
## Places on the roster of those who shoot left. Everybody else shoots right.
@export var lefties: PackedInt32Array
## Places of the defenders. The other skaters are forwards.
@export var backs: PackedInt32Array
## Six numbers for every skater in a row, as Skills.Skater orders them. After the skaters
## come the goalie and his backup, with three each. Worked out from a real season
## (tools/rate_league.py).
@export var skater_skills: PackedInt32Array
@export var goalie_skills: PackedInt32Array
@export var backup_skills: PackedInt32Array
## Faces of the created players on it, by place on the roster.
var faces: Dictionary[int, int] = {}
## "C" or "A" on the chest, by place on the roster.
var letters: Dictionary[int, String] = {}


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


## The men who play the most come first, and the team's ratings are their averages.
func offense() -> int:
	return _average(Skills.OFFENSE)


func defense() -> int:
	return _average(Skills.DEFENSE)


func goalie() -> int:
	return Skills.sum_up(goalie_skills, [Skills.Goalie.REFLEXES, Skills.Goalie.POSITION, Skills.Goalie.GLOVE])


## What the menus show: overall, offense, defense and goalie.
func shown_ratings() -> Array[int]:
	var scale: TeamScale = load("res://tuning/team_scale.tres") as TeamScale
	var made: Array[int] = [0, scale.shown(_exact(Skills.OFFENSE), 0), scale.shown(_exact(Skills.DEFENSE), 1), scale.shown(goalie(), 2)]
	made[0] = roundi((made[1] + made[2] + made[3]) / 3.0)
	return made


func _average(which: Array[int]) -> int:
	return roundi(_exact(which))


func _exact(which: Array[int]) -> float:
	var sum: float = 0.0
	var count: int = mini(skaters(), CORE)
	for man: int in count:
		sum += Skills.sum_up(skills_of(man), which)
	return sum / maxi(count, 1)


func face_of(man: int, usual: int) -> int:
	return faces.get(man, usual)


## A copy whose men can be changed. duplicate() alone would leave both with the same lists.
func own_copy() -> TeamData:
	var made: TeamData = duplicate() as TeamData
	made.player_names = player_names.duplicate()
	made.player_numbers = player_numbers.duplicate()
	made.lefties = lefties.duplicate()
	made.faces = faces.duplicate()
	made.letters = letters.duplicate()
	made.skater_skills = skater_skills.duplicate()
	made.goalie_skills = goalie_skills.duplicate()
	made.backup_skills = backup_skills.duplicate()
	return made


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


## Whoever has the highest skills. The first of them if some are as good.
func best_skater() -> int:
	var best: int = 0
	var most: int = -1
	for man: int in skaters():
		var all: int = 0
		for skill: int in skills_of(man):
			all += skill
		if all > most:
			most = all
			best = man
	return best
