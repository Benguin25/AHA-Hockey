class_name ProSeat
extends HumanSeat
## Be a Pro: you are one man and nobody else, on the ice or on the bench.

## His place on the roster.
var man: int
## On the ice, or in the penalty box. Not on the bench.
var out: bool = true
## You shouted for the puck this tick.
var _asked: bool = false


func _init(p_team: int, p_man: int, sim: MatchSim) -> void:
	super(p_team, 0)
	man = p_man
	follow_play(sim)


func follow_play(sim: MatchSim) -> void:
	var now: int = Shifts.skater_of(sim, team, man)
	out = now >= 0
	# While he sits, the picture and the sounds stay with whoever is near the puck.
	skater = now if out else _closest(sim, -1)


## Seconds he still has to sit in the box, or 0. Another man's time may have to run first.
func box_left(sim: MatchSim) -> float:
	var me: SkaterState = sim.skaters[skater]
	if not out or me.place != SkaterState.Place.BOX:
		return 0.0
	var left: float = 0.0
	for p: Penalty in sim.ref.penalties:
		if p.skater == skater:
			left += p.left
	return left


func can_skip_box(sim: MatchSim) -> bool:
	return sim.solo == null and box_left(sim) > sim.tuning.box_skip_to


## The switch button calls for a pass instead.
func switch_player(sim: MatchSim) -> void:
	_asked = out and sim.puck.carrier != skater and not _pass_is_coming(sim)


func take_call() -> bool:
	var was: bool = _asked
	_asked = false
	return was
