class_name EventMail
extends RefCounted
## Sends what happened (goals, hits, saves) with every snapshot until the friend
## says he has it, so nothing is lost and nothing waits for a resend.

const TYPES: Array[StringName] = [
	SimEvent.SHOT, SimEvent.GOAL, SimEvent.POST, SimEvent.BOARDS, SimEvent.GLASS, SimEvent.NET, SimEvent.PICKUP,
	SimEvent.PUCK_LOST, SimEvent.HARD_STOP, SimEvent.BUMP, SimEvent.PUCK_RESET, SimEvent.PASS, SimEvent.PASS_DONE,
	SimEvent.SAVE, SimEvent.GOALIE_TOUCH, SimEvent.FREEZE, SimEvent.DEKE, SimEvent.POKE, SimEvent.STICK_LIFT,
	SimEvent.HIT, SimEvent.FACEOFF_SET, SimEvent.FACEOFF_DROP, SimEvent.FACEOFF_WON, SimEvent.WHISTLE,
	SimEvent.PERIOD_START, SimEvent.PERIOD_END, SimEvent.GAME_END, SimEvent.TOUCH, SimEvent.BODY,
	SimEvent.ARM_UP, SimEvent.PENALTY, SimEvent.PENALTY_OVER, SimEvent.SOLO_SET, SimEvent.SOLO_DONE,
	SimEvent.GLASS_BREAK, SimEvent.OVER_BOARDS, SimEvent.BACK_ON, SimEvent.GOALIE_DOWN, SimEvent.INJURY, SimEvent.SUBSTITUTE,
	SimEvent.FIGHT_OFFER, SimEvent.FIGHT_START, SimEvent.FIGHT_OVER, SimEvent.PUNCH, SimEvent.GOALIE_HOLD, SimEvent.CELLY, SimEvent.TOGETHER, SimEvent.CARRY, SimEvent.STICK_LOST, SimEvent.STICK_FOUND,
	SimEvent.GOALIE_CALL, SimEvent.GOALIE_OUT, SimEvent.GOALIE_BACK, SimEvent.CALL, SimEvent.TURN_SET, SimEvent.TURN_DONE,
	SimEvent.POWER_READY, SimEvent.POWER, SimEvent.GOOFY]
const DETAILS: Array[String] = [
	"", "wrist", "slap", "one_timer", "pass", "saucer", "won", "missed", "down", "stagger",
	"body", "pads", "glove", "blocker", "bobble", "deflect",
	"deke", "toe_drag", "spin", "one_hand", "trip",
	"tripping", "hooking", "high_stick", "interference", "boarding", "charging",
	"offside", "icing", "penalty", "shootout", "penalty_shot", "scored",
	"smash", "bench", "glass", "injury", "cross", "slash", "cross_checking", "slashing",
	"landed", "blocked", "grab", "knockout", "decision",
	"fight", "on", "no", "stretcher", "walk", "over_glass", "over_bench", "delay_of_game", "auto", "draw", "roughing", "saved", "cleared", "time", "out",
	"mega", "mega_shot", "speed", "invincible", "giant", "tiny_goalie",
	"ambulance", "run_over", "fire_truck", "hats", "hot_dogs", "trash", "ref_beating", "zamboni", "fan", "fan_down", "shirt_cannon", "mascots", "stands"]
const SIZE: int = 18
const MOST: int = 32
## One message with the snapshot in it stays under this many bytes, so it travels as one packet
## everywhere, also over Tailscale. More events than fit go with the next one.
const ROOM: int = 1200

## Host: not confirmed yet, oldest first. The first one has this number.
var _waiting: Array[SimEvent] = []
var _first: int = 1
## Friend: number of the last one taken out.
var last: int = 0


func post(events: Array[SimEvent]) -> void:
	_waiting.append_array(events)


func confirm(number: int) -> void:
	while _first <= number and not _waiting.is_empty():
		_waiting.pop_front()
		_first += 1


func waiting() -> int:
	return _waiting.size()


func write(p: Packet) -> void:
	var count: int = clampi((ROOM - p.bytes.size() - 5) / SIZE, 1, mini(_waiting.size(), MOST)) if not _waiting.is_empty() else 0
	p.put_u32(_first)
	p.put_u8(count)
	for i: int in count:
		var e: SimEvent = _waiting[i]
		p.put_u8(TYPES.find(e.type))
		p.put_u8(maxi(DETAILS.find(e.detail), 0))
		p.put_u32(e.tick)
		for axis: int in 3:
			p.put_pos(e.pos[axis])
		p.put_half(e.power)
		p.put_i8(e.skater)
		p.put_i8(e.other)
		p.put_i8(e.team)


## Only the ones not seen before, in order.
func read(p: Packet, side: Side) -> Array[SimEvent]:
	var fresh: Array[SimEvent] = []
	var first: int = p.get_u32()
	var count: int = p.get_u8()
	# A gap cannot happen between two honest games.
	if first > last + 1 or count > MOST:
		p.bad = true
	for i: int in count:
		var type: int = p.get_u8()
		var detail: int = p.get_u8()
		var tick: int = p.get_u32()
		var at := Vector3.ZERO
		for axis: int in 3:
			at[axis] = p.get_pos()
		var power: float = p.get_half()
		var skater: int = p.get_i8()
		var other: int = p.get_i8()
		var team: int = p.get_i8()
		if type >= TYPES.size() or detail >= DETAILS.size() or team < -1 or team > 1:
			p.bad = true
		if skater < -1 or skater >= side.count() or other < -1 or other >= side.count():
			p.bad = true
		if p.bad:
			return []
		if first + i > last:
			fresh.append(SimEvent.new(TYPES[type], tick, side.place(at), side.skater(skater), power, DETAILS[detail],
				side.team(team), side.skater(other)))
	last = maxi(last, first + count - 1)
	return fresh
