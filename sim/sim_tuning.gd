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
## Share of that he has the moment he starts to stop, and how quickly his legs get
## into a push or a stop, per second.
@export_range(0, 1, 0.01) var stop_bite: float
@export_range(1, 60, 0.5) var push_build: float
## Slower than this he turns out of the stop to push off. Until then he is sideways.
@export_range(0, 10, 0.1) var stop_square_speed: float

@export_group("Turning")
## Degrees per second the travel direction can change.
@export_range(90, 1080, 5) var turn_rate_slow: float
@export_range(30, 540, 5) var turn_rate_fast: float
## Share of speed lost per 90 degrees turned.
@export_range(0, 0.8, 0.01) var turn_speed_loss: float
## Steering further than this away from travel is a hard stop.
@export_range(90, 180, 1) var hard_stop_angle: float
## How quickly a turn builds up, and how early it eases off again.
@export_range(2, 60, 0.5) var turn_build: float
@export_range(1, 30, 0.5) var turn_settle: float
@export_range(90, 1440, 10) var body_turn_rate: float
## How quickly his body follows where he goes, and where he aims.
@export_range(4, 30, 0.5) var body_spring: float
@export_range(4, 30, 0.5) var aim_spring: float
## Retreating at more than this angle from the puck, a defender skates backwards.
@export_range(60, 180, 1) var backskate_angle: float
@export_range(0.5, 1, 0.01) var backskate_speed_factor: float
## Backwards he shifts from side to side this much quicker, and how quickly he pivots.
@export_range(0.5, 2, 0.05) var backskate_turn_factor: float
@export_range(4, 30, 0.5) var pivot_spring: float

@export_group("Stamina")
@export_range(0.5, 15, 0.1) var stamina_seconds: float
@export_range(1, 20, 0.1) var stamina_refill_seconds: float
## After running dry, sprint comes back at this share of full.
@export_range(0, 1, 0.01) var stamina_recover_level: float

@export_group("Shifts")
## How long a line stays out, how much longer it waits for a good moment, and how
## soon a whistle sends it off.
@export_range(10, 90, 1) var shift_seconds: float
@export_range(0, 40, 1) var shift_wait: float
@export_range(0, 60, 1) var shift_least: float
## Computer players of one team on their way off at the same time.
@export_range(1, 5, 1) var shift_at_once: float
## How close to the boards he has to be to climb over.
@export_range(0.5, 4, 0.1) var gate_reach: float
## Share of the ice time for each line, the best one first.
@export var shift_shares: PackedFloat32Array
## Skating until he has nothing left, how much faster a sprint burns it, and time to rest.
@export_range(10, 180, 1) var energy_seconds: float
@export_range(1, 4, 0.1) var energy_sprint: float
@export_range(10, 180, 1) var energy_refill_seconds: float
## With nothing left he is this much slower, and this is all the sprint he gets.
@export_range(0, 0.5, 0.01) var tired_slow: float
@export_range(0, 1, 0.01) var tired_stamina: float
## Seconds a shout for the puck counts.
@export_range(0.2, 4, 0.1) var call_time: float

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
## Just after he gets it, it may be further off than that for this long.
@export_range(0, 1, 0.05) var gather_time: float
## Fastest a puck slides away when a carrier loses it.
@export_range(0, 20, 0.5) var fumble_speed: float
@export_range(0.2, 2.5, 0.05) var pickup_radius: float
@export_range(2, 60, 1) var pickup_max_speed: float
@export_range(0, 2, 0.05) var pickup_height: float
@export_range(0, 1.5, 0.05) var pickup_cooldown: float
## Hitting the boards or a net faster than this is a bump you can see and hear.
@export_range(1, 15, 0.1) var bump_speed: float
## And faster than this knocks the puck loose: only a sprint nearly straight in.
@export_range(1, 15, 0.1) var bump_lose_speed: float

@export_group("Puck friction and bounce")
@export_range(0, 6, 0.05) var ice_friction: float
@export_range(0, 1, 0.01) var ice_drag: float
@export_range(1, 30, 0.1) var gravity: float
@export_range(0, 1, 0.01) var ice_bounce: float
@export_range(0, 1, 0.01) var board_bounce: float
## How hard the boards grab a loose puck, for how squarely it hits them.
@export_range(0, 1, 0.01) var board_grip: float
## Share of along-the-boards speed kept by a puck on a stick.
@export_range(0, 1, 0.01) var board_slide: float
@export_range(0, 1, 0.01) var post_bounce: float
@export_range(0, 1, 0.01) var net_bounce: float
@export_range(0, 1, 0.01) var body_bounce: float
## Share of speed kept past a body or skates.
@export_range(0, 1, 0.01) var body_slide: float
## A puck hitting him harder than this drops to the ice before he can play it.
@export_range(0, 20, 0.5) var body_drop_speed: float
@export_range(0, 1.5, 0.05) var body_drop_wait: float

