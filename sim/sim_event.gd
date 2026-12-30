class_name SimEvent
extends RefCounted
## Something that happened this tick. Sound, effects, stats and replays listen.

const SHOT := &"shot"
const GOAL := &"goal"
const POST := &"post"
const BOARDS := &"boards"
const GLASS := &"glass"
const NET := &"net"
const PICKUP := &"pickup"
const PUCK_LOST := &"puck_lost"
## A stick got to the puck but did not hold it: "bobble" by the man it was for,
## "deflect" by anyone else.
const TOUCH := &"touch"
## The puck hit a skater's body or skates.
const BODY := &"body"
const HARD_STOP := &"hard_stop"
const BUMP := &"bump"
const PUCK_RESET := &"puck_reset"
const PASS := &"pass"
## A teammate took the pass.
const PASS_DONE := &"pass_done"
## A shot that was going in hit the goalie.
const SAVE := &"save"
## The puck hit the goalie but was not going in.
const GOALIE_TOUCH := &"goalie_touch"
## He has it and play goes on, and then he covered it for a whistle.
const GOALIE_HOLD := &"goalie_hold"
const FREEZE := &"freeze"
const DEKE := &"deke"
const POKE := &"poke"
const STICK_LIFT := &"stick_lift"
const HIT := &"hit"
## Players are lined up, the puck was dropped, and who won it.
const FACEOFF_SET := &"faceoff_set"
const FACEOFF_DROP := &"faceoff_drop"
const FACEOFF_WON := &"faceoff_won"
const WHISTLE := &"whistle"
## Somebody took his goalie off (power 1) or wants him back (0). Detail "auto" if he went by himself.
const GOALIE_CALL := &"goalie_call"
## The extra man is on, and the goalie is on his way back to the net.
const GOALIE_OUT := &"goalie_out"
const GOALIE_BACK := &"goalie_back"
const PERIOD_START := &"period_start"
const PERIOD_END := &"period_end"
const GAME_END := &"game_end"
## The referee saw a foul, and lets play go on for now.
const ARM_UP := &"arm_up"
## A foul is called. Power is the seconds he gets, or 0 when it is a penalty
## shot for the other man.
const PENALTY := &"penalty"
const PENALTY_OVER := &"penalty_over"
## A penalty shot or shootout try is set up, and how it went: "scored" or "missed".
const SOLO_SET := &"solo_set"
const SOLO_DONE := &"solo_done"
## A turn in a duel is set up for this man against other, power turns after the first. Then how
## it went: "scored", "saved", "cleared", "time" or "out".
const TURN_SET := &"turn_set"
const TURN_DONE := &"turn_done"
## A pane of glass is gone. Skater is who went into it, or -1 for a shot.
const GLASS_BREAK := &"glass_break"
## A man went over the boards ("bench" or "glass"), and climbed back.
const OVER_BOARDS := &"over_boards"
const BACK_ON := &"back_on"
## A shot put the goalie on his back in the net. Team is his.
const GOALIE_DOWN := &"goalie_down"
## He is out of the game, and later somebody from the bench has his spot.
const INJURY := &"injury"
## His stick was knocked away and lies at pos, and he has one again: from the ice or the "bench".
const STICK_LOST := &"stick_lost"
const STICK_FOUND := &"stick_found"
const SUBSTITUTE := &"substitute"
## Two men come for him, on a "stretcher" or to help him "walk". Power is what happens on the way: see Carry.
const CARRY := &"carry"
## Somebody came on in this spot, during play or at a "stop". Other is who went off, as
## a place on the roster, not a skater.
const LINE_CHANGE := &"line_change"
## He shouts for the puck.
const CALL := &"call"
## Two men are asked if they want to fight, they start, and one of them won.
## Skater is who started the trouble, later the winner. Power of the last is
## the seconds both sit.
const FIGHT_OFFER := &"fight_offer"
const FIGHT_START := &"fight_start"
const FIGHT_OVER := &"fight_over"
## "landed", "blocked", "grab" or "missed". Power is how much it hurt.
const PUNCH := &"punch"
## The scorer starts celebrating. Power is which one: Celly.Kind.
const CELLY := &"celly"
## Now the whole team, round the scorer. Power is Celly.Together.
const TOGETHER := &"together"

## A person is the referee. He has to say what it was: detail is "penalty", "offside" or "icing"
## when he is asked about one play, and empty when he blew it himself.
const REF_ASK := &"ref_ask"
## Whether he was right, and what it was. Skater did it to other, if there was anybody.
const REF_RIGHT := &"ref_right"
const REF_WRONG := &"ref_wrong"
const REF_MISSED := &"ref_missed"
## He called offside or icing. A penalty is PENALTY as always.
const REF_CALL := &"ref_call"
## Somebody yells at him, and somebody knocked him over: "hit" or "shove".
const REF_YELL := &"ref_yell"
const REF_DOWN := &"ref_down"
## The referee flattened a player.
const REF_HIT := &"ref_hit"

## A team has filled its meter, and somebody used what was in it. Detail is one of Powers.NAMES.
const POWER_READY := &"power_ready"
const POWER := &"power"
## Something goofy goes on in this stop. Detail says what, see Goofy. Power picks how it goes.
const GOOFY := &"goofy"

var type: StringName
var tick: int
var pos: Vector3
## Skater involved, or -1.
var skater: int
## Speed in m/s where that makes sense.
var power: float
## Extra word: kind of shot or pass, or which part of the goalie was hit.
var detail: String
## Team it belongs to: the scoring team, or the goalie's team. -1 if neither.
var team: int
## Second skater involved (who a pass is for, who got hit), or -1.
var other: int


func _init(p_type: StringName, p_tick: int, p_pos: Vector3, p_skater: int = -1,
		p_power: float = 0.0, p_detail: String = "",
		p_team: int = -1, p_other: int = -1) -> void:
	type = p_type
	tick = p_tick
	pos = p_pos
	skater = p_skater
	power = p_power
	detail = p_detail
	team = p_team
	other = p_other


## A hit that put him on the ice, not just off balance.
func flattened() -> bool:
	return type == HIT and detail != "stagger"
