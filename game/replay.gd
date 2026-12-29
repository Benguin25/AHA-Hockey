class_name Replay
extends RefCounted
## Remembers the last few seconds of play, picks the moment worth another look
## and plays it back in slow motion. It never touches the real match: it fills in
## a match of its own that is only there to be drawn.

## Ticks kept for the replays that come by themselves, and for the one you open: 30 seconds.
const KEEP: int = 420
const TAPE: int = 1800
## A moment older than this at the whistle is not shown any more: 15 seconds.
const TOO_OLD: int = 900
## Ticks before and after the moment, and before a shot that went in.
const BEFORE: int = 64
const AFTER: int = 78
const BEFORE_SHOT: int = 60
const LONGEST_BUILD_UP: int = 170
const AFTER_GOAL: int = 34
## Two things this close together are one moment: a hit, and the glass he went through.
const TOGETHER: int = 90
## Speed of the picture before and after, and around the moment.
const FAST: float = 0.85
const SLOW: float = 0.32
## Ticks it takes to slow down and speed up.
const EASE: float = 14.0
## How good a moment is. The best one since the last whistle is shown.
const RANKS: Dictionary[StringName, int] = {
	SimEvent.GOAL: 6, SimEvent.GLASS_BREAK: 5, SimEvent.OVER_BOARDS: 5, SimEvent.INJURY: 5, SimEvent.HIT: 4,
	SimEvent.GOALIE_DOWN: 3}


class Frame:
	extends RefCounted
	var skaters: Array[SkaterState] = []
	var goalies: Array[GoalieState] = []
	var puck := PuckState.new()
	var held_by: int = -1
	var events: Array[SimEvent] = []
	## Everybody was put somewhere else, so nothing glides here from the frame before.
	var cut: bool = false

	func _init(sim: MatchSim, p_events: Array[SimEvent], last: Frame = null) -> void:
		for s: SkaterState in sim.skaters:
			if last != null and s.place == SkaterState.Place.BENCH and last.skaters[s.id].place == s.place:
				# Nothing happens there that anybody sees.
				skaters.append(last.skaters[s.id])
				continue
			var copy := SkaterState.new()
			copy.copy_from(s)
			skaters.append(copy)
		for g: GoalieState in sim.goalies:
			var copy := GoalieState.new()
			copy.copy_from(g)
			goalies.append(copy)
		puck.copy_from(sim.puck)
		held_by = sim.held_by
		events = p_events.duplicate()

	func is_down(id: int) -> bool:
		return skaters[id].down or skaters[id].place == SkaterState.Place.OVER

	func anybody_down() -> bool:
		return skaters.any(func(s: SkaterState) -> bool: return is_down(s.id))

	## Everybody stands at a faceoff, and the glass is whole again.
	func lined_up() -> bool:
		return events.any(func(e: SimEvent) -> bool: return e.type in [SimEvent.FACEOFF_SET, SimEvent.SOLO_SET])


class Moment:
	extends RefCounted
	var kind: StringName
	var rank: int
	## Tick numbers, counted by this recorder: the clip, and its slow part.
	var from: int
	var until: int
	var slow_from: int
	var slow_until: int
	## Who the picture follows, or -1 for the goalie or a shot at the glass.
	var skater: int
	var team: int
	## The way the hit or shot went, and where.
	var way := Vector2.ZERO
	var spot := Vector2.ZERO
	## A foul: what it was, who did it, and whether he sits for it.
	var foul: String = ""
	var by: int = -1
	var called: bool = false
	var clip: Array[Frame] = []
	var clip_from: int = 0


## Something to look at in the replay room.
class Reel:
	extends RefCounted
	var title: String
	var frames: Array[Frame] = []

	func _init(p_title: String, p_frames: Array[Frame]) -> void:
		title = p_title
		frames = p_frames


