class_name Forecast
extends RefCounted
## The friend's own skater, right now. The host has not seen his latest keys yet,
## so this takes the newest snapshot and runs the real rules forward with them.
## Everyone else is assumed to keep doing what he was doing.

## Never look further ahead than this, however bad the connection.
const LONGEST: int = 45

var sim: MatchSim
var seat: HumanSeat
var host_seat: HumanSeat
## Sent, but not yet in a snapshot.
var _orders: Array[PressReader.Order] = []


func _init(p_sim: MatchSim, p_seat: HumanSeat, p_host_seat: HumanSeat) -> void:
	sim = p_sim
	seat = p_seat
	host_seat = p_host_seat


func waiting() -> int:
	return _orders.size()


func correct(snapshot: Snapshot) -> void:
	snapshot.load_into(sim)
	host_seat.skater = snapshot.seats[0]
	seat.skater = snapshot.seats[1]
	while not _orders.is_empty() and _orders[0].number <= snapshot.used_input:
		_orders.pop_front()
	for order: PressReader.Order in _orders:
		_advance(order)


func step(order: PressReader.Order) -> void:
	_orders.append(order)
	if _orders.size() > LONGEST:
		_orders.pop_front()
	_advance(order)


func _advance(order: PressReader.Order) -> void:
	if order.switched:
		seat.switch_player(sim)
	var inputs: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		inputs.append(_carry_on(s))
	var mine: SkaterInput = order.input()
	seat.assist(mine, sim)
	inputs[seat.skater] = mine
	# The same luck every time this tick is worked out again, or a shot would wobble.
	sim.rng.seed = order.number
	sim.tick(inputs)
	host_seat.follow_play(sim)
	seat.follow_play(sim)


## Same way, same buttons held, and no new moves.
func _carry_on(s: SkaterState) -> SkaterInput:
	var i := SkaterInput.new()
	i.move = (s.vel / sim.tuning.cruise_speed).limit_length(1.0)
	i.sprint = s.sprinting
	var ahead: Vector2 = s.pos + s.facing_dir() * 10.0
	i.aim = Vector3(ahead.x, 0.0, ahead.y)
	i.shoot = s.shoot_was_down
	i.pass_puck = s.pass_was_down
	i.saucer = s.saucer_was_down
	i.deke = s.deke_was_down
	i.toe_drag = s.toe_was_down
	i.spin = s.spin_was_down
	i.backward = s.backskating and not s.defending
	i.protect = s.protecting
	return i
