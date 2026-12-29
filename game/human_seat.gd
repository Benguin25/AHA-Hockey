class_name HumanSeat
extends RefCounted
## Which skater a human is playing, and when that changes. The sim never knows:
## the seat just decides which slot the human's input goes into.

## A pass is still on its way to you while it moves at least this fast, in m/s,
## and is going to come at least this close to you, in metres.
const PASS_ALIVE: float = 3.0
const PASS_WIDE: float = 3.0

## Somebody without a stick only counts when there is nobody else, metres.
const NO_STICK: float = 100.0

var team: int
var skater: int
## The other humans on this team. You never get the skater of one of them, or they yours.
var mates: Array[HumanSeat] = []
## Your turn among them: the lowest one who is there takes the faceoffs.
var turn: int = 0
## He left, and the computer plays on for him.
var gone: bool = false


func _init(p_team: int, p_skater: int) -> void:
	team = p_team
	skater = p_skater


## Everybody in a match, in turn. With more people than men on the ice, the last ones watch.
static func share(seats: Array[HumanSeat], sim: MatchSim) -> void:
	for i: int in seats.size():
		seats[i].turn = i
		seats[i].mates.clear()
		for other: HumanSeat in seats:
			if other != seats[i] and other.team == seats[i].team:
				seats[i].mates.append(other)
	for seat: HumanSeat in seats:
		seat._line_up(sim)


## After the match. They hold on to each other, and would never be let go.
static func part(seats: Array[HumanSeat]) -> void:
	for seat: HumanSeat in seats:
		seat.mates.clear()


## His connection is back, and so is he.
func come_back(sim: MatchSim) -> void:
	gone = false
	if _is_mates(skater) or is_watching(sim):
		skater = _closest(sim, -1)


func is_first() -> bool:
	for mate: HumanSeat in mates:
		if not mate.gone and mate.turn < turn:
			return false
	return true


## More people than men: he watches from the box or the bench until one is back.
func is_watching(sim: MatchSim) -> bool:
	return sim.solo == null and sim.phase == MatchSim.Phase.PLAY and sim.skaters[skater].place != SkaterState.Place.ICE


## Call after every sim tick, for everybody in turn.
func follow_play(sim: MatchSim) -> void:
	if gone:
		return
	for e: SimEvent in sim.events:
		if e.type == SimEvent.PASS and (e.skater == skater or (e.skater < 0 and e.team == team and is_first())) and e.other >= 0 and not _is_mates(e.other):
			skater = e.other
		elif e.type == SimEvent.PICKUP and e.team == team and not _is_mates(e.skater) and _should_take(e.skater, sim):
			skater = e.skater
		elif e.type in [SimEvent.OVER_BOARDS, SimEvent.INJURY] and e.detail != "knockout" and e.skater == skater and sim.solo == null:
			skater = _closest(sim, skater)
		elif e.type == SimEvent.FIGHT_OFFER and e.detail == "on":
			_take_fighter(e, sim)
		elif e.type == SimEvent.TURN_SET or e.type == SimEvent.SOLO_SET and sim.config.mode == MatchConfig.Mode.SHOOTOUT:
			_take_turn(e, sim)
		elif e.type == SimEvent.SOLO_SET and e.team == team and not _is_mates(e.skater) and (is_first() or e.skater == skater):
			skater = e.skater
		elif e.type == SimEvent.FACEOFF_SET:
			_line_up(sim)
	if sim.solo == null and GoaliePull.is_leaving(sim, skater):
		skater = _closest(sim, skater)
	if not mates.is_empty() and is_watching(sim):
		skater = _closest(sim, skater)


## The first takes the centre, and each one after him whoever is closest and still free.
func _line_up(sim: MatchSim) -> void:
	var taken: Array[int] = []
	for mate: HumanSeat in mates:
		if not mate.gone and mate.turn < turn:
			taken.append(mate.skater)
	if taken.is_empty():
		skater = sim.centre_of(team).id
		return
	var best: int = _nearest(sim, taken)
	if best < 0 and skater in taken:
		# Nobody left on the ice: he watches as one who is not out there.
		for s: SkaterState in sim.skaters:
			if s.team == team and s.id not in taken and s.id not in sim.extras:
				best = s.id
	if best >= 0:
		skater = best


