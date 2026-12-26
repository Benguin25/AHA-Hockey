class_name TeamData
extends Resource
## A made-up team: names, colours and roster. Only which side they shoot affects how it plays.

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
@export var crest: Texture2D
@export var special: Jersey
## Filled in when the special jersey is worn.
@export var design: Jersey.Design = Jersey.Design.PLAIN
@export var second_colour: Color
@export var player_names: PackedStringArray
@export var player_numbers: PackedInt32Array
## Places on the roster of those who shoot left. Everybody else shoots right.
@export var lefties: PackedInt32Array
