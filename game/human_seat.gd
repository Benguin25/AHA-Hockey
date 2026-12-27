class_name HumanSeat
extends RefCounted
## Which skater a human is playing, and when that changes. The sim never knows:
## the seat just decides which slot the human's input goes into.

## A pass is still on its way to you while it moves at least this fast, in m/s,
## and is going to come at least this close to you, in metres.
const PASS_ALIVE: float = 3.0
const PASS_WIDE: float = 3.0

var team: int
var skater: int
## Co-op: the other human on this team. He never gets your skater, or you his.
var mate: HumanSeat = null
## The one of the two who takes the faceoffs.
var first: bool = true


func _init(p_team: int, p_skater: int) -> void:
	team = p_team
	skater = p_skater


## Two humans on one team. The first keeps the centre.
static func share(a: HumanSeat, b: HumanSeat, sim: MatchSim) -> void:
	a.mate = b
	b.mate = a
	b.first = false
	b.skater = b._closest(sim, a.skater)


## Call after every sim tick. With two humans, the first one first.
func follow_play(sim: MatchSim) -> void:
	for e: SimEvent in sim.events:
		if e.type == SimEvent.PASS and (e.skater == skater or (e.skater < 0 and e.team == team and (mate == null or first))) and e.other >= 0 and not _is_mates(e.other):
			skater = e.other
		elif e.type == SimEvent.PICKUP and e.team == team and not _is_mates(e.skater) and _should_take(e.skater, sim):
			skater = e.skater
		elif e.type in [SimEvent.OVER_BOARDS, SimEvent.INJURY] and e.skater == skater and sim.solo == null:
			skater = _closest(sim, skater)
		elif e.type == SimEvent.FIGHT_OFFER and e.detail == "on":
			_take_fighter(e, sim)
		elif e.type == SimEvent.SOLO_SET and e.team == team and not _is_mates(e.skater) and (mate == null or first or e.skater == skater):
			skater = e.skater
		elif e.type == SimEvent.FACEOFF_SET:
			var centre: int = sim.centre_of(team).id
			skater = centre if first else _closest(sim, centre)


## Both said yes: you are the one from your team who fights. In co-op whoever is
## him already, or else the first of you.
func _take_fighter(e: SimEvent, sim: MatchSim) -> void:
	for id: int in [e.skater, e.other]:
		if sim.skaters[id].team == team and not _is_mates(id) and (mate == null or first):
			skater = id


func _is_mates(id: int) -> bool:
	return mate != null and mate.skater == id


## Somebody nobody was playing got the puck: the closer human takes him.
func _should_take(id: int, sim: MatchSim) -> bool:
	if mate == null or id == skater:
		return true
	var spot: Vector2 = sim.skaters[id].pos
	var ours: float = sim.skaters[skater].pos.distance_to(spot)
	var his: float = sim.skaters[mate.skater].pos.distance_to(spot)
	return ours < his or (ours == his and first)


## Whoever is closest to the puck, leaving out one and whoever your friend has.
func _closest(sim: MatchSim, but: int) -> int:
	var best: int = skater
	var best_gap: float = INF
	for s: SkaterState in sim.active:
		if s.team != team or s.id == but or _is_mates(s.id):
			continue
		var gap: float = s.pos.distance_to(sim.puck.flat_pos())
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
	if sim.puck.pass_target != skater or sim.puck.carrier != PuckState.NOBODY:
		return
	var s: SkaterState = sim.skaters[skater]
	var meet: Vector3 = IceSense.meet_puck(sim, s)
	var away: Vector2 = Vector2(meet.x, meet.z) - s.pos
	var pull: Vector2 = away.limit_length(1.0)
	input.move = pull if input.move.length() < 0.1 else input.move.lerp(pull, sim.tuning.receive_assist)
