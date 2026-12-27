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


## The switch button calls for a pass instead.
func switch_player(sim: MatchSim) -> void:
	_asked = out and sim.puck.carrier != skater and not _pass_is_coming(sim)


func take_call() -> bool:
	var was: bool = _asked
	_asked = false
	return was