@export_group("Shot power")
@export_range(10, 60, 0.5) var wrist_speed_min: float
@export_range(10, 60, 0.5) var wrist_speed_max: float
@export_range(10, 80, 0.5) var slap_speed_min: float
@export_range(10, 80, 0.5) var slap_speed_max: float
## Holding the button longer than this makes it a slap shot.
@export_range(0.05, 0.6, 0.01) var slap_hold_time: float
@export_range(0.1, 2, 0.01) var slap_full_time: float
## From letting go to the stick reaching the puck.
@export_range(0, 0.3, 0.01) var slap_swing_time: float
@export_range(0, 60, 1) var max_loft: float

@export_group("Shot accuracy")
## Share of the usual miss that is left when he is helped to hit what he aims at.
@export_range(0, 1, 0.01) var assist_error: float
## Typical miss in degrees.
@export_range(0, 8, 0.05) var wrist_error: float
@export_range(0, 8, 0.05) var slap_error: float
## Added when shooting at top speed.
@export_range(0, 8, 0.05) var moving_error: float
## Added with an opponent right on you, fading out at pressure_distance.
@export_range(0, 8, 0.05) var pressure_error: float
@export_range(0.5, 6, 0.1) var pressure_distance: float
## Shots within this many degrees of straight ahead have no twist penalty.
@export_range(0, 170, 1) var free_shot_angle: float
## Added when shooting straight behind you.
@export_range(0, 15, 0.1) var twisted_error: float
## Share of power lost when shooting straight behind you.
@export_range(0, 1, 0.01) var twisted_power_loss: float

@export_group("Passing")
@export_range(8, 40, 0.5) var pass_speed_min: float
@export_range(8, 45, 0.5) var pass_speed_max: float
## Holding the button this long gives the hardest pass.
@export_range(0.1, 1.5, 0.01) var pass_full_time: float
## A teammate within this many degrees of the cursor gets the pass.
@export_range(0, 90, 1) var pass_assist_angle: float
@export_range(0, 8, 0.05) var pass_error: float
## A tap, and held as long as the hardest pass.
@export_range(6, 30, 0.5) var saucer_speed: float
@export_range(6, 30, 0.5) var saucer_speed_max: float
## Share of the distance a saucer pass flies before it lands.
@export_range(0.1, 1, 0.01) var saucer_flight: float
@export_range(0.2, 3, 0.05) var saucer_max_height: float
## Higher than this it goes over everybody it is not meant for.
@export_range(0, 2, 0.01) var saucer_clear: float
## How strongly a human is steered onto a pass meant for him.
@export_range(0, 1, 0.01) var receive_assist: float
## A shoot or pass press this long before the puck arrives still counts.
@export_range(0, 0.6, 0.01) var early_press_time: float

@export_group("Catching the puck")
## The player a pass is meant for always holds on up to this speed.
@export_range(5, 40, 0.5) var receive_easy_speed: float
## He can take it this fast at most, and then holds on this often.
@export_range(10, 60, 1) var receive_max_speed: float
@export_range(0, 1, 0.01) var receive_hard_chance: float
@export_range(0.2, 2, 0.05) var receive_radius: float
## The same for a saucer pass, and how high he takes a pass out of the air.
@export_range(0.2, 2, 0.05) var saucer_radius: float
@export_range(0.2, 2, 0.05) var receive_height: float
## A puck from behind him counts as this much faster, unless his own team passed it.
@export_range(0, 2, 0.05) var behind_penalty: float
## Anyone holds on to a loose puck up to this speed, and seldom from the hard speed up.
@export_range(1, 30, 0.5) var intercept_speed: float
@export_range(5, 40, 0.5) var intercept_hard_speed: float
@export_range(0, 1, 0.01) var intercept_chance: float
## Fast pucks not meant for you are only touched this close to the blade.
@export_range(0.1, 1.5, 0.05) var intercept_radius: float
## When not caught, how often it gets past the stick untouched.
@export_range(0, 1, 0.01) var stick_miss_chance: float
## Speed kept off the stick, and how far it turns, for a bobble and a deflection.
@export_range(0, 1, 0.01) var bobble_keep: float
@export_range(0, 180, 1) var bobble_angle: float
@export_range(0, 1, 0.01) var deflect_keep: float
@export_range(0, 180, 1) var deflect_angle: float
## How fast it hops off the ice.
@export_range(0, 5, 0.1) var bobble_hop: float
@export_range(0, 1.5, 0.05) var bobble_wait: float

