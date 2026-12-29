class_name Shifts
extends RefCounted
## Line changes. The forwards change among themselves and so does the defense. A man only
## comes on once the one before him is at the bench. Null in the sim means nobody ever changes.

const NOBODY: int = -1


## Men who come on and go off together: the forwards, or the defense.
class Unit:
	extends RefCounted
	## Their places on the ice, counted within the team.
	var spots: PackedInt32Array
	## Men by line and then in the order of the spots, as places on the roster. The first
	## line is the best.
	var lines: Array[PackedInt32Array] = []
	var line: int = 0
	## Seconds of play this line has been out, and each line in all.
	var clock: float = 0.0
	var worked: Array[float] = []

	func _init(p_spots: PackedInt32Array) -> void:
		spots = p_spots

	func add_line(men: PackedInt32Array) -> void:
		lines.append(men)
		worked.append(0.0)

	## A man played this long. A line that is late to go off is paying with its own time.
	func note(man: int, seconds: float) -> void:
		for i: int in lines.size():
			if man in lines[i]:
				worked[i] += seconds / spots.size()

	func man_at(which: int, spot: int) -> int:
		return lines[which][spots.find(spot)]


class Bench:
	extends RefCounted
	var units: Array[Unit] = []
	## How fresh every man is, 0 to 1, by place on the roster.
	var energy: Array[float] = []
	## Spots whose man changed early by himself. Nobody is called there until the next change.
	var settled: Array[bool] = []

	func unit_of(spot: int) -> Unit:
		for u: Unit in units:
			if spot in u.spots:
				return u
		return null


var benches: Array[Bench] = []
## Men whose calls for the puck count for more or less, by team and place on the roster.
var trusted: Dictionary[Vector2i, float] = {}
var _leaving: Dictionary[int, bool] = {}


## The units of both teams.
func _init(sim: MatchSim, both: Array[Array]) -> void:
	for team: int in 2:
		var b := Bench.new()
		b.units.assign(both[team])
		b.energy.resize(sim.config.dressed)
		b.energy.fill(1.0)
		b.settled.resize(sim.roster_of(team))
		benches.append(b)
	for s: SkaterState in sim.skaters:
		if s.id in sim.extras:
			continue
		sim.put_man(s, benches[s.team].unit_of(_spot(sim, s)).man_at(0, _spot(sim, s)))


static func _spot(sim: MatchSim, s: SkaterState) -> int:
	return s.id if s.team == 0 else s.id - sim.config.skaters_team_0


func is_leaving(id: int) -> bool:
	return _leaving.has(id)


## The skater this man is playing as, or -1 while he sits.
static func skater_of(sim: MatchSim, team: int, man: int) -> int:
	for s: SkaterState in sim.skaters:
		if s.team == team and s.man == man and s.place != SkaterState.Place.BENCH:
			return s.id
	return NOBODY


static func _is_free(sim: MatchSim, team: int, man: int) -> bool:
	if Vector2i(team, man) in sim.unfit:
		return false
	for sit: Fight.Sitting in sim.sitting:
		if sit.man == man and sim.skaters[sit.skater].team == team:
			return false
	return true


## Hurt, or sitting out a fight.
static func is_out(sim: MatchSim, team: int, man: int) -> bool:
	return not _is_free(sim, team, man)


static func _is_playing(sim: MatchSim, team: int, man: int) -> bool:
	for s: SkaterState in sim.skaters:
		if s.team == team and s.man == man and not (s.id in sim.extras and s.place == SkaterState.Place.BENCH):
			return true
	return false


## Who should have this spot now. Somebody else fills in for a man who cannot.
func _wanted(sim: MatchSim, s: SkaterState) -> int:
	var b: Bench = benches[s.team]
	var spot: int = _spot(sim, s)
	var fit: bool = _is_free(sim, s.team, s.man)
	if fit and b.settled[spot]:
		return s.man
	var u: Unit = b.unit_of(spot)
	var best: int = u.man_at(u.line, spot)
	if best == s.man and fit:
		return best
	if _is_free(sim, s.team, best) and not _is_playing(sim, s.team, best):
		return best
	return s.man if fit else _stand_in(sim, s)


## The next line's man for this spot, or else whoever is free.
func _stand_in(sim: MatchSim, s: SkaterState) -> int:
	var u: Unit = benches[s.team].unit_of(_spot(sim, s))
	for i: int in range(1, u.lines.size() + 1):
		var man: int = u.man_at((u.line + i) % u.lines.size(), _spot(sim, s))
		if man != s.man and _is_free(sim, s.team, man) and not _is_playing(sim, s.team, man):
			return man
	for man: int in sim.config.dressed:
		if _is_free(sim, s.team, man) and not _is_playing(sim, s.team, man):
			return man
	return s.man


## Whoever is furthest behind on the ice time his line should get.
func _next_line(sim: MatchSim, u: Unit) -> int:
	var sum: float = 0.0
	var shares: float = 0.0
	for i: int in u.lines.size():
		sum += u.worked[i]
		shares += sim.tuning.shift_shares[i]
	var best: int = u.line
	var most: float = -INF
	for i: int in u.lines.size():
		if i == u.line:
			continue
		var owed: float = sim.tuning.shift_shares[i] / shares * (sum + sim.tuning.shift_seconds) - u.worked[i]
		if owed > most:
			most = owed
			best = i
	return best


func _change(sim: MatchSim, b: Bench, u: Unit) -> void:
	u.line = _next_line(sim, u)
	u.clock = 0.0
	for spot: int in u.spots:
		b.settled[spot] = false


