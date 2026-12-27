class_name Jersey
extends Resource
## A team's special jersey: its own colours and a picture woven into the cloth.

## What kit.gdshader draws on it.
enum Design { PLAIN, WAVES, SASH, FLAMES, PLAID, LIGHTNING, NIGHT_SKY, ICE, MOLTEN,
	HOOPS, SPOTS, ARGYLE, CAMO, CHECKERS, CHEVRONS, HALVES, BUBBLES }

@export var title: String
@export var design: Design
@export var main_colour: Color
@export var trim_colour: Color
@export var accent_colour: Color
## Only the design uses this one.
@export var second_colour: Color
@export var pants_colour: Color
@export var helmet_colour: Color
@export var glove_colour: Color
@export var print_colour: Color
@export var print_edge: Color