@export_group("One-timers")
@export_range(15, 60, 0.5) var one_timer_speed: float
@export_range(0, 8, 0.05) var one_timer_error: float

@export_group("Dekes and protecting")
@export_range(0.1, 1, 0.01) var deke_time: float
@export_range(0.1, 3, 0.05) var deke_cooldown: float
## How far to the side the stick swings.
@export_range(0, 120, 1) var deke_swing: float
@export_range(90, 2000, 10) var deke_swing_rate: float
## Sideways speed gained.
@export_range(0, 8, 0.1) var deke_push: float
## Share of the deke spent faking the other way.
@export_range(0, 0.8, 0.01) var deke_fake: float
@export_range(0.1, 1.5, 0.01) var toe_time: float
@export_range(0, 120, 1) var toe_swing: float
@export_range(0, 8, 0.1) var toe_push: float
## How close he pulls the puck in, as a share of normal reach.
@export_range(0.2, 1, 0.01) var toe_reach: float
@export_range(0.2, 1.5, 0.01) var spin_time: float
@export_range(0, 8, 0.1) var spin_push: float
@export_range(0.3, 1, 0.01) var spin_speed_kept: float
@export_range(0.2, 1, 0.01) var spin_reach: float
## One hand on the stick, the puck held far out to one side.
@export_range(0.1, 1.5, 0.01) var hand_time: float
@export_range(0, 8, 0.1) var hand_push: float
@export_range(0, 120, 1) var hand_swing: float
@export_range(1, 1.6, 0.01) var hand_reach: float
## Hits slide off a man who is spinning.
@export_range(0.2, 1, 0.01) var spin_hit_factor: float
## How tightly the puck follows the blade during a move.
@export_range(2, 60, 1) var deke_tightness: float
@export_range(0.3, 1, 0.01) var protect_speed_factor: float
@export_range(0, 150, 1) var protect_swing: float

@export_group("Body checks")
@export_range(0.1, 1, 0.01) var check_time: float
@export_range(0.1, 4, 0.05) var check_cooldown: float
## Keep holding the button, and whoever it is fair to hit still gets hit this long after.
@export_range(0, 5, 0.1) var check_hold_time: float
## Extra speed from the lunge.
@export_range(0, 10, 0.1) var check_burst: float
## The lunge homes in on an opponent this close.
@export_range(0, 6, 0.1) var check_assist_range: float
## Slower contact than this is just a bump.
@export_range(0, 10, 0.1) var check_min_speed: float
## Hits this hard put a player on the ice.
@export_range(2, 25, 0.1) var knock_down_force: float
@export_range(0, 1, 0.01) var blind_side_bonus: float
@export_range(0.2, 1, 0.01) var protect_hit_factor: float
@export_range(0.1, 3, 0.05) var stagger_time: float
@export_range(0.1, 5, 0.05) var down_time: float
@export_range(0, 5, 0.05) var steady_time: float
## Hits this hard send him flying: down for longer, and thrown this much further.
@export_range(5, 30, 0.1) var smash_force: float
@export_range(0.5, 6, 0.05) var smash_time: float
@export_range(0, 2, 0.01) var smash_push: float
@export_range(0, 20, 0.5) var stun_friction: float
## Share of the hit's speed the victim is thrown with.
@export_range(0, 1.5, 0.01) var hit_push: float
## Share of the speed of a hit that the hitter loses himself.
@export_range(0, 1, 0.01) var hit_recoil: float
## Colliding with an opponent this fast without a check still costs the puck.
@export_range(1, 25, 0.1) var contact_lose_speed: float

