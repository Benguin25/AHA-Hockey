class_name InputFrame
extends RefCounted
## One tick of a friend's keys and mouse. Every press is also counted, so if the
## messages that held it are lost the host still sees that it happened.

enum Press { SHOOT, PASS, SAUCER, DEKE, TOE_DRAG, SPIN, ONE_HAND, SWITCH }
const PRESSES: int = 8
## All but the last are held down like in SkaterInput.
const BUTTONS: int = 7

var number: int = 0
var move := Vector2.ZERO
var aim := Vector3.ZERO
var hands: float = 0.0
var sprint: bool = false
var protect: bool = false
var backward: bool = false
var assist: bool = false
var keep_puck: bool = false
## Which celebration he asks for: Celly.Kind.
var celly: int = 0
var pull_goalie: bool = false
## Uses his powerup.
var power: bool = false
## In the order of Press: is it down now.
var down: Array[bool] = [false, false, false, false, false, false, false]
var counts: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]


## Takes what the keyboard and mouse say, and counts what is newly pressed.
static func take(input: SkaterInput, switched: bool, last: InputFrame) -> InputFrame:
	var f := InputFrame.new()
	f.number = last.number + 1
	# Rounded like it will be on the wire, so both games work from the same numbers.
	f.move = (input.move.limit_length(1.0) * 127.0).round() / 127.0
	f.aim = (input.aim * Packet.POS_STEPS).round() / Packet.POS_STEPS
	f.hands = roundf(clampf(input.hands, -1.0, 1.0) * 127.0) / 127.0
	f.sprint = input.sprint
	f.protect = input.protect
	f.backward = input.backward
	f.assist = input.assist
	f.keep_puck = input.keep_puck
	f.celly = input.celly
	f.pull_goalie = input.pull_goalie
	f.power = input.power
	f.down = [input.shoot, input.pass_puck, input.saucer, input.deke, input.toe_drag, input.spin, input.one_hand]
	f.counts = last.counts.duplicate()
	for i: int in f.down.size():
		if f.down[i] and not last.down[i]:
			f.counts[i] = (f.counts[i] + 1) & 0xff
	if switched:
		f.counts[Press.SWITCH] = (f.counts[Press.SWITCH] + 1) & 0xff
	return f


## The cellies stand between the last one and the others.
static func _bit(i: int) -> int:
	return 15 if i == Press.ONE_HAND else 3 + i


func write(p: Packet, side: Side) -> void:
	var way: Vector2 = side.flat(move)
	p.put_i8(roundi(way.x * 127.0))
	p.put_i8(roundi(way.y * 127.0))
	var at: Vector3 = side.place(aim)
	p.put_pos(at.x)
	p.put_pos(at.y)
	p.put_pos(at.z)
	p.put_i8(roundi(hands * 127.0))
	var bits: int = int(sprint) | int(protect) << 1 | int(backward) << 2
	for i: int in down.size():
		bits |= int(down[i]) << _bit(i)
	bits |= (celly & 7) << 9 | (celly >> 3) << 14 | int(assist) << 12 | int(keep_puck) << 13
	p.put_u16(bits)
	p.put_u8(int(pull_goalie) | int(power) << 1)
	for i: int in PRESSES:
		p.put_u8(counts[i])


## Already on the host's side of the rink.
static func read(p: Packet, p_number: int) -> InputFrame:
	var f := InputFrame.new()
	f.number = p_number
	var x: float = p.get_i8() / 127.0
	f.move = Vector2(x, p.get_i8() / 127.0).limit_length(1.0)
	f.aim.x = p.get_pos()
	f.aim.y = clampf(p.get_pos(), 0.0, 5.0)
	f.aim.z = p.get_pos()
	f.hands = clampf(p.get_i8() / 127.0, -1.0, 1.0)
	var bits: int = p.get_u16()
	var more: int = p.get_u8()
	f.pull_goalie = more & 1 != 0
	f.power = more & 2 != 0
	f.sprint = bits & 1 != 0
	f.protect = bits & 2 != 0
	f.backward = bits & 4 != 0
	f.assist = bits & 4096 != 0
	f.keep_puck = bits & 8192 != 0
	f.celly = mini(bits >> 9 & 7 | (bits >> 14 & 1) << 3, Celly.COUNT)
	for i: int in f.down.size():
		f.down[i] = bits >> _bit(i) & 1 != 0
	for i: int in PRESSES:
		f.counts[i] = p.get_u8()
	return f
