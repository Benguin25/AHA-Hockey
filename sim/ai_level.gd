class_name AiLevel
extends Resource
## What separates Rookie, Pro and All-Star. Skating speed is not in here on
## purpose: nobody gets to cheat.

@export var title: String
@export_group("Skaters")
## Seconds between decisions.
@export_range(0.05, 1.5, 0.01) var think_time: float
## How badly he misjudges which option is best.
@export_range(0, 0.5, 0.005) var judgement_error: float
## Typical miss when picking a spot on the net, in metres.
@export_range(0, 1.5, 0.01) var shot_aim_error: float
## How often he is ready to hit a good pass first time.
@export_range(0, 1, 0.01) var one_timer_chance: float
## Tries per second when in range.
@export_range(0, 10, 0.1) var poke_rate: float
@export_range(0, 10, 0.1) var lift_rate: float
@export_range(0, 10, 0.1) var check_rate: float
## How often he dekes when someone is on him, per second.
@export_range(0, 5, 0.1) var deke_rate: float
## How loosely he covers his man. 1 is normal.
@export_range(0.3, 4, 0.05) var cover_gap: float
## Seconds he lets the man with the puck look around before he goes at him.
@export_range(0, 5, 0.05) var patience: float
## How often he steps in front of a shot.
@export_range(0, 1, 0.05) var block_share: float
## How long he takes to notice who to cover after play changes.
@export_range(0.05, 2, 0.05) var read_time: float
@export_range(0.05, 1, 0.01) var faceoff_reaction: float

## How often he picks the right answer to what the other man does in a fight.
@export_range(0, 1, 0.05) var fight_skill: float

@export_group("Goalie")
## Seconds behind the play his eyes are.
@export_range(0.02, 0.6, 0.005) var goalie_reaction: float
## How much of that delay he makes up by reading where the puck is heading.
@export_range(0, 1, 0.01) var goalie_anticipation: float
## Jabs per second at a puck carried right in front of him.
@export_range(0, 10, 0.1) var goalie_poke_rate: float
@export_range(0.5, 12, 0.1) var goalie_speed: float
@export_range(0.5, 15, 0.1) var goalie_hand_speed: float
## Typical misjudgement of where a shot is going, in metres.
@export_range(0, 0.5, 0.005) var goalie_read_error: float
## Typical distance he is off the perfect spot, in metres.
@export_range(0, 0.6, 0.005) var goalie_position_error: float
## Extra seconds when someone blocks his view.
@export_range(0, 0.5, 0.005) var goalie_screen_delay: float
