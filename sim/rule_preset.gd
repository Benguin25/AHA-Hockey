class_name RulePreset
extends Resource
## Saved slider positions with a name, such as Arcade.

@export var words: String
## How much the referee calls, as GameSettings.REFS.
@export var refs: int
## One position for each of tuning/sliders.tres, in the same order.
@export var picks: Array[int]
