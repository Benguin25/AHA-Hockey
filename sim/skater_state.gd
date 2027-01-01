class_name SkaterState
extends RefCounted

## On the ice, in the penalty box, on the bench, standing by while one man takes
## a penalty shot, or on the wrong side of the boards after a hit.
enum Place { ICE, BOX, BENCH, ASIDE, OVER }

var id: int = 0
var place: Place = Place.ICE
var team: int = 0
## Which name on his team's roster is playing this spot.
var man: int = 0
## How good he is, as Skills.Skater numbers them. Empty means average at everything.
var skills := PackedInt32Array()
var pos := Vector2.ZERO
var vel := Vector2.ZERO
## Direction the body faces, in radians. 0 is +x, PI/2 is +z.
var facing: float = 0.0
## Where the stick points relative to the body, in radians.
var stick_angle: float = 0.0
## He shoots left: the blade is on his left side.
var left: bool = false
var stamina: float = 1.0
var winded: bool = false
## What is left in him for this shift, 0 to 1. Only runs down when there are lines (Shifts).
var energy: float = 1.0
## The coach wants him off, for how many seconds already, or he is going by himself.
var called: bool = false
var called_for: float = 0.0
var wants_off: bool = false
var change_was_down: bool = false
## Seconds his shout for the puck still counts.
var wants_puck: float = 0.0
var call_was_down: bool = false
var sprinting: bool = false
var stopping: bool = false
## How fast his path is bending and his body turning, in radians a second.
var turn_speed: float = 0.0
var body_spin: float = 0.0
## How far his legs have got into a push or a stop, 0 to 1.
var push: float = 0.0
## Seconds the shoot button has been held with the puck. 0 when not shooting.
var windup: float = 0.0
## Seconds into bringing the stick down on a slap shot, 0 until he lets go.
var swing: float = 0.0
var shoot_was_down: bool = false
var pickup_wait: float = 0.0
## The puck just bounced off his stick or body: he cannot hold it yet, but he is
## still in its way.
var fumble_left: float = 0.0
## Just got it, maybe by his skates: this long to bring it to the blade before it counts as lost.
var gather_left: float = 0.0
## Seconds the pass button has been held with the puck.
var pass_charge: float = 0.0
## The same for a saucer pass.
var saucer_charge: float = 0.0
var pass_was_down: bool = false
## Pressed shoot or pass just before the puck got here: seconds it still counts.
var early_shot: float = 0.0
var early_pass: float = 0.0
## The other team has the puck, so back up facing it instead of turning away.
var defending: bool = false
var backskating: bool = false
var saucer_was_down: bool = false
var deke_was_down: bool = false
## Seconds left in the current deke, and until the next one is allowed.
var deke_left: float = 0.0
var deke_wait: float = 0.0
## -1 left, +1 right.
var deke_side: float = 1.0
## Which one it is: Dekes.Kind.
var deke_kind: int = 0
var toe_was_down: bool = false
var spin_was_down: bool = false
var one_hand_was_down: bool = false
var pull_was_down: bool = false
var power_was_down: bool = false
## The powerup he is using, as Powers.Kind, and for how many seconds more.
var power: int = 0
var power_left: float = 0.0
var protecting: bool = false
## Direction to the nearest opponent, for protecting the puck.
var threat_angle: float = 0.0
## Stick back, waiting to hit a pass first time.
var one_timer_ready: bool = false
## Seconds left in the lunge of a body check, and until the next one.
var check_left: float = 0.0
var check_wait: float = 0.0
## How much longer holding the button hits whoever comes near.
var check_hold: float = 0.0
var poke_left: float = 0.0
var poke_wait: float = 0.0
## One poke gets one try at the puck.
var poke_used: bool = false
var lift_wait: float = 0.0
## His stick is being held up: he cannot play the puck.
var lifted_left: float = 0.0
## Knocked off balance: no control for this long.
var stun_left: float = 0.0
## Flat on the ice rather than just staggered.
var down: bool = false
## Knocked down and still sliding from it: the boards may not hold him.
var flying: bool = false
## Metres he has slid since that hit.
var flew: float = 0.0
## Out of the game. Stays down until the next stop.
var hurt: bool = false
## Knocked out of his hands: where his stick lies, and which way it points.
var stickless: bool = false
var stick_at := Vector2.ZERO
var stick_turn: float = 0.0
## Seconds until he is back from over the boards.
var away_left: float = 0.0
## He slid into the boards this fast in this tick. Used up straight away.
var wall_speed: float = 0.0
## After getting up, he cannot be knocked over again for this long.
var steady_left: float = 0.0
## A teammate won a fight: sprinting costs less for this long.
var fired_left: float = 0.0
## Seconds since he had the puck, and at full speed without a break. The referee
## asks for both.
var since_puck: float = 100.0
var run_up: float = 0.0


