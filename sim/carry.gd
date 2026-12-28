class_name Carry
extends RefCounted
## Somebody who cannot leave the ice by himself: knocked out in a fight, or hurt in a hit.
## The stop is longer while two men take him off. The sim only waits. Who, how and what goes
## wrong on the way is in the event.

const STRETCHER: String = "stretcher"
const WALK: String = "walk"
## What happens on the way, added up: they drop him, and he shows that he is fine.
const DROPPED: int = 1
const THUMBS_UP: int = 2


## The whistle went. Whoever is hurt on the ice gets help.
static func at_stop(sim: MatchSim) -> void:
	sim.carried = -1
	if sim.config.periods == 0:
		return
	for s: SkaterState in sim.skaters:
		if s.hurt and s.place == SkaterState.Place.ICE:
			take(sim, s, sim.rng.randf() < sim.tuning.injury_stretcher)
			return


static func take(sim: MatchSim, s: SkaterState, lying: bool) -> void:
	sim.carried = s.id
	var how: int = 0
	if sim.rng.randf() < sim.tuning.carry_drop_chance:
		how += DROPPED
	if sim.rng.randf() < sim.tuning.carry_thumb_chance:
		how += THUMBS_UP
	sim.emit(SimEvent.CARRY, sim.on_ice(s.pos), s.id, float(how), STRETCHER if lying else WALK, s.team)


## Seconds of the stop that belong to the men who help him.
static func time(sim: MatchSim) -> float:
	return sim.tuning.carry_time if sim.carried >= 0 and sim.config.periods > 0 else 0.0
