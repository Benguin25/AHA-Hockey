class_name CameraTuning
extends Resource
## Camera and aiming-view numbers. Values live in tuning/camera.tres.

@export_group("Camera")
@export_range(3, 25, 0.1) var height: float
## How far behind the action it sits.
@export_range(3, 25, 0.1) var distance: float
## How far up the ice it looks.
@export_range(0, 25, 0.1) var look_ahead: float
@export_range(25, 90, 1) var field_of_view: float
@export_range(0.5, 20, 0.1) var follow_speed: float
## 0 stays on the centre line, 1 follows side to side fully.
@export_range(0, 1, 0.01) var side_follow: float
## Furthest a loose puck can pull the view away from your skater.
@export_range(0, 15, 0.1) var puck_pull: float
## Seconds of puck movement it anticipates.
@export_range(0, 1, 0.01) var lead_time: float
## Never further than this from centre ice.
@export_range(25, 60, 0.5) var furthest_back: float
## How much bigger the net is to the cursor than it looks.
@export_range(1, 5, 0.1) var net_aim_assist: float