func facing_dir() -> Vector2:
	return Vector2.from_angle(facing)


## Clears every move in progress and stands still, for a faceoff.
func stand_ready(p_facing: float) -> void:
	vel = Vector2.ZERO
	facing = p_facing
	stickless = false
	stick_angle = 0.0
	sprinting = false
	stopping = false
	turn_speed = 0.0
	body_spin = 0.0
	push = 0.0
	windup = 0.0
	swing = 0.0
	pass_charge = 0.0
	saucer_charge = 0.0
	deke_left = 0.0
	protecting = false
	one_timer_ready = false
	check_left = 0.0
	check_hold = 0.0
	poke_left = 0.0
	lifted_left = 0.0
	stun_left = 0.0
	down = false
	flying = false
	flew = 0.0
	away_left = 0.0
	wall_speed = 0.0
	pickup_wait = 0.0
	fumble_left = 0.0
	gather_left = 0.0
	early_shot = 0.0
	early_pass = 0.0
	backskating = false
	since_puck = 100.0
	run_up = 0.0


func copy_from(other: SkaterState) -> void:
	id = other.id
	team = other.team
	man = other.man
	skills = other.skills
	left = other.left
	place = other.place
	pos = other.pos
	vel = other.vel
	facing = other.facing
	stick_angle = other.stick_angle
	stamina = other.stamina
	winded = other.winded
	energy = other.energy
	called = other.called
	called_for = other.called_for
	wants_off = other.wants_off
	change_was_down = other.change_was_down
	wants_puck = other.wants_puck
	call_was_down = other.call_was_down
	sprinting = other.sprinting
	stopping = other.stopping
	turn_speed = other.turn_speed
	body_spin = other.body_spin
	push = other.push
	windup = other.windup
	swing = other.swing
	shoot_was_down = other.shoot_was_down
	pickup_wait = other.pickup_wait
	fumble_left = other.fumble_left
	gather_left = other.gather_left
	pass_charge = other.pass_charge
	saucer_charge = other.saucer_charge
	pass_was_down = other.pass_was_down
	early_shot = other.early_shot
	early_pass = other.early_pass
	defending = other.defending
	backskating = other.backskating
	saucer_was_down = other.saucer_was_down
	deke_was_down = other.deke_was_down
	deke_left = other.deke_left
	deke_wait = other.deke_wait
	deke_side = other.deke_side
	deke_kind = other.deke_kind
	toe_was_down = other.toe_was_down
	spin_was_down = other.spin_was_down
	one_hand_was_down = other.one_hand_was_down
	pull_was_down = other.pull_was_down
	power_was_down = other.power_was_down
	power = other.power
	power_left = other.power_left
	protecting = other.protecting
	threat_angle = other.threat_angle
	one_timer_ready = other.one_timer_ready
	check_left = other.check_left
	check_wait = other.check_wait
	check_hold = other.check_hold
	poke_left = other.poke_left
	poke_wait = other.poke_wait
	lift_wait = other.lift_wait
	lifted_left = other.lifted_left
	stun_left = other.stun_left
	steady_left = other.steady_left
	poke_used = other.poke_used
	down = other.down
	flying = other.flying
	flew = other.flew
	hurt = other.hurt
	stickless = other.stickless
	stick_at = other.stick_at
	stick_turn = other.stick_turn
	away_left = other.away_left
	fired_left = other.fired_left
	since_puck = other.since_puck
	run_up = other.run_up
