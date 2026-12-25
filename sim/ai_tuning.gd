class_name AiTuning
extends Resource
## How AI skaters play, shared by every difficulty. Values live in tuning/ai.tres.

@export_group("Getting open")
## Seconds between looking for a better spot.
@export_range(0.05, 2, 0.05) var spot_interval: float
@export_range(0, 5, 0.05) var weight_open: float
@export_range(0, 5, 0.05) var weight_lane: float
@export_range(0, 5, 0.05) var weight_threat: float
@export_range(0, 5, 0.05) var weight_ahead: float
@export_range(0, 5, 0.05) var weight_spread: float
## Cost of a spot that is far to skate to.
@export_range(0, 5, 0.05) var weight_travel: float
## An opponent this far away is no bother.
@export_range(1, 12, 0.1) var open_distance: float
## Teammates closer together than this get in each other's way.
@export_range(1, 15, 0.1) var spread_distance: float
@export_range(5, 40, 0.5) var longest_pass: float
## The last skater back stays this far behind the puck.
@export_range(0, 20, 0.5) var safety_gap: float

## How fast a defender is assumed to close on a passing lane.
@export_range(0, 10, 0.1) var lane_reach: float

@export_group("Skating")
@export_range(0.5, 10, 0.1) var arrive_distance: float
## Further than this from where he wants to be, he sprints.
@export_range(1, 30, 0.5) var sprint_distance: float
@export_range(0, 1, 0.01) var sprint_stamina: float