@export_group("Poke checks and stick lifts")
@export_range(0.05, 1, 0.01) var poke_time: float
@export_range(0.1, 4, 0.05) var poke_cooldown: float
@export_range(0, 2, 0.05) var poke_reach: float
@export_range(0.1, 1.5, 0.05) var poke_radius: float
@export_range(0, 1, 0.01) var poke_chance: float
@export_range(0, 15, 0.1) var poke_speed: float
## A poked puck squirts out up to this far off straight.
@export_range(0, 180, 1) var poke_spread: float
@export_range(0.1, 4, 0.05) var lift_cooldown: float
@export_range(0.5, 4, 0.05) var lift_range: float
@export_range(0, 1, 0.01) var lift_chance: float
@export_range(0.1, 2, 0.05) var lift_time: float
## Protecting or deking multiplies the chance of losing the puck by this.
@export_range(0, 1, 0.01) var protect_steal_factor: float
@export_range(0, 1, 0.01) var deke_steal_factor: float
## After a puck is knocked loose, neither of the two can take it for this long.
@export_range(0, 2, 0.05) var stripped_wait: float

@export_group("Glass, boards and injuries")
## Slides into the glass faster than this may break it. 0 chance turns it off.
@export_range(0, 20, 0.1) var glass_break_speed: float
@export_range(0, 1, 0.001) var glass_break_chance: float
## The same for a puck.
@export_range(10, 45, 0.5) var glass_shot_speed: float
@export_range(0, 1, 0.001) var glass_shot_chance: float
## Slides into the boards faster than this may go over them, into the bench or
## through the broken glass.
@export_range(0, 20, 0.1) var over_speed: float
## The furthest a man can slide after a hit and still go over the boards, and
## still break the glass. Metres.
@export_range(0, 15, 0.1) var over_slide: float
@export_range(0, 15, 0.1) var glass_slide: float
@export_range(0, 1, 0.01) var over_chance: float
## The same away from the benches, where he takes the glass with him.
@export_range(0, 1, 0.001) var over_glass_chance: float
## How fast he goes over, how far outside the boards he lands, and how long he
## takes to climb back once he is on his feet.
@export_range(1, 10, 0.1) var over_flight: float
@export_range(0.5, 2.5, 0.05) var over_depth: float
@export_range(0.2, 5, 0.05) var climb_time: float
## How quickly he loses that speed out there.
@export_range(0, 10, 0.1) var over_drag: float
## Hits this hard can put him out for the rest of the game.
@export_range(5, 30, 0.1) var injury_force: float
@export_range(0, 1, 0.01) var injury_chance: float
## The share of them who go off on a stretcher. The others are helped off on their feet.
@export_range(0, 1, 0.05) var injury_stretcher: float
## Seconds of the stop for that, and how often they drop the stretcher.
@export_range(0, 12, 0.5) var carry_time: float
@export_range(0, 1, 0.05) var carry_drop_chance: float
## How often a smash, and any other hit that puts a man down, knocks his stick away.
@export_range(0, 1, 0.01) var stick_lose_smash: float
@export_range(0, 1, 0.01) var stick_lose_down: float
## How far it flies, in metres, and how far off the way he was hit, in degrees.
@export_range(0, 10, 0.1) var stick_fly_least: float
@export_range(0, 10, 0.1) var stick_fly_most: float
@export_range(0, 180, 5) var stick_fly_spread: float
@export_range(0, 2, 0.05) var stick_boards_room: float
## This close he picks it up, or is handed another at his bench.
@export_range(0.3, 3, 0.05) var stick_grab_reach: float
@export_range(0.5, 5, 0.1) var stick_bench_reach: float
## Play goes on at least this long after broken glass or an injury, and then
## stops for this long. Putting in a new pane comes on top.
@export_range(0.1, 5, 0.1) var trouble_wait: float
@export_range(0.5, 6, 0.1) var trouble_pause: float
@export_range(1, 8, 0.1) var glass_fix_time: float

@export_group("Puck out of the rink")
## Metres a second: the fastest a puck climbs off a goalie, a post or the boards.
@export_range(2, 20, 0.1) var rebound_rise: float
## The stop after it.
@export_range(0.5, 6, 0.1) var out_pause: float
## Metres: how high somebody in the front row catches it, and how much higher for each metre behind.
@export_range(0, 3, 0.05) var seats_height: float
@export_range(0, 2, 0.05) var seats_rise: float
## Metres behind the boards: nobody sits further back than that. Snapshots reach 40 m from the middle.
@export_range(1, 9, 0.5) var seats_deep: float

