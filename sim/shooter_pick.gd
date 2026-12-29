class_name ShooterPick
extends RefCounted
## Who goes next in a game that is only a shootout. Whoever plays for the team presses one of
## four numbers, the same ones as for a celebration. Nobody goes twice before the others have been.

const CARDS: int = 4
## A press this soon was still meant for something else, seconds.
const TOO_SOON: float = 0.25


static func is_open(sim: MatchSim) -> bool:
	return sim.config.mode == MatchConfig.Mode.SHOOTOUT and sim.phase == MatchSim.Phase.DEAD and sim.solo == null and sim.shootout.wait > 0.0


## The best ones left, best first, as places on the roster.
static func cards(sim: MatchSim, team: int) -> Array[int]:
	var been: PackedInt32Array = sim.shootout.men[team]
	var all: int = maxi(sim.skills[team].size() if not sim.skills.is_empty() else 0, sim.roster_of(team))
	# Only this round of the whole team counts.
	been = been.slice(been.size() - been.size() % all)
	var men: Array[int] = []
	for man: int in all:
		if man not in been:
			men.append(man)
	men.sort_custom(func(a: int, b: int) -> bool:
		var gap: int = _worth(sim, team, a) - _worth(sim, team, b)
		return gap > 0 if gap != 0 else a < b)
	return men.slice(0, CARDS)


static func _worth(sim: MatchSim, team: int, man: int) -> int:
	var skills: PackedInt32Array = sim.skills_of(team, man)
	return 0 if skills.is_empty() else skills[Skills.Skater.SHOOTING] + skills[Skills.Skater.HANDS]


## Every tick while a shooter is wanted. The man who goes, or -1 if nobody has been picked yet.
static func step(sim: MatchSim, inputs: Array[SkaterInput]) -> int:
	var team: int = sim.shootout.next_team()
	var played: bool = false
	var asked: int = 0
	for s: SkaterState in sim.skaters:
		if s.team == team and sim.played[s.id]:
			played = true
			asked = maxi(asked, inputs[s.id].celly)
	var long: float = sim.tuning.pick_time if played else sim.tuning.pick_time_computer
	if sim.shootout.wait <= 0.0:
		sim.star = -1
		sim.shootout.wait = long
		return -1
	sim.shootout.wait -= MatchSim.DT
	var left: Array[int] = cards(sim, team)
	if asked >= 1 and asked <= left.size() and sim.shootout.wait < long - TOO_SOON:
		return left[asked - 1]
	return left[0] if sim.shootout.wait <= 0.0 else -1


## Puts him on the ice, and gives his skater.
static func send(sim: MatchSim, man: int) -> int:
	var team: int = sim.shootout.next_team()
	sim.shootout.wait = 0.0
	sim.shootout.men[team].append(man)
	var first: SkaterState = null
	for s: SkaterState in sim.skaters:
		if s.team == team and s.id not in sim.extras:
			if s.man == man:
				return s.id
			if first == null:
				first = s
	sim.put_man(first, man)
	return first.id
