class_name AiLevel
extends Resource
## What separates Rookie, Pro and All-Star. Skating speed is not in here on
## purpose: nobody gets to cheat.

@export var title: String
@export_group("Goalie")
## Seconds behind the play his eyes are.
@export_range(0.02, 0.6, 0.005) var goalie_reaction: float
@export_range(0.5, 12, 0.1) var goalie_speed: float
@export_range(0.5, 15, 0.1) var goalie_hand_speed: float
## Typical misjudgement of where a shot is going, in metres.
@export_range(0, 0.5, 0.005) var goalie_read_error: float
## Typical distance he is off the perfect spot, in metres.
@export_range(0, 0.6, 0.005) var goalie_position_error: float
## Extra seconds when someone blocks his view.
@export_range(0, 0.5, 0.005) var goalie_screen_delay: float
