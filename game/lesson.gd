class_name Lesson
extends Resource
## One move in the tutorial: what it says, where everyone starts, and what counts as doing it.

@export var title: String
## Shown as rows: a button, then what it does here. Keys.fill puts the real keys in.
@export var keys: PackedStringArray
@export var words: PackedStringArray
## The same for a controller, where it works differently.
@export var pad_words: PackedStringArray
## What Tutorial waits for.
@export var goal: StringName
## Where each skater starts, by id. Your team first.
@export var places: PackedVector2Array
## Who you play, and who starts with the puck.
@export var you: int
@export var holder: int
## Starts with a faceoff at centre ice instead of the places above.
@export var faceoff: bool
## The opponent skates between these. Empty means he stands still.
@export var foe_path: PackedVector2Array
## Share of full speed.
@export var foe_speed: float
## The opponent follows you instead.
@export var foe_chases: bool
