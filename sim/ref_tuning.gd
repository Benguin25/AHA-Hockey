class_name RefTuning
extends Resource
## Be a Ref: how long you have, how you are graded, and how the career goes.

@export_group("On the ice")
## Seconds after a foul in which the whistle still counts for it.
@export var call_window: float
## Seconds to say what it was before it counts as a whistle for nothing.
@export var answer_time: float
## Seconds until you can blow again.
@export var whistle_wait: float
## A player this much faster than you, in m/s, knocks you over. Seconds you lie there, and
## seconds you are left alone after that.
@export var knock_speed: float
@export var down_time: float
@export var safe_time: float
## After a wrong call: how many come to yell at you, how close, how long, and how
## many wrong ones it takes until they shove you over.
@export var angry_men: int
@export var angry_gap: float
@export var angry_time: float
@export var shove_after: int
## How far off your feet a shove or a hit sends you, as a share of his speed.
@export var knock_push: float

## The players' sticks are this many times as careless as usual, so there is something to call.
@export var foul_factor: float
## How often in a second a man goes for whoever is next to him, puck or not.
@export var hot_heads: float

@export_group("Being asked")
## Seconds between the play and the question, and at least between two questions.
@export var ask_delay: float
@export var ask_gap: float
## How many of the clean hits you are asked about, and of the clean zone entries and clears.
@export_range(0, 1, 0.01) var ask_clean: float
@export_range(0, 1, 0.01) var ask_close: float
## Metres from the blue line that make a clean entry a close one.
@export var close_line: float

@export_group("Grade")
## A quiet game starts with this many good calls and this many bad ones.
@export var start_good: float
@export var start_bad: float
## What a wrong call and a missed one cost, next to a right one.
@export var wrong_weight: float
@export var missed_weight: float
## Percent from which it is an A, B, C and D. Less is an F.
@export var letters: PackedInt32Array

@export_group("Career")
## Percent that counts as a good game, and below which it is a bad one.
@export var good_game: int
@export var bad_game: int
## Good games in a row of jobs before the next step up, one for each step.
@export var games_to_move: PackedInt32Array
## Bad games on one step before you drop, and all together before you are fired.
@export var bad_to_drop: int
@export var bad_to_fire: int
## For each step: skaters a side, minutes a period, and which computer level plays.
@export var step_sizes: PackedInt32Array
@export var step_minutes: PackedInt32Array
@export var step_levels: PackedInt32Array