@export_group("Shots that knock the goalie over")
## How hard the shot has to hit him. 0 chance turns it off.
@export_range(10, 45, 0.5) var goalie_knock_speed: float
@export_range(0, 1, 0.01) var goalie_knock_chance: float
@export_range(0.3, 5, 0.05) var goalie_knock_time: float
## How fast he slides back into his net, and the share of its speed the puck keeps.
@export_range(0, 10, 0.1) var goalie_knock_push: float
@export_range(0, 1, 0.01) var goalie_knock_rebound: float

@export_group("Goalie position")
## How far out of the net he comes for a distant puck, and for a close one.
@export_range(0.2, 4, 0.05) var goalie_out_far: float
@export_range(0.2, 3, 0.05) var goalie_out_near: float
## He never comes out more than this share of the way to the puck.
@export_range(0.1, 0.9, 0.01) var goalie_out_share: float
## A puck this far away counts as distant.
@export_range(3, 30, 0.5) var goalie_far_distance: float
@export_range(1, 60, 0.5) var goalie_acceleration: float
@export_range(90, 1440, 10) var goalie_turn_rate: float
## Side to side speed kept while down.
@export_range(0.1, 1, 0.01) var goalie_down_speed_factor: float
## Drops into the butterfly when a puck is this close.
@export_range(0, 8, 0.1) var goalie_block_distance: float
@export_range(0.05, 1, 0.01) var goalie_drop_time: float
@export_range(0.05, 2, 0.01) var goalie_recover_time: float
## Seconds between small changes in how well he is lined up.
@export_range(0.1, 5, 0.1) var goalie_settle_time: float
## Slower pucks than this are not treated as shots.
@export_range(1, 30, 0.5) var goalie_threat_speed: float

@export_group("Goalie size and saves")
@export_range(0.1, 0.6, 0.01) var goalie_body_radius: float
@export_range(0.5, 1.8, 0.01) var goalie_body_height: float
@export_range(0.05, 0.4, 0.01) var goalie_pad_radius: float
@export_range(0.1, 1, 0.01) var goalie_stand_width: float
@export_range(0.1, 1.2, 0.01) var goalie_drop_width: float
@export_range(0.05, 0.4, 0.01) var goalie_hand_radius: float
@export_range(0.1, 1, 0.01) var goalie_hand_out: float
@export_range(0.1, 1.2, 0.01) var goalie_hand_height: float
## Hand height when down.
@export_range(0.1, 1.2, 0.01) var goalie_hand_height_down: float
@export_range(0.3, 1.6, 0.01) var goalie_reach: float
@export_range(0, 1, 0.01) var goalie_bounce: float
@export_range(0, 1, 0.01) var goalie_slide: float
## A slow loose puck this close brings him out to cover it, if no opponent is
## within the gap of it.
@export_range(0, 6, 0.1) var goalie_fetch_reach: float
@export_range(0, 15, 0.5) var goalie_fetch_gap: float
@export_range(0, 1, 0.01) var glove_catch_chance: float
@export_range(0, 1, 0.01) var body_hold_chance: float
@export_range(0.3, 3, 0.05) var goalie_poke_reach: float
@export_range(0.3, 3, 0.05) var cover_reach: float
@export_range(0.5, 15, 0.1) var cover_max_speed: float
@export_range(0, 2, 0.05) var cover_time: float
## He has this long to pass before he covers it, and the puck leaves this far in front of him.
@export_range(0.5, 6, 0.1) var goalie_hold_time: float
@export_range(0.5, 2, 0.05) var goalie_let_go: float
## Taken off for one more skater: how fast he skates, and how close to the gate is off.
@export_range(3, 12, 0.1) var pull_speed: float
@export_range(0.5, 4, 0.1) var pull_reach: float
## The computer's goalie: seconds between looks, how close an opponent makes him
## cover it, and the room a pass needs.
@export_range(0.1, 2, 0.05) var goalie_look_time: float
@export_range(0, 6, 0.1) var goalie_cover_gap: float
@export_range(0, 5, 0.1) var goalie_pass_room: float
## How often his pass goes wrong, by how many degrees, and how often a poke at his glove works.
@export_range(0, 0.5, 0.01) var goalie_bad_pass_chance: float
@export_range(0, 60, 1) var goalie_bad_pass_angle: float
@export_range(0, 0.5, 0.01) var goalie_strip_chance: float
@export_range(0.5, 4, 0.1) var goalie_strip_reach: float

