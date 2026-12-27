class_name SeasonTuning
extends Resource
## How a season is laid out, and how games nobody plays are worked out.

## How many games you can pick when a season starts.
@export var lengths: PackedInt32Array = [10, 20, 41, 82]
@export var playoff_teams: int = 16
## Wins that take a playoff series.
@export var series_wins: int = 2
@export var first_year: int = 2026
@export var first_month: int = 10
@export var first_day: int = 6
## Days from one game to the next, over and over.
@export var gaps: PackedInt32Array = [2, 2, 3]
## Days off before the playoffs start.
@export var playoff_rest: int = 4
@export var win_points: int = 2
@export var late_loss_points: int = 1
## Goals an average team scores against another one.
@export var goals: float = 3.0
## How much one rating point more than the average team is worth in goals.
@export var rating_worth: float = 0.02
## How much of keeping goals out is the goalie, the rest being the defense.
@export var goalie_share: float = 0.6
## The home team's goals are multiplied by this, the other's divided.
@export var home_edge: float = 1.05
