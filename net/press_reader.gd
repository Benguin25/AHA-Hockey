class_name PressReader
extends RefCounted
## Turns a friend's frames into inputs for the sim. A press whose frames never
## arrived is given back as a quick tap. Both games use this, so what the friend
## expects to happen is what the host does.


## What one tick asks for. The sim helps with steering, so it gets its own copy.
class Order:
	extends RefCounted
	var number: int
	var switched: bool = false
	var frame: InputFrame
	var down: Array[bool] = [false, false, false, false, false, false, false]

	func input() -> SkaterInput:
		var i := SkaterInput.new()
		i.move = frame.move
		i.aim = frame.aim
		i.hands = frame.hands
		i.sprint = frame.sprint
		i.protect = frame.protect
		i.backward = frame.backward
		i.assist = frame.assist
		i.keep_puck = frame.keep_puck
		i.celly = frame.celly
		i.pull_goalie = frame.pull_goalie
		i.power = frame.power
		i.shoot = down[InputFrame.Press.SHOOT]
		i.pass_puck = down[InputFrame.Press.PASS]
		i.saucer = down[InputFrame.Press.SAUCER]
		i.deke = down[InputFrame.Press.DEKE]
		i.toe_drag = down[InputFrame.Press.TOE_DRAG]
		i.spin = down[InputFrame.Press.SPIN]
		i.one_hand = down[InputFrame.Press.ONE_HAND]
		return i


var _counts: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
var _owed: Array[bool] = [false, false, false, false, false, false, false]
var _was_down: Array[bool] = [false, false, false, false, false, false, false]


## Give the same frame again when the next one is late.
func read(frame: InputFrame) -> Order:
	var order := Order.new()
	order.number = frame.number
	order.frame = frame
	for i: int in InputFrame.BUTTONS:
		if frame.counts[i] != _counts[i]:
			_owed[i] = true
		if _owed[i]:
			# Held since before: let go for one tick first, so it counts as new.
			order.down[i] = not _was_down[i]
			_owed[i] = _was_down[i]
		else:
			order.down[i] = frame.down[i]
		_was_down[i] = order.down[i]
	order.switched = frame.counts[InputFrame.Press.SWITCH] != _counts[InputFrame.Press.SWITCH]
	_counts = frame.counts.duplicate()
	return order
