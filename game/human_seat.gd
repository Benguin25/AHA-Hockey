class_name HumanSeat
extends RefCounted
## Which skater a human is playing, and when that changes. The sim never knows:
## the seat just decides which slot the human's input goes into.

var team: int
var skater: int


func _init(p_team: int, p_skater: int) -> void:
	team = p_team
	skater = p_skater


## Call after every sim tick.
func follow_play(sim: MatchSim) -> void:
	for e: SimEvent in sim.events:
		if e.type == SimEvent.PASS and e.skater == skater and e.other >= 0:
			skater = e.other
		elif e.type == SimEvent.PICKUP and e.team == team:
			skater = e.skater
		elif e.type == SimEvent.FACEOFF_SET:
			skater = sim.centre_of(team).id


## The switch button: whoever is closest to the puck, or the next closest if
## that is already you.
func switch_player(sim: MatchSim) -> void:
	# With a pass on its way to you, the button means a one-touch pass instead.
	if sim.puck.carrier == skater or sim.puck.pass_target == skater:
		return
	var best: int = skater
	var best_gap: float = INF
	for s: SkaterState in sim.skaters:
		if s.team != team or s.id == skater:
			continue
		var gap: float = s.pos.distance_to(sim.puck.flat_pos())
		if gap < best_gap:
			best_gap = gap
			best = s.id
	skater = best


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