@export_group("Sizes")
@export_range(0.03, 0.2, 0.005) var puck_radius: float
@export_range(0.01, 0.1, 0.005) var puck_half_height: float
@export_range(0.2, 0.8, 0.01) var skater_radius: float
## More room he takes up towards the way he faces, and all round while he lies on the ice.
@export_range(0.0, 0.5, 0.01) var lean_room: float
@export_range(0.0, 0.8, 0.01) var down_room: float
@export_range(1, 2.5, 0.05) var skater_height: float

@export_group("Flow")
## How fast the ticks run, set by the game that shows it. The sim itself never looks.
## The 1 is for a sim.tres somebody saved before this existed.
@export_range(0.5, 1.5, 0.05) var game_speed: float = 1.0
@export_range(0.5, 6, 0.1) var goal_pause: float
## Added to that in a real match, for the celebration. Less of it once he has picked.
@export_range(0, 8, 0.1) var celly_time: float
## Somebody at the controls has this long to pick one before it is picked for him, and
## the computer this long.
@export_range(0.2, 8, 0.05) var celly_wait: float
@export_range(0.2, 3, 0.05) var celly_wait_computer: float
## Once it is picked, how long he has the ice to himself. Until then he glides, slowing down this hard.
@export_range(1, 8, 0.1) var celly_show: float
## Then so long for the whole team: a hug, or along the bench.
@export_range(1, 8, 0.1) var celly_hug: float
@export_range(1, 10, 0.1) var celly_bench: float
@export_range(0, 10, 0.1) var celly_glide: float
## How far from him his teammates stop, and how hard he slows down.
@export_range(0.8, 3, 0.05) var celly_gap: float
@export_range(0.8, 3, 0.05) var celly_hug_gap: float
## They only go to the bench from nearer than this, pass it this far from the boards, and this fast.
@export_range(5, 40, 1) var celly_bench_far: float
@export_range(0.5, 3, 0.05) var celly_bench_off: float
@export_range(0.5, 8, 0.1) var celly_bench_pace: float
## How fast he slides backwards.
@export_range(0, 3, 0.1) var celly_moonwalk: float
@export_range(1, 20, 0.5) var celly_brake: float
## Degrees a second he turns to face the crowd.
@export_range(90, 2000, 10) var celly_turn: float
@export_range(0.5, 6, 0.1) var freeze_pause: float
## Skipping a penalty in Be a Pro stops with this many seconds of it left.
@export_range(0, 20, 0.5) var box_skip_to: float
## For this long after a whistle they can still hit each other.
@export_range(0, 6, 0.1) var late_hit_time: float
## Time between the end of a period and the next one.
@export_range(0.5, 10, 0.1) var period_pause: float
@export_range(0, 1, 0.01) var whistle_stamina: float
## A loose puck nobody can reach is whistled dead after this long.
@export_range(0.2, 5, 0.1) var stuck_time: float

@export_group("Faceoffs")
## The puck drops at a random moment between these.
@export_range(0.2, 4, 0.05) var faceoff_wait_min: float
@export_range(0.2, 5, 0.05) var faceoff_wait_max: float
## They skate in to the dot from at most this far away, this fast.
@export_range(0, 8, 0.1) var faceoff_glide: float
@export_range(1, 10, 0.1) var faceoff_glide_speed: float
## Pressing before the drop locks you out for this long after it.
@export_range(0, 2, 0.05) var faceoff_jump_penalty: float
## Nobody pressed for this long: it is a coin flip.
@export_range(0.1, 3, 0.05) var faceoff_patience: float
@export_range(2, 25, 0.5) var faceoff_speed: float
@export_range(0, 45, 1) var faceoff_error: float
@export_range(0.8, 3, 0.05) var faceoff_gap: float
## Whoever is within this many metres of the deepest man counts as a defender, and how far
## the stick has to be pushed to pick one.
@export_range(0, 5, 0.1) var faceoff_back_line: float
@export_range(0, 1, 0.05) var faceoff_steer: float

@export_group("Lines")
## How far over the blue line he has to be before it counts as offside.
@export_range(0, 3, 0.1) var offside_slack: float

