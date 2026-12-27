class_name RuleSliders
extends Resource
## All the sliders. They multiply the values in sim.tres, so tuning the game
## there (or with F1) still counts in every position.

@export var all: Array[RuleSlider]


## Every pick has to be a position its slider has.
func good(picks: Array[int]) -> bool:
	if picks.size() != all.size():
		return false
	for i: int in all.size():
		if picks[i] < 0 or picks[i] >= all[i].steps.size():
			return false
	return true


## Fills `into` with the base values, changed by where the sliders stand.
func apply(base: SimTuning, picks: Array[int], into: SimTuning) -> void:
	for p: Dictionary in base.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			into.set(p["name"], base.get(p["name"]))
	for i: int in all.size():
		for value: StringName in all[i].factors:
			into.set(value, float(into.get(value)) * all[i].factors[value][picks[i]])
