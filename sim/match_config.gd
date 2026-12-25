class_name MatchConfig
extends Resource
## Who is on the ice. Team size is data: nothing else may assume a number.

@export var skaters_team_0: int
@export var skaters_team_1: int
## Gap between skaters lined up on the same team at the start.
@export var line_spacing: float
## How far behind centre each team starts.
@export var start_back: float
@export var goalies: bool
## 0 periods is practice: no clock, no faceoffs.
@export var periods: int
@export var period_seconds: float
## Overtime is this many times the period length. 0 turns it off.
@export var overtime_factor: float