## The last 30 seconds, whistles and all.
var tape: Array[Frame] = []
## The goals of this period.
var goals: Array[Reel] = []
## The best goal or hit of the whole game, and how good it was.
var top: Moment
var _top_worth: float = 0.0
## The hardest hit of this period, for when it is over, and how hard. And the hardest of the game.
var hit: Moment
var _hit_power: float = 0.0
var _hardest: float = 0.0
## Only there to be drawn. Its clock and score mean nothing.
var stage: MatchSim
var best: Moment
## Every foul since the last whistle. The last one that was called beats everything but a goal.
var _fouls: Array[Moment] = []
var showing: bool = false
## Whether play was already dead a tick ago, and who was hit since. That is only shown if it
## was called.
var _was_dead: bool = false
var _hit_late: Array[int] = []
var _late_at: int = -1
## One replay a stop is enough.
var _had_one: bool = false
## How fast it is running right now, 1 is real time.
var speed: float = FAST
var _frames: Array[Frame] = []
## Number of the frame that comes next.
var _count: int = 0
var _shot_at: int = -10000
var _clip: Array[Frame] = []
var _clip_from: int = 0
## Which frame of the clip is showing, with a fraction.
var _at: float = 0.0
var _passed: int = 0


func _init(sim: MatchSim) -> void:
	stage = MatchSim.new(sim.rink, sim.tuning, sim.config, 1, sim.levels, sim.ai)
	stage.events.clear()


## Call once a tick with what happened in it.
func record(sim: MatchSim, events: Array[SimEvent]) -> void:
	var cut: bool = false
	for e: SimEvent in events:
		if e.type == SimEvent.PERIOD_START:
			goals.clear()
			hit = null
			_hit_power = 0.0
		if e.type in [SimEvent.FACEOFF_SET, SimEvent.SOLO_SET, SimEvent.PUCK_RESET]:
			cut = true
		if e.type in [SimEvent.FACEOFF_SET, SimEvent.SOLO_SET]:
			# Everyone was put somewhere else.
			_finish_hit()
			_frames.clear()
			_clip = []
			_fouls.clear()
			_hit_late.clear()
			best = null
			_had_one = false
	var frame := Frame.new(sim, events, tape[-1] if not tape.is_empty() else null)
	frame.cut = cut
	tape.append(frame)
	if tape.size() > TAPE:
		tape.pop_front()
	_frames.append(frame)
	_count += 1
	if _frames.size() > KEEP:
		_frames.pop_front()
	for e: SimEvent in events:
		_notice(e, sim)
	_was_dead = sim.phase == MatchSim.Phase.DEAD
	if best != null and _clip.is_empty() and _count >= best.until:
		_cut()
		_keep(sim)
	if hit != null and _count >= hit.until:
		_finish_hit()
	for m: Moment in _fouls:
		if m.clip.is_empty() and _count >= m.until:
			_cut_foul(m)


func _notice(e: SimEvent, sim: MatchSim) -> void:
	if e.type == SimEvent.SHOT:
		_shot_at = _count
	elif e.type == SimEvent.ARM_UP:
		_fouls.append(_foul(e, sim))
	elif e.type == SimEvent.PENALTY:
		for m: Moment in _fouls:
			m.called = m.called or m.by == e.skater
		if _late_at == _count and e.other in _hit_late:
			# After the whistle he is called there and then, without an arm in the air.
			var late: Moment = _foul(e, sim)
			late.called = true
			_fouls.append(late)
	if e.flattened() and not _was_dead and e.skater >= 0 and e.other >= 0 and e.power > _hit_power:
		_hit_power = e.power
		hit = _foul(e, sim)
		hit.foul = ""
	var worth: bool = RANKS.has(e.type)
	if e.type == SimEvent.HIT:
		worth = e.detail == "smash"
	elif e.type == SimEvent.GOAL:
		worth = e.detail != "shootout"
	elif e.type == SimEvent.INJURY:
		worth = e.detail != "knockout"
	if _was_dead and e.type == SimEvent.HIT:
		_hit_late.append(e.other)
		_late_at = _count
	if not worth or _is_late(e):
		return
	var now := Moment.new()
	now.kind = e.type
	now.rank = RANKS[e.type]
	if best != null and best.rank > now.rank and _count - best.until <= TOO_OLD:
		return
	now.skater = e.skater
	now.team = e.team
	now.spot = Vector2(e.pos.x, e.pos.z)
	now.from = _count - BEFORE
	now.until = _count + AFTER
	now.slow_from = _count - 6
	now.slow_until = _count + 42
	match e.type:
		SimEvent.HIT:
			now.skater = e.other
			now.way = sim.skaters[e.other].pos - sim.skaters[e.skater].pos
		SimEvent.GOAL:
			now.skater = Hud.scorer_of(e, sim)
			var build_up: int = _count - _shot_at
			if build_up > LONGEST_BUILD_UP - BEFORE_SHOT:
				# Not from a shot: carried in, or off somebody.
				build_up = 0
			now.from = _count - build_up - BEFORE_SHOT
			now.slow_from = _count - mini(build_up, 26) - 4
			now.until = _count + AFTER_GOAL
			now.slow_until = _count + 8
		_:
			if e.skater >= 0:
				now.way = sim.skaters[e.skater].vel
	if best != null and best.skater == now.skater and _count - best.slow_from < TOGETHER and e.type != SimEvent.GOAL:
		# The end of the same story: it starts where the first part did.
		now.from = best.from
		now.slow_from = best.slow_from
		now.way = best.way
	best = now
	_clip = []


