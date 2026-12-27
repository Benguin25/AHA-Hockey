class_name ProTuning
extends Resource
## Every number of Be a Pro: growing, grades, the coach's trust, contracts and trades.

@export_group("The rookie")
## What he starts with in all six skills together. An average player has 450.
@export var start_points: int
## Extra points for being picked first in the draft, down to none for the last pick.
@export var top_pick_points: int
@export var draft_picks: int
## Extra trust from the coach for being picked first.
@export var top_pick_trust: float
## How good everybody else at the tryout is.
@export var prospect_skill: int
@export var prospect_spread: int

@export_group("Growing")
## Points for a game with a grade in the middle, and more or less for every point of grade.
@export var game_points: float
@export var grade_points: float
## A game you did not play yourself is worth this share.
@export var sim_share: float
## A season this long is worth exactly that. Points a game shrink in longer ones, by this power.
@export var par_season: float
@export var season_power: float
## A skill at this level or more costs this much for one more.
@export var price_from: PackedInt32Array
@export var price: PackedInt32Array

@export_group("Grades")
## The middle, and the least needed for each letter of LETTERS.
@export var middle: float
@export var letters: PackedInt32Array
## Seconds of ice time a full game is judged on. With less, every play counts for more.
@export var par_ice: float
@export var least_ice: float
## Points for what he does: which grade (0 offense, 1 defense, 2 team play) and how much.
@export var worth: Dictionary[String, Vector2]
## A shift that goes this long after the coach called costs him, once a shift.
@export var late_after: float

@export_group("The coach")
## Trust runs from 0 to 100. Where it starts, and what one point of grade does to it.
@export var start_trust: float
@export var trust_step: float
## Trust that gets him on each line but the last (forwards, then defense), and how far it has to fall below that
## before he loses the spot.
@export var line_trust: PackedInt32Array
@export var pair_trust: PackedInt32Array
@export var line_slack: int
## Teammates like him this much at the start, and it moves by this for every point of team play.
@export var start_mates: float
@export var mates_step: float
@export var start_fans: float
@export var goal_worth: float

@export_group("Slumps")
## The grade is a slump below this, over this many games in a row.
@export var slump_grade: float
@export var slump_games: int
## In one, he may be traded after any game. With no trust left at all he is cut.
@export var trade_chance: float
@export var cut_trust: float
## Trust at a new team.
@export var new_team_trust: float

@export_group("Contracts")
@export var rookie_years: int
@export var most_years: int
@export var offers: int
## Joke money: a rookie's pay in thousands a season, and how much overall, form and fans add.
@export var least_pay: float
@export var pay_growth: float
@export var pay_fans: float

@export_group("Games you do not play")
## Goals and assists a game for an average man on the second line, by position.
@export var sim_goals: PackedFloat32Array
@export var sim_assists: PackedFloat32Array
@export var line_worth: PackedFloat32Array
@export var skill_worth: float
@export var sim_grade_spread: float
@export var sim_grade_skill: float

@export_group("Between games")
@export var story_chance: float
@export var task_count: int
