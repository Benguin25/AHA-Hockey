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
const HARD_STOP := &"hard_stop"
const BUMP := &"bump"
const PUCK_RESET := &"puck_reset"

var type: StringName
var tick: int
var pos: Vector3
## Skater involved, or -1.
var skater: int
## Speed in m/s where that makes sense.
var power: float
## Extra word: "wrist" or "slap" for shots, scoring team for goals.
var detail: String


func _init(p_type: StringName, p_tick: int, p_pos: Vector3, p_skater: int = -1,
		p_power: float = 0.0, p_detail: String = "") -> void:
	type = p_type
	tick = p_tick
	pos = p_pos
	skater = p_skater
	power = p_power
	detail = p_detail