## Somebody was hit after the whistle, or this came of it.
func _is_late(e: SimEvent) -> bool:
	if not _was_dead or e.type == SimEvent.GOAL:
		return false
	return e.type in [SimEvent.HIT, SimEvent.GOALIE_DOWN] or e.skater in _hit_late


## Goals can be watched again until the next period, and the best thing of the game until the end.
func _keep(sim: MatchSim) -> void:
	if best.kind == SimEvent.GOAL:
		var kit: TeamData = League.team(best.team)
		goals.append(Reel.new("%s, %s" % [kit.player_names[sim.roster_spot(best.skater)], Hud.clock_text(sim)] if best.skater >= 0 else kit.nickname, _clip))
	elif best.kind not in [SimEvent.HIT, SimEvent.OVER_BOARDS, SimEvent.GLASS_BREAK]:
		return
	# A goal beats a hit, a late one beats an early one.
	var worth: float = best.rank * 10.0 + sim.period
	if worth >= _top_worth and _clip.size() > 20:
		_top_worth = worth
		top = best
		top.clip = _clip
		top.clip_from = _clip_from


func _finish_hit() -> void:
	if hit != null and hit.clip.is_empty():
		_cut_foul(hit)


## The hardest hit of the period that just ended, or null. Nobody has hit harder in this game
## if is_hardest says so.
func hit_of_period() -> Moment:
	_finish_hit()
	return hit if hit != null and hit.clip.size() > 20 else null


func is_hardest() -> bool:
	return _hit_power >= _hardest


## Something from earlier once more: the best of the game, or the hit of a period.
func begin_old(m: Moment) -> void:
	best = m
	_clip = m.clip
	_clip_from = m.clip_from
	if m == hit:
		_hardest = maxf(_hardest, _hit_power)
	begin()


func _foul(e: SimEvent, sim: MatchSim) -> Moment:
	var m := Moment.new()
	m.kind = e.type
	m.skater = e.other
	m.by = e.skater
	m.team = e.team
	m.foul = e.detail
	m.spot = Vector2(e.pos.x, e.pos.z)
	m.way = sim.skaters[e.other].pos - sim.skaters[e.skater].pos
	m.from = _count - BEFORE
	m.until = _count + AFTER
	m.slow_from = _count - 6
	m.slow_until = _count + 42
	return m


func _cut_foul(m: Moment) -> void:
	var first: int = _count - _frames.size()
	m.clip_from = maxi(m.from, first)
	m.clip = _frames.slice(m.clip_from - first, maxi(mini(m.until, _count) - first, 0))


func _cut() -> void:
	var first: int = _count - _frames.size()
	_clip_from = maxi(best.from, first)
	_clip = _frames.slice(_clip_from - first, mini(best.until, _count) - first)


