class_name AiTuning
extends Resource
## How AI skaters play, shared by every difficulty. Values live in tuning/ai.tres.

@export_group("Getting open")
## Seconds between looking for a better spot.
@export_range(0.05, 2, 0.05) var spot_interval: float
@export_range(0, 5, 0.05) var weight_open: float
@export_range(0, 5, 0.05) var weight_lane: float
@export_range(0, 5, 0.05) var weight_threat: float
## Seeing more net than this (radians) is no better, so nobody camps in the crease.
@export_range(0.05, 1, 0.01) var enough_net: float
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
## The same once the puck is in their zone, where he joins the attack, and how
## far over their blue line he may go.
@export_range(-5, 20, 0.5) var safety_gap_deep: float
@export_range(0, 15, 0.5) var safety_deepest: float
## The man with the puck is in trouble when someone is this close. Then a spot
## within a short pass is worth this much more.
@export_range(0, 6, 0.1) var trouble_distance: float
@export_range(0, 5, 0.05) var weight_outlet: float
@export_range(2, 20, 0.5) var short_pass: float

## How fast a defender is assumed to close on a passing lane.
@export_range(0, 10, 0.1) var lane_reach: float

@export_group("Skating")
@export_range(0.5, 10, 0.1) var arrive_distance: float
## Further than this from where he wants to be, he sprints.
@export_range(1, 30, 0.5) var sprint_distance: float
@export_range(0, 1, 0.01) var sprint_stamina: float

@export_group("With the puck")
## How far ahead he pictures himself when choosing where to skate.
@export_range(1, 15, 0.5) var look_ahead: float
## Pull of the slot compared with everything else.
@export_range(0, 1, 0.01) var slot_pull: float
## Best spot to attack from, measured out from the goal line.
@export_range(1, 15, 0.5) var slot_distance: float
@export_range(0, 1, 0.01) var danger_cost: float
@export_range(0.5, 10, 0.1) var danger_distance: float
@export_range(0, 1, 0.01) var boards_cost: float
@export_range(0, 1, 0.01) var turn_cost: float
## How much a goalie caught out of place is worth.
@export_range(0, 1, 0.01) var open_net_value: float
@export_range(0, 1, 0.01) var one_timer_value: float
## Cost of a pass that gets picked off.
@export_range(0, 1, 0.01) var turnover_cost: float
## Chances worse than this are not worth a shot.
@export_range(0, 1, 0.005) var shot_threshold: float
## How much a chance counts when deciding to shoot now.
@export_range(0, 6, 0.1) var shot_eagerness: float
## Share of the current position's value a shot keeps, through rebounds.
@export_range(0, 1, 0.01) var shot_keeps: float
## What is left of a chance with somebody standing in the way.
@export_range(0, 1, 0.01) var blocked_worth: float
## How hard he looks for a spot on the net that nobody stands in front of.
@export_range(0, 3, 0.05) var aim_past: float
@export_range(0, 20, 0.5) var slap_distance: float
@export_range(0, 10, 0.1) var slap_room: float
@export_range(0.1, 1.5, 0.01) var slap_hold: float
## Holds the puck at least this long after a pass before giving it away again.
@export_range(0, 3, 0.05) var settle_time: float
@export_range(0, 6, 0.1) var protect_distance: float

@export_group("Without the puck")
## Stays this far on the net side of the puck carrier until it is time to go.
@export_range(0, 6, 0.1) var pressure_gap: float
## How far he stays from a goalie who has the puck.
@export_range(1, 10, 0.1) var forecheck_gap: float
@export_range(0.5, 8, 0.1) var engage_distance: float
## While he is being patient he backs off to this far, far from his net and close to it.
@export_range(0, 8, 0.1) var contain_far: float
@export_range(0, 8, 0.1) var contain_near: float
## Then he goes for it this long, and backs off again if it did not work.
@export_range(0.2, 5, 0.1) var attack_time: float
## Distance to his man near his own net, and far from it.
@export_range(0.3, 6, 0.1) var mark_near: float
@export_range(0.3, 15, 0.1) var mark_far: float
## Sprints back to his man when this far from where he should be.
@export_range(0.5, 15, 0.1) var mark_sprint_distance: float
## Shades this far from his man towards the puck.
@export_range(0, 5, 0.1) var mark_shade: float
## Head start needed to treat a loose puck as ours.
@export_range(0, 2, 0.05) var race_margin: float
@export_range(0.5, 5, 0.1) var check_distance: float
## Seconds added to a defender on the wrong side of the carrier, so a teammate
## between him and the net takes over.
@export_range(0, 4, 0.05) var beaten_cost: float
## The last defender backs up ahead of the puck, this share of the way to his
## net, until play gets within guard_zone of it.
@export_range(0.1, 0.9, 0.01) var guard_share: float
@export_range(1, 20, 0.5) var guard_gap_max: float
@export_range(2, 30, 0.5) var guard_zone: float
## Slower than this, the man sent after the puck is stuck, and a closer one takes over.
@export_range(0, 3, 0.1) var stuck_speed: float

## He gets in the way of a shot when the shooter is this close to the net, and
## the line of the shot is no further from him than this.
@export_range(0, 25, 0.5) var block_zone: float
@export_range(0, 6, 0.1) var block_reach: float
## He stands this far from the shooter, so he covers as much net as he can.
@export_range(0.5, 6, 0.1) var block_gap: float

@export_group("Goalies")
## How much quicker and better placed both goalies are than their level says. With more
## men on the ice they face more traffic and more passes across.
@export_range(0, 0.6, 0.01) var goalie_help: float

@export_group("Penalties")
## Facing this much the same way as the hitter (1 is exactly) is a hit he should
## not make, and how often he makes it anyway.
@export_range(0, 1, 0.05) var dirty_hit_angle: float
@export_range(0, 1, 0.05) var dirty_hit_share: float

@export_group("Offside")
## How far outside the blue line they wait for the puck.
@export_range(0, 5, 0.1) var line_gap: float
## And this many seconds of his speed further out.
@export_range(0, 1, 0.05) var line_brake: float
## How badly the man with the puck wants to wait for a teammate who is over the line.
@export_range(0, 5, 0.1) var offside_cost: float

@export_group("Fights")
## How often he says yes, and seconds between decisions in one.
@export_range(0, 1, 0.05) var fight_will: float
@export_range(0.05, 2, 0.05) var fight_think: float

@export_group("Calling for the puck")
## How much better a pass looks when the man it goes to shouts for it.
@export_range(0, 1, 0.01) var call_worth: float
## Seconds he has had it before he answers a shout, and the room the pass needs from
## the nearest opponent, in metres.
@export_range(0, 1, 0.01) var call_answer_time: float
@export_range(-1, 2, 0.05) var call_lane_room: float
