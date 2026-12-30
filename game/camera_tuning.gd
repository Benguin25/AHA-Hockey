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
## The same while waiting for a faceoff. Smaller is closer.
@export_range(15, 90, 1) var faceoff_view: float
@export_range(0.5, 20, 0.1) var follow_speed: float
## 0 stays on the centre line, 1 follows side to side fully.
@export_range(0, 1, 0.01) var side_follow: float
## 1 watches only the puck, 0 only your skater.
@export_range(0, 1, 0.01) var puck_share: float
## The same in Be a Pro, where he can be far from the puck and still has to be seen.
@export_range(0, 1, 0.01) var pro_puck_share: float
## The puck can get this far ahead of your skater before he starts holding the view back.
@export_range(0, 20, 0.1) var skater_margin: float
## But the puck never gets further up the screen than this, even if you go out of view.
@export_range(0, 40, 0.5) var puck_margin: float
## How much further away it is with two people at one PC. 1 is no further.
@export_range(1, 2, 0.01) var two_back: float
## With three or four: the furthest it goes back, when they are far apart. Up to crowd_near metres
## between the puck and the one furthest from it, it stays where it is for two.
@export_range(1, 2, 0.01) var crowd_back: float
@export_range(0, 40, 0.5) var crowd_near: float
@export_range(0, 60, 0.5) var crowd_far: float
## With three or four against each other: how far short of the puck the picture may stop, for
## whoever is left behind.
@export_range(0, 18, 0.5) var crowd_margin: float
## Two against each other: how far it moves towards the end nearest the camera, so that the one
## who attacks that way sees what is ahead of him too. All of it from that blue line on.
@export_range(0, 20, 0.5) var versus_shift: float
## Seconds of puck movement it anticipates.
@export_range(0, 1, 0.01) var lead_time: float
## Never further than this from centre ice.
@export_range(25, 60, 0.5) var furthest_back: float
## Higher up it sees less of the ice right below it. For each metre higher it may go this much
## further back, so the near end stays in the picture.
@export_range(0, 1, 0.01) var back_per_height: float
## Never closer to the other team's net than this. 0 is centre ice.
@export_range(-20, 20, 0.5) var furthest_forward: float
@export_group("Be a Ref")
## The camera behind the referee: metres behind him and up, degrees wide, and how quickly it turns
## to the puck.
@export_range(2, 12, 0.1) var ref_distance: float
@export_range(1, 8, 0.1) var ref_height: float
@export_range(30, 100, 1) var ref_view: float
@export_range(0.5, 12, 0.1) var ref_turn: float
@export_group("")
## Metres the view jumps on the biggest hits. 0 turns shaking off.
@export_range(0, 1, 0.01) var shake_size: float
## Seconds everything stands still when a huge hit lands, half of it for any other
## knock-down. 0 turns it off. Never online, where two games have to keep time.
@export_range(0, 0.3, 0.01) var hit_freeze: float
## Shots aim at least this far inside the posts and bar. Bigger is safer but easier to save.
@export_range(0, 0.6, 0.01) var shot_inset: float
## How far from the middle of the net the cursor has to be for a corner. 1 is on the post.
@export_range(0.5, 6, 0.05) var shot_reach: float
## 1 is even. Smaller gives the corners more room and the middle less.
@export_range(0.2, 1, 0.01) var shot_corners: float
## The net counts as at least this far below the top of the screen, as a share of it.
@export_range(0, 0.3, 0.01) var shot_headroom: float