## There is something to show at this whistle.
func ready() -> bool:
	if showing or _had_one:
		return false
	_pick_the_foul()
	if best != null and _count - best.until <= TOO_OLD:
		if _clip.is_empty():
			_cut()
		return _clip.size() > 20
	return false


## A foul that was called is shown instead of a hit, however big. If the big hit was the
## foul, it stays as it is and gets its name.
func _pick_the_foul() -> void:
	if best != null and (best.foul != "" or best.kind == SimEvent.GOAL and _count - best.until <= TOO_OLD):
		return
	for i: int in range(_fouls.size() - 1, -1, -1):
		var m: Moment = _fouls[i]
		if not m.called:
			continue
		if best != null and m.skater == best.skater and absi(m.slow_from - best.slow_from) < TOGETHER:
			best.foul = m.foul
			best.until = maxi(best.until, _count)
			best.by = m.by
			return
		if m.clip.is_empty():
			_cut_foul(m)
		if m.clip.size() > 20:
			# It was kept until the whistle, however long ago it was.
			m.until = _count
			best = m
			_clip = m.clip
			_clip_from = m.clip_from
			return


func begin() -> void:
	showing = true
	_had_one = true
	speed = FAST
	_at = 0.0
	_passed = 0
	_load(0)


## Where to start playing so that at this frame everybody lies as he fell: before the hit
## that put him there, which may be long ago if he is hurt.
static func run_up(frames: Array[Frame], to: int, least: int, most: int) -> int:
	var from: int = to - least
	for s: SkaterState in frames[to].skaters:
		var i: int = to
		while i > maxi(to - most, 0) and frames[i].is_down(s.id):
			i -= 1
		if i < to:
			from = mini(from, i - 1)
	return maxi(from, 0)


## Which frame of the tape the clip begins with, or -1 if that is gone.
func start_on_tape() -> int:
	return tape.find(_clip[0]) if not _clip.is_empty() else -1


## What the picture should point at when it starts.
func first_look() -> Vector3:
	if best.kind == SimEvent.GOAL:
		return stage.puck.pos
	if best.kind == SimEvent.GOALIE_DOWN:
		return stage.goalies[best.team].to_world(0.0, 0.0)
	return Vector3(best.spot.x, 0.0, best.spot.y)


## Everywhere the others are during the clip.
func in_the_way() -> Array[Vector2]:
	var found: Array[Vector2] = []
	for i: int in range(0, _clip.size(), 12):
		for s: SkaterState in _clip[i].skaters:
			if s.id != best.skater and s.place == SkaterState.Place.ICE:
				found.append(s.pos)
	return found


func finish() -> void:
	showing = false
	best = null
	_clip = []


## Moves the picture on. Returns false when the clip is over.
func advance(dt: float) -> bool:
	var tick: float = _clip_from + _at
	var off: float = maxf(maxf(best.slow_from - tick, tick - best.slow_until), 0.0)
	speed = lerpf(SLOW, FAST, smoothstep(0.0, EASE, off))
	_at += dt * MatchSim.TICKS_PER_SECOND * speed
	return _at < _clip.size() - 1


## Puts the next frame on the stage and returns the one before it, or null when
## the picture is up to date.
func next_frame() -> Frame:
	if _passed >= mini(floori(_at) + 1, _clip.size() - 1):
		return null
	_passed += 1
	_load(_passed)
	return _clip[_passed - 1]


## How far the picture is from the last frame to the one on the stage.
func blend() -> float:
	return clampf(_at - (_passed - 1), 0.0, 1.0)


func _load(i: int) -> void:
	put(_clip[i])


## Puts one moment on the stage.
func put(f: Frame) -> void:
	for s: SkaterState in f.skaters:
		stage.skaters[s.id].copy_from(s)
	for g: GoalieState in f.goalies:
		stage.goalies[g.team].copy_from(g)
		GoalieBrain.place_parts(stage.goalies[g.team], stage.tuning)
	stage.puck.copy_from(f.puck)
	stage.phase = MatchSim.Phase.PLAY
	stage.held_by = f.held_by
	stage.events = f.events
	stage.count_players()
