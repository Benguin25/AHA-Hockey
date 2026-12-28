class_name Playback
extends RefCounted
## The friend's picture of everyone else: the host's snapshots, played back
## evenly a few ticks late so there is always a next one to move towards.

const KEEP: int = 40
## Ticks a missing snapshot is guessed for before everything stands still.
const LONGEST_GUESS: float = 6.0
## Further out than this and it jumps instead of catching up.
const LOST: float = 20.0

var tuning: NetTuning
## Which tick is being shown.
var at: float = -1.0
var newest: Snapshot
## Extra ticks to wait. A picture that is in no hurry gets every late message as well.
var patience: float = 0.0
var _kept: Array[Snapshot] = []
var _events: Array[SimEvent] = []
## Our tick minus the host's tick when a snapshot arrives, and how much that varies.
var _gap: float = 0.0
var _wobble: float = 0.0


func _init(p_tuning: NetTuning) -> void:
	tuning = p_tuning


func add(snapshot: Snapshot, events: Array[SimEvent], own_tick: int) -> void:
	_events.append_array(events)
	var gap: float = own_tick - snapshot.tick
	if newest == null or absf(gap - _gap) > LOST:
		_gap = gap
		_wobble = 0.0
	else:
		_wobble = lerpf(_wobble, absf(gap - _gap), 0.05)
		_gap = lerpf(_gap, gap, 0.05)
	if newest != null and snapshot.tick <= newest.tick:
		return
	newest = snapshot
	_kept.append(snapshot)
	if _kept.size() > KEEP:
		_kept.pop_front()


## Moves on one tick, writes that moment into the sim and hands over its events.
func step(own_tick: int, sim: MatchSim) -> void:
	sim.events.clear()
	if newest == null:
		return
	var want: float = own_tick - delay()
	if at < 0.0 or absf(want - at) > LOST:
		at = want
	else:
		at += 1.0 + clampf((want - at - 1.0) * 0.1, -0.1, 0.1)
	at = maxf(at, float(_kept[0].tick))
	while _kept.size() > 2 and _kept[1].tick <= at:
		_kept.pop_front()
	var now: Snapshot = _kept[0]
	var next: Snapshot = _kept[1] if _kept.size() > 1 else null
	if next != null and next.tick <= at:
		now = next
		next = null
	# What happened is told once the picture shows it: a man who was hit is down by then.
	var told: int = now.tick
	if next == null:
		now.load_into(sim)
		_guess(sim, minf(at - now.tick, LONGEST_GUESS) * MatchSim.DT)
	elif next.placed_tick > now.tick:
		# Somebody was put somewhere in between: no sliding there.
		var there: Snapshot = next if at >= next.placed_tick else now
		there.load_into(sim)
		told = there.tick
	else:
		now.blend_into(sim, next, (at - now.tick) / (next.tick - now.tick))
	sim.tick_count = int(at)
	while not _events.is_empty() and _events[0].tick <= told:
		sim.events.append(_events.pop_front())


## How many ticks behind our own clock the others are shown.
func delay() -> float:
	return _gap + tuning.send_every + tuning.view_spare + _wobble * 2.5 + patience


func _guess(sim: MatchSim, time: float) -> void:
	if sim.phase == MatchSim.Phase.FACEOFF:
		return
	for s: SkaterState in sim.skaters:
		s.pos += s.vel * time
	if sim.puck.carrier != PuckState.NOBODY:
		sim.puck.pos += Vector3(sim.skaters[sim.puck.carrier].vel.x, 0, sim.skaters[sim.puck.carrier].vel.y) * time