@export_group("Penalties")
## A minor is this share of a period, between these seconds. A major is longer.
@export_range(0.02, 0.5, 0.01) var minor_share: float
@export_range(5, 120, 5) var minor_min: float
@export_range(5, 300, 5) var minor_max: float
@export_range(1, 5, 0.1) var major_factor: float
## A poke that has to go through his legs trips him this often.
@export_range(0, 1, 0.01) var trip_chance: float
## A poke that misses catches his hands this often, and how long he cannot use
## his stick after that.
@export_range(0, 1, 0.01) var slash_chance: float
@export_range(0, 3, 0.1) var slash_time: float
## A stick lift that misses catches him this often: his hands from behind, his
## face from the front.
@export_range(0, 1, 0.01) var hook_chance: float
## A hit within this many degrees of straight in the back is from behind.
@export_range(5, 90, 1) var behind_angle: float
@export_range(0.5, 5, 0.1) var boarding_distance: float
@export_range(5, 30, 0.5) var major_force: float
## Finishing a check is fine this long after he gave the puck away, and close to a loose one.
@export_range(0, 3, 0.05) var finish_check_time: float
@export_range(0, 6, 0.1) var battle_distance: float
## Seconds at this speed before a hit make it charging.
@export_range(5, 14, 0.1) var charge_speed: float
@export_range(0.2, 5, 0.1) var charge_time: float
@export_range(0.5, 6, 0.1) var penalty_pause: float

@export_group("Penalty shots")
@export_range(0.2, 5, 0.1) var solo_wait: float
@export_range(3, 20, 0.5) var solo_time: float
@export_range(0.5, 5, 0.1) var solo_shot_time: float
@export_range(0.5, 6, 0.1) var solo_pause: float
## Seconds to pick the next shooter, before the best one just goes. The computer needs less.
@export_range(2, 30, 0.5) var pick_time: float
@export_range(0, 5, 0.1) var pick_time_computer: float

@export_group("Fights")
## How long a dirty or huge hit is remembered, and how often it brings an offer.
@export_range(0, 60, 1) var fight_memory: float
@export_range(0, 1, 0.05) var fight_offer_chance: float
## Seconds after the hit before they are asked, and at least this long between two offers.
@export_range(0, 3, 0.1) var fight_ask_delay: float
@export_range(0, 300, 5) var fight_between: float
## Seconds to answer, and what is left of the stop after that.
@export_range(0.5, 6, 0.1) var fight_offer_time: float
@export_range(0.1, 3, 0.1) var fight_hold: float
## Seconds more after a knockout, while the referee goes down and counts him out.
@export_range(0, 6, 0.1) var knockout_count: float
## How they come together: distance to boards and nets, speed, gap, longest time, and how fast they circle.
@export_range(1, 8, 0.1) var fight_room: float
@export_range(2, 12, 0.5) var fight_speed: float
@export_range(0.7, 2, 0.05) var fight_gap: float
@export_range(0.5, 6, 0.1) var fight_meet_time: float
@export_range(0, 2, 0.05) var fight_turn: float
## After this it goes to whoever has more left.
@export_range(5, 60, 1) var fight_longest: float
## Seconds a punch takes, when it lands, what it does and costs.
@export_range(0.2, 1.5, 0.01) var punch_time: float
@export_range(0.05, 1, 0.01) var punch_land: float
@export_range(0.01, 0.5, 0.01) var punch_damage: float
@export_range(0, 0.5, 0.01) var punch_breath: float
## Share of a punch that gets through a block, and how much longer the other man is open.
@export_range(0, 1, 0.01) var block_keep: float
@export_range(0, 1, 0.01) var blocked_wait: float
## The same for a grab, and how long it holds him.
@export_range(0.2, 1.5, 0.01) var grab_time: float
@export_range(0.05, 1, 0.01) var grab_land: float
@export_range(0, 0.5, 0.01) var grab_breath: float
@export_range(0.2, 4, 0.1) var grab_hold: float
## A punch on somebody who is held or reaching.
@export_range(1, 3, 0.05) var open_factor: float
## A punch with no breath, or while held.
@export_range(0, 1, 0.05) var fight_tired: float
## Breath back per second.
@export_range(0.05, 1, 0.01) var fight_refill: float
## The stop after it, and what the winning team gets: seconds of cheaper sprinting, and the share it costs.
@export_range(0.5, 6, 0.1) var fight_pause: float
@export_range(0, 120, 1) var fight_boost_time: float
@export_range(0, 1, 0.05) var fight_boost: float