## With one man each on the ice, the people on a team take turns being him. The others watch.
func _take_turn(e: SimEvent, sim: MatchSim) -> void:
	var man: int = e.skater if e.team == team else e.other
	if man < 0:
		return
	var line: Array[HumanSeat] = [self]
	for mate: HumanSeat in mates:
		if not mate.gone:
			line.append(mate)
	line.sort_custom(func(a: HumanSeat, b: HumanSeat) -> bool: return a.turn < b.turn)
	var round_now: int = int(e.power) / 2 if e.type == SimEvent.TURN_SET else sim.shootout.tries[team].size()
	var place: int = posmod(line.find(self) - round_now, line.size())
	if place == 0:
		skater = man
		return
	for s: SkaterState in sim.skaters:
		if s.team == team and s.id != man and s.id not in sim.extras:
			place -= 1
			if place == 0:
				skater = s.id


## Both said yes: you are the one from your team who fights. With several of you, whoever is
## him already, or else the first.
func _take_fighter(e: SimEvent, sim: MatchSim) -> void:
	for id: int in [e.skater, e.other]:
		if sim.skaters[id].team == team and not _is_mates(id) and is_first():
			skater = id


func _is_mates(id: int) -> bool:
	for mate: HumanSeat in mates:
		if not mate.gone and mate.skater == id:
			return true
	return false


## Somebody nobody was playing got the puck: the closest human takes him.
func _should_take(id: int, sim: MatchSim) -> bool:
	if id == skater:
		return true
	var spot: Vector2 = sim.skaters[id].pos
	var ours: float = sim.skaters[skater].pos.distance_to(spot)
	for mate: HumanSeat in mates:
		if mate.gone:
			continue
		var his: float = sim.skaters[mate.skater].pos.distance_to(spot)
		if his < ours or (his == ours and mate.turn < turn):
			return false
	return true


## Whoever is closest to the puck, leaving out one and whoever your friends have.
func _closest(sim: MatchSim, but: int) -> int:
	var taken: Array[int] = [but]
	for mate: HumanSeat in mates:
		if not mate.gone:
			taken.append(mate.skater)
	var best: int = _nearest(sim, taken)
	return best if best >= 0 else skater


## -1 if nobody is left.
func _nearest(sim: MatchSim, taken: Array[int]) -> int:
	var best: int = -1
	var best_gap: float = INF
	for s: SkaterState in sim.active:
		if s.team != team or s.place != SkaterState.Place.ICE or s.id in taken or GoaliePull.is_leaving(sim, s.id):
			continue
		var gap: float = s.pos.distance_to(sim.puck.flat_pos())
		if s.stickless:
			gap += NO_STICK
		if gap < best_gap:
			best_gap = gap
			best = s.id
	return best


## The sim remembers who a pass was for until somebody touches it. Once it has
## gone by him or died it is a loose puck like any other.
func _pass_is_coming(sim: MatchSim) -> bool:
	if sim.puck.carrier != PuckState.NOBODY or sim.puck.pass_target != skater:
		return false
	var way := Vector2(sim.puck.vel.x, sim.puck.vel.z)
	var me: SkaterState = sim.skaters[skater]
	var gap: Vector2 = me.pos - sim.puck.flat_pos()
	# Both of you are moving, so it is about how the puck moves next to you.
	var closing: Vector2 = way - me.vel
	if way.length() < PASS_ALIVE or gap.dot(closing) <= 0.0:
		return false
	return absf(gap.cross(closing.normalized())) < PASS_WIDE


## The switch button: whoever is closest to the puck, or the next closest if
## that is already you.
func switch_player(sim: MatchSim) -> void:
	# With a pass on its way to you, the button means a one-touch pass instead.
	if sim.fight != null and sim.fight.stage != Fight.Stage.OFFER and sim.fight.side_of(skater) >= 0:
		return
	if sim.puck.carrier == skater or _pass_is_coming(sim):
		return
	# With our goalie holding it, the button is his pass.
	if sim.phase == MatchSim.Phase.PLAY and sim.held_by == team:
		return
	skater = _closest(sim, skater)


## Helps you onto a pass: with no keys held you skate to it, and with keys held
## your steering bends towards it.
func assist(input: SkaterInput, sim: MatchSim) -> void:
	if sim.skaters[skater].stickless or sim.puck.pass_target != skater or sim.puck.carrier != PuckState.NOBODY:
		return
	var s: SkaterState = sim.skaters[skater]
	var meet: Vector3 = IceSense.meet_puck(sim, s)
	var away: Vector2 = Vector2(meet.x, meet.z) - s.pos
	var pull: Vector2 = away.limit_length(1.0)
	input.move = pull if input.move.length() < 0.1 else input.move.lerp(pull, sim.tuning.receive_assist)
