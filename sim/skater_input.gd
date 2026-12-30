class_name SkaterInput
extends RefCounted
## One tick of intent for one skater. Local human, remote human and AI all fill
## in this same struct, and the sim cannot tell which it was.

## Desired direction on the ice (x across, y = z along). Length 0 to 1.
var move := Vector2.ZERO
## World point being aimed at. A height above the ice asks for a lifted shot.
var aim := Vector3.ZERO
## With the puck: carries it to a side of him by hand, -1 all the way left to 1 all the way right.
## 0 leaves it where he aims.
var hands: float = 0.0
## Wants help keeping a shot on what it is aimed at.
var assist: bool = false
var sprint: bool = false
## With the puck: tap for a wrist shot, hold for a slap shot. Held while a pass
## arrives: one-timer. Without the puck: body check.
var shoot: bool = false
## Winding up, but he changed his mind: no shot after all.
var keep_puck: bool = false
## With the puck: pass on release, harder the longer it was held.
var pass_puck: bool = false
## With the puck: saucer pass. Without: stick lift.
var saucer: bool = false
## With the puck: deke. Without: poke check.
var deke: bool = false
## With the puck: drag it back across, or spin all the way round.
var toe_drag: bool = false
var spin: bool = false
## With the puck: reach round him with one hand.
var one_hand: bool = false
## Skate backwards while held.
var backward: bool = false
## With the puck: keep it away from the nearest opponent.
var protect: bool = false
## With line changes: go off early, or never mind. Shout for the puck.
## Neither is sent online, where nobody changes lines.
var change: bool = false
var want_puck: bool = false
## Takes the goalie off for one more skater, or puts him back.
var pull_goalie: bool = false
## Uses the powerup his team has earned.
var power: bool = false
## After a goal: which celebration, 1 to 4, or 0.
var celly: int = 0
## Practice helper: drop a fresh puck on this skater's stick.
var call_puck: bool = false