@export_group("Player stats")
## The stat that changes nothing, and how far from it counts as one whole step.
@export_range(40, 99, 1) var skill_middle: float
@export_range(5, 60, 1) var skill_span: float
## What one step does. Top speed and how quickly he gets there.
@export_range(0, 0.3, 0.005) var skill_speed: float
## Shooting: how much smaller the miss is, and how much harder the shot.
@export_range(0, 0.9, 0.01) var skill_aim: float
@export_range(0, 0.4, 0.01) var skill_power: float
@export_range(0, 0.9, 0.01) var skill_pass: float
## Hands: how much less often he loses the puck.
@export_range(0, 0.9, 0.01) var skill_hands: float
## Checking: how hard he hits, and how hard he is to knock over.
@export_range(0, 0.6, 0.01) var skill_hit: float
## Stealing: how much more often a poke or a stick lift works.
@export_range(0, 0.9, 0.01) var skill_steal: float
@export_range(0, 0.6, 0.01) var skill_goalie: float

@export_group("Powerups")
## What fills a team's meter. 1 is a full one.
@export_range(0, 1, 0.01) var power_hit: float
@export_range(0, 1, 0.01) var power_knock_down: float
@export_range(0, 1, 0.01) var power_big_hit: float
@export_range(0, 1, 0.01) var power_goal: float
@export_range(0, 1, 0.01) var power_save: float
@export_range(0, 1, 0.01) var power_deke: float
## Seconds each one lasts. The shot waits this long to be taken.
@export_range(1, 60, 0.5) var power_shot_time: float
@export_range(1, 60, 0.5) var power_speed_time: float
@export_range(1, 60, 0.5) var power_invincible_time: float
@export_range(1, 60, 0.5) var power_giant_time: float
@export_range(1, 60, 0.5) var power_tiny_time: float
## Times the hardest slap shot, and times his usual speed.
@export_range(1, 2, 0.05) var power_shot: float
@export_range(1, 2, 0.05) var power_speed: float
## Times his own size, how hard he hits, and times the goalie's own size.
@export_range(1, 2.5, 0.05) var power_giant_size: float
@export_range(1, 3, 0.05) var power_hit_force: float
## Seconds it takes him to grow, and to shrink again.
@export_range(0.1, 2, 0.05) var power_grow_time: float
@export_range(0.2, 1, 0.05) var power_tiny_size: float
## How near an opponent has to be for a deke to count, and for the computer to use one
## against him. How near the net it saves the others for.
@export_range(1, 10, 0.5) var power_foe_distance: float
@export_range(3, 30, 0.5) var power_net_distance: float

@export_group("Goofy stuff")
## How likely each one is with the Chaos slider all the way up: one that needs no reason, at a
## stop, and so many stops of rest after it.
@export_range(0, 1, 0.01) var goofy_chance: float
@export_range(0, 10, 1) var goofy_rest: int
## An ambulance for a man who is hurt, and it drives over him first.
@export_range(0, 1, 0.01) var goofy_ambulance: float
@export_range(0, 1, 0.01) var goofy_run_over: float
## A fire truck for a man with this many goals.
@export_range(0, 1, 0.01) var goofy_fire_truck: float
@export_range(1, 5, 1) var goofy_hot_goals: int
## He takes his stick to the referee, or the stands throw their trash at him.
@export_range(0, 1, 0.01) var goofy_beating: float
@export_range(0, 1, 0.01) var goofy_trash: float
## The biggest hits knock a man right out of his skates.
@export_range(0, 1, 0.01) var goofy_skates: float
## Seconds of the stop they take.
@export_range(1, 15, 0.5) var goofy_time: float
@export_range(1, 15, 0.5) var goofy_ambulance_time: float
@export_range(1, 15, 0.5) var goofy_hats_time: float
@export_range(1, 20, 0.5) var goofy_fan_time: float
## How near a skater has to come to a fan on the ice, and how fast, to run him over.
@export_range(0.3, 3, 0.05) var goofy_fan_reach: float
## Seconds he has before anybody can knock him down, so that everybody sees him first.
@export_range(0, 5, 0.1) var goofy_fan_grace: float
@export_range(0, 10, 0.1) var goofy_fan_speed: float

@export_group("Sliders")
## Only there for the sliders: how good every goalie is, 1 as his level says, and how
## far the computer's shooters miss.
@export_range(0.5, 1.5, 0.01) var goalie_skill: float = 1.0
@export_range(0.2, 3, 0.01) var computer_miss: float = 1.0
