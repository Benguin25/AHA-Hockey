class_name SimTuning
extends Resource
## Every number that changes how the game plays. Values live in tuning/*.tres,
## never here. The ranges below are what the F1 panel shows as sliders.
## Units: metres, seconds, degrees unless the name says otherwise.

@export_group("Skating")
@export_range(4, 16, 0.1) var cruise_speed: float
@export_range(5, 20, 0.1) var sprint_speed: float
@export_range(0.5, 1, 0.01) var carry_speed_factor: float
@export_range(0.2, 1, 0.01) var windup_speed_factor: float
@export_range(2, 40, 0.5) var acceleration: float
@export_range(1, 3, 0.05) var sprint_accel_factor: float
## How much push is left at top speed (1 = accelerates just as hard).
@export_range(0.05, 1, 0.01) var top_end_accel: float
@export_range(0, 6, 0.05) var glide_friction: float
@export_range(1, 40, 0.5) var stop_deceleration: float

@export_group("Turning")
## Degrees per second the travel direction can change.
@export_range(90, 1080, 5) var turn_rate_slow: float
@export_range(30, 540, 5) var turn_rate_fast: float
## Share of speed lost per 90 degrees turned.
@export_range(0, 0.8, 0.01) var turn_speed_loss: float
## Steering further than this away from travel is a hard stop.
@export_range(90, 180, 1) var hard_stop_angle: float
@export_range(90, 1440, 10) var body_turn_rate: float

@export_group("Stamina")
@export_range(0.5, 15, 0.1) var stamina_seconds: float
@export_range(1, 20, 0.1) var stamina_refill_seconds: float
## After running dry, sprint comes back at this share of full.
@export_range(0, 1, 0.01) var stamina_recover_level: float

@export_group("Stick and carrying")
@export_range(0.5, 2, 0.05) var stick_reach: float
@export_range(-1, 1, 0.05) var stick_side: float
@export_range(0, 120, 1) var stick_swing: float
@export_range(90, 1440, 10) var stick_swing_rate: float
## Without the puck, the stick reaches for a loose one this close.
@export_range(0, 6, 0.1) var stick_seek_range: float
@export_range(0, 180, 1) var stick_seek_swing: float
@export_range(2, 60, 1) var carry_tightness: float
@export_range(0.2, 3, 0.05) var lose_distance: float
@export_range(0.2, 2.5, 0.05) var pickup_radius: float
@export_range(2, 60, 1) var pickup_max_speed: float
@export_range(0, 2, 0.05) var pickup_height: float
@export_range(0, 1.5, 0.05) var pickup_cooldown: float
## Hitting the boards or a net faster than this knocks the puck loose.
@export_range(1, 15, 0.1) var bump_lose_speed: float

@export_group("Puck friction and bounce")
@export_range(0, 6, 0.05) var ice_friction: float
@export_range(0, 1, 0.01) var ice_drag: float
@export_range(1, 30, 0.1) var gravity: float
@export_range(0, 1, 0.01) var ice_bounce: float
@export_range(0, 1, 0.01) var board_bounce: float
## Share of along-the-boards speed kept after a bounce.
@export_range(0, 1, 0.01) var board_slide: float
@export_range(0, 1, 0.01) var post_bounce: float
@export_range(0, 1, 0.01) var net_bounce: float
@export_range(0, 1, 0.01) var body_bounce: float

@export_group("Shot power")
@export_range(10, 60, 0.5) var wrist_speed_min: float
@export_range(10, 60, 0.5) var wrist_speed_max: float
@export_range(10, 80, 0.5) var slap_speed_min: float
@export_range(10, 80, 0.5) var slap_speed_max: float
## Holding the button longer than this makes it a slap shot.
@export_range(0.05, 0.6, 0.01) var slap_hold_time: float
@export_range(0.1, 2, 0.01) var slap_full_time: float
@export_range(0, 60, 1) var max_loft: float

@export_group("Shot accuracy")
## Typical miss in degrees.
@export_range(0, 8, 0.05) var wrist_error: float
@export_range(0, 8, 0.05) var slap_error: float
## Added when shooting at top speed.
@export_range(0, 8, 0.05) var moving_error: float
## Shots within this many degrees of straight ahead have no twist penalty.
@export_range(0, 170, 1) var free_shot_angle: float
## Added when shooting straight behind you.
@export_range(0, 15, 0.1) var twisted_error: float
## Share of power lost when shooting straight behind you.
@export_range(0, 1, 0.01) var twisted_power_loss: float

@export_group("Sizes")
@export_range(0.03, 0.2, 0.005) var puck_radius: float
@export_range(0.01, 0.1, 0.005) var puck_half_height: float
@export_range(0.2, 0.8, 0.01) var skater_radius: float
@export_range(1, 2.5, 0.05) var skater_height: float

@export_group("Flow")
@export_range(0.5, 6, 0.1) var goal_pause: float
