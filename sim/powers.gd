class_name Powers
extends RefCounted
## Powerups. Each team fills its own meter with hits, goals, saves and dekes. A full one
## is a powerup, and whoever on that team presses the button gets it.

enum Kind { NONE, SHOT, SPEED, INVINCIBLE, GIANT, TINY }
## What the events call them.
const NAMES: Array[String] = ["", "mega_shot", "speed", "invincible", "giant", "tiny_goalie"]

## How full each team's is, 0 to 1, and what it is once it is full.
var meter: Array[float] = [0.0, 0.0]
var ready: Array[int] = [Kind.NONE, Kind.NONE]


func copy() -> Powers:
	var made := Powers.new()
	made.meter = meter.duplicate()
	made.ready = ready.duplicate()
	return made


static func has(s: SkaterState, kind: Kind) -> bool:
	return s.power == kind


## Nobody knocks him over or takes the puck off him, and he runs through people.
static func is_unstoppable(s: SkaterState) -> bool:
	return s.power == Kind.INVINCIBLE or s.power == Kind.GIANT


static func size_of(s: SkaterState, t: SimTuning) -> float:
	if s.power != Kind.GIANT:
		return 1.0
	# Bit by bit, or the puck would be left behind.
	return lerpf(1.0, t.power_giant_size, clampf(minf(t.power_giant_time - s.power_left, s.power_left) / t.power_grow_time, 0.0, 1.0))


static func goalie_size(g: GoalieState, t: SimTuning) -> float:
	return t.power_tiny_size if g.tiny_left > 0.0 else 1.0


## The computer uses it when it helps. A team with a person on it leaves it to him.
static func wants(sim: MatchSim, s: SkaterState) -> bool:
	if sim.powers == null or sim.phase != MatchSim.Phase.PLAY or sim.powers.ready[s.team] == Kind.NONE or s.power != Kind.NONE or s.stun_left > 0.0 or sim.has_person(s.team):
		return false
	var t: SimTuning = sim.tuning
	var mine: bool = sim.puck.carrier == s.id
	var to_net: float = s.pos.distance_to(Vector2(0.0, sim.rink.goal_line_z() * MatchSim.attack_dir(s.team)))
	match sim.powers.ready[s.team]:
		Kind.SHOT, Kind.TINY:
			return mine and to_net < t.power_net_distance
		Kind.SPEED:
			return mine
	var foe: SkaterState = IceSense.nearest_opponent(sim, s.pos, s.team)
	return foe != null and foe.pos.distance_to(s.pos) < t.power_foe_distance and (mine or sim.puck.carrier == foe.id)


## After everything else in a tick.
func step(sim: MatchSim, inputs: Array[SkaterInput]) -> void:
	if sim.phase == MatchSim.Phase.PLAY:
		for s: SkaterState in sim.skaters:
			if s.power == Kind.NONE:
				continue
			s.power_left = maxf(s.power_left - MatchSim.DT, 0.0)
			if s.power_left == 0.0 or s.place != SkaterState.Place.ICE:
				_end(s)
		for g: GoalieState in sim.goalies:
			g.tiny_left = maxf(g.tiny_left - MatchSim.DT, 0.0)
	var t: SimTuning = sim.tuning
	for e: SimEvent in sim.events.duplicate():
		match e.type:
			SimEvent.HIT when e.team >= 0:
				_fill(sim, e.team, t.power_big_hit if e.detail == "smash" else t.power_knock_down if e.detail == "down" else t.power_hit)
			SimEvent.GOAL when e.team >= 0:
				_fill(sim, e.team, t.power_goal)
				# One goal on him is enough.
				if sim.goalies.size() > 1:
					sim.goalies[1 - e.team].tiny_left = 0.0
			SimEvent.SAVE:
				_fill(sim, e.team, t.power_save)
			SimEvent.DEKE when IceSense.opponent_gap(sim, sim.skaters[e.skater].pos, sim.skaters[e.skater].team) < t.power_foe_distance:
				# Only with somebody there to fool.
				_fill(sim, sim.skaters[e.skater].team, t.power_deke)
	if sim.phase != MatchSim.Phase.PLAY:
		return
	for s: SkaterState in sim.active:
		if inputs[s.id].power and not s.power_was_down and ready[s.team] != Kind.NONE and s.stun_left == 0.0:
			_use(sim, s)


func _fill(sim: MatchSim, team: int, amount: float) -> void:
	if ready[team] != Kind.NONE:
		return
	meter[team] = minf(meter[team] + amount, 1.0)
	if meter[team] >= 1.0:
		ready[team] = sim.rng.randi_range(Kind.SHOT, Kind.TINY)
		sim.emit(SimEvent.POWER_READY, sim.puck.pos, -1, 0.0, NAMES[ready[team]], team)


func _use(sim: MatchSim, s: SkaterState) -> void:
	var t: SimTuning = sim.tuning
	var kind: int = ready[s.team]
	ready[s.team] = Kind.NONE
	meter[s.team] = 0.0
	if kind == Kind.TINY:
		if sim.goalies.size() > 1:
			sim.goalies[1 - s.team].tiny_left = t.power_tiny_time
	else:
		s.power = kind
		s.power_left = [0.0, t.power_shot_time, t.power_speed_time, t.power_invincible_time, t.power_giant_time][kind]
		s.stamina = 1.0
		s.winded = false
	sim.emit(SimEvent.POWER, sim.on_ice(s.pos), s.id, 0.0, NAMES[kind], s.team)


static func _end(s: SkaterState) -> void:
	s.power = Kind.NONE
	s.power_left = 0.0
