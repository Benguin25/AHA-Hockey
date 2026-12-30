class_name RulePreset
extends Resource
## Saved slider positions with a name, such as Arcade.

@export var words: String
## How much the referee calls, 0 to 100.
@export var refs: int
## Shooting it over the glass is a penalty, and so are hits after the whistle, as MatchConfig.LateHits.
@export var glass_penalty: bool
@export var late_hits: int
## Powerups are on, and how much goofy stuff goes on, 0 to 100.
@export var powerups: bool
@export var chaos: int
## One position for each of tuning/sliders.tres, in the same order.
@export var picks: Array[int]
