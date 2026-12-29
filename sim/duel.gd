class_name Duel
extends RefCounted
## One against one: a man starts with the puck at centre ice, and the other one has to stop
## him. The turn is over when he scores, the goalie has it, it is cleared over the blue line or
## the time is up. Then they swap. The turns are counted like the tries of a shootout.


## They stand ready, and nobody may go yet.
static func is_waiting(sim: MatchSim) -> bool:
	return sim.config.mode == MatchConfig.Mode.DUEL and sim.phase == MatchSim.Phase.PLAY and sim.shootout.wait > 0.0


## The team whose turn it is to attack.
static func attackers(sim: MatchSim) -> int:
	return sim.shootout.next_team()


## The first man of each team plays. The others watch.
static func begin(sim: MatchSim) -> void:
	var team: int = attackers(sim)
	var pair: Array[int] = [_first_of(sim, team), _first_of(sim, 1 - team)]
	sim.clear_ice_for(pair)
	var dir: float = MatchSim.attack_dir(team)
	var man: SkaterState = sim.skaters[pair[0]]
	man.pos = Vector2(0.0, -dir * sim.tuning.stick_reach)
	man.facing = Vector2(0.0, dir).angle()
	var other: SkaterState = sim.skaters[pair[1]]
	other.pos = Vector2(0.0, dir * sim.rink.blue_line_z())
	other.facing = Vector2(0.0, -dir).angle()
	sim.clock = sim.config.turn_seconds
	sim.shootout.wait = sim.tuning.solo_wait
	sim.phase = MatchSim.Phase.PLAY
	sim._give_puck(man)
	sim.emit(SimEvent.TURN_SET, sim.puck.pos, man.id, float(sim.shootout.taken()), "", team, other.id)


static func _first_of(sim: MatchSim, team: int) -> int:
	for s: SkaterState in sim.skaters:
		if s.team == team:
			return s.id
	return -1


## Once a tick while the puck is in play.
static func step(sim: MatchSim) -> void:
	if sim.phase != MatchSim.Phase.PLAY:
		return
	if sim.shootout.wait > 0.0:
		sim.shootout.wait -= MatchSim.DT
		return
	sim.clock = maxf(sim.clock - MatchSim.DT, 0.0)
	var team: int = attackers(sim)
	var last: int = sim.puck.last_touch
	if not Referee.puck_is_in(sim, team) and last >= 0 and sim.skaters[last].team != team:
		finish(sim, "cleared")
	elif sim.clock == 0.0 and not (sim.shot_is_live() and sim.puck.vel.z * MatchSim.attack_dir(team) > 0.0):
		# A shot that is on its way still counts.
		finish(sim, "time")


## No goal this time.
static func finish(sim: MatchSim, why: String) -> void:
	_end(sim, false, why, sim.tuning.solo_pause)


static func goal(sim: MatchSim, team: int) -> void:
	if team != attackers(sim):
		finish(sim, "cleared")
		return
	sim.score[team] += 1
	var last: int = sim.puck.last_touch
	sim.emit(SimEvent.GOAL, sim.puck.pos, last, sim.puck.vel.length(), "", team)
	_end(sim, true, "scored", sim._goal_time())
	Celly.begin(sim, team)


static func _end(sim: MatchSim, scored: bool, why: String, pause: float) -> void:
	var team: int = attackers(sim)
	if sim.puck.carrier != PuckState.NOBODY:
		sim.release_puck(sim.skaters[sim.puck.carrier])
	sim._stop_play(pause, Vector2.ZERO)
	sim.shootout.tries[team].append(int(scored))
	sim.emit(SimEvent.TURN_DONE, sim.puck.pos, _first_of(sim, team), 0.0, why, team)
