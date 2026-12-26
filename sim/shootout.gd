class_name Shootout
extends RefCounted
## Who scored in the shootout: turn about, a few rounds each, then sudden death.

var rounds: int
var first: int
## Results in order for each team: 1 scored, 0 missed.
var tries: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]


func _init(p_rounds: int, p_first: int) -> void:
	rounds = p_rounds
	first = p_first


func made(team: int) -> int:
	return tries[team].count(1)


func next_team() -> int:
	return first if tries[first].size() <= tries[1 - first].size() else 1 - first


## The team nobody can catch any more, or -1.
func winner() -> int:
	var sudden: bool = mini(tries[0].size(), tries[1].size()) >= rounds
	if sudden and tries[0].size() != tries[1].size():
		return -1
	for team: int in 2:
		if made(team) - made(1 - team) > maxi(rounds - tries[1 - team].size(), 0):
			return team
	return -1