## Once a tick, while play goes on.
func step(sim: MatchSim, inputs: Array[SkaterInput]) -> void:
	var t: SimTuning = sim.tuning
	for team: int in 2:
		var b: Bench = benches[team]
		for man: int in b.energy.size():
			b.energy[man] = minf(b.energy[man] + MatchSim.DT / t.energy_refill_seconds, 1.0)
		for u: Unit in b.units:
			u.clock += MatchSim.DT
			if u.clock > t.shift_seconds and _is_good_time(sim, team, u.clock > t.shift_seconds + t.shift_wait):
				_change(sim, b, u)
	for s: SkaterState in sim.skaters:
		if s.place == SkaterState.Place.BOX:
			# Sitting is a rest, too.
			s.energy = benches[s.team].energy[s.man]
		if s.place != SkaterState.Place.ICE or s.id in sim.extras:
			continue
		benches[s.team].unit_of(_spot(sim, s)).note(s.man, MatchSim.DT)
		s.energy = maxf(s.energy - MatchSim.DT / t.energy_seconds * (t.energy_sprint if s.sprinting else 1.0), 0.0)
		benches[s.team].energy[s.man] = s.energy
		s.called = _wanted(sim, s) != s.man
		s.called_for = s.called_for + MatchSim.DT if s.called else 0.0
		if inputs[s.id].change and not s.change_was_down:
			s.wants_off = not s.wants_off
		s.change_was_down = inputs[s.id].change
	for team: int in 2:
		_send_off(sim, team)
	for s: SkaterState in sim.active:
		if (s.wants_off or s.called and (sim.played[s.id] or _leaving.has(s.id))) and _is_at_gate(sim, s) and sim.puck.carrier != s.id and s.stun_left == 0.0 and not s.hurt and not _is_held(sim, s):
			_swap(sim, s, false)


## Nobody changes with the puck in his own end. When they are late, any moment
## the other team is not coming will do.
func _is_good_time(sim: MatchSim, team: int, late: bool) -> bool:
	if sim.solo != null or sim.fight != null:
		return false
	var up: float = sim.puck.pos.z * MatchSim.attack_dir(team)
	var control: int = sim.team_in_control()
	if control == team:
		return up > 0.0 or late
	return up > sim.rink.blue_line_z() or late and up > 0.0


## The computer's men go a few at a time, and never the one on the puck.
func _send_off(sim: MatchSim, team: int) -> void:
	var gone: int = 0
	for s: SkaterState in sim.active:
		if s.team == team and _leaving.has(s.id):
			if not s.called or sim.played[s.id] or sim.puck.carrier == s.id or sim.puck.pass_target == s.id:
				_leaving.erase(s.id)
			else:
				gone += 1
	if not _is_good_time(sim, team, true):
		return
	for s: SkaterState in sim.active:
		if gone >= sim.tuning.shift_at_once:
			return
		if s.team == team and s.called and not sim.played[s.id] and not _leaving.has(s.id) and s.stun_left == 0.0 \
				and sim.puck.carrier != s.id and sim.puck.pass_target != s.id and not sim.plans[team].is_on_puck(s.id):
			_leaving[s.id] = true
			gone += 1
			sim.plans[team].rethink()


## He owes the referee two minutes, or somebody wants to fight him: no hiding on the bench.
static func _is_held(sim: MatchSim, s: SkaterState) -> bool:
	if sim.fight != null and sim.fight.side_of(s.id) >= 0:
		return true
	for list: Array[Penalty] in [sim.ref.delayed, sim.ref.penalties]:
		for p: Penalty in list:
			if p.skater == s.id:
				return true
	return false


static func _is_at_gate(sim: MatchSim, s: SkaterState) -> bool:
	return sim.rink.at_bench(s.pos) and s.pos.y * -MatchSim.attack_dir(s.team) > 0.0 \
		and sim.rink.boards_distance(s.pos) > -sim.tuning.gate_reach


## The next man steps over the boards where the last one sat down.
func _swap(sim: MatchSim, s: SkaterState, at_stop: bool) -> void:
	var b: Bench = benches[s.team]
	var man: int = _wanted(sim, s)
	if man == s.man and s.wants_off:
		man = _stand_in(sim, s)
		b.settled[_spot(sim, s)] = true
	s.wants_off = false
	s.called = false
	s.called_for = 0.0
	s.wants_puck = 0.0
	_leaving.erase(s.id)
	if man == s.man:
		return
	if s.id in sim.grudge:
		sim.grudge.clear()
	var off: int = s.man
	sim.put_man(s, man)
	s.energy = b.energy[man]
	s.stamina = 1.0
	s.winded = false
	if not at_stop:
		s.stand_ready(s.facing)
		s.pos.x = sim.rink.bench_x(-sim.tuning.skater_radius)
		sim.plans[s.team].rethink()
	sim.emit(SimEvent.LINE_CHANGE, sim.on_ice(s.pos), s.id, 0.0, "stop" if at_stop else "", s.team, off)


## At a whistle: tired lines go off, and everybody who was called has gone.
func at_stop(sim: MatchSim) -> void:
	_leaving.clear()
	for b: Bench in benches:
		for u: Unit in b.units:
			if u.clock > sim.tuning.shift_least:
				_change(sim, b, u)
	for s: SkaterState in sim.skaters:
		if s.place != SkaterState.Place.BOX and s.id not in sim.extras and not _is_held(sim, s) and (s.wants_off or _wanted(sim, s) != s.man):
			_swap(sim, s, true)


## Between periods everybody gets his breath back.
func rest_all(sim: MatchSim) -> void:
	for b: Bench in benches:
		b.energy.fill(1.0)
	for s: SkaterState in sim.skaters:
		s.energy = 1.0
