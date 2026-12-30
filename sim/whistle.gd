class_name Whistle
extends RefCounted
## A person is the referee. The sim knows what really happened and keeps it to itself:
## nothing is called unless he calls it, and every play is right, wrong or missed.

## He skates with them and blows it himself, or play stops and he is asked.
enum Style { SKATE, ASK }
enum Say { TEAM_0, TEAM_1, OFFSIDE, ICING, YES, NO }
const LINES: Array[String] = ["offside", "icing"]


## Something that happened, or in Style.ASK something that only looked like it.
class Play:
	var kind: String
	var team: int
	var by: int
	var on: int = -1
	var major: bool = false
	## He was alone with the goalie.
	var free_shot: bool = false
	var real: bool = true
	var left: float = 0.0
	var spot := Vector2.ZERO


var style: Style
## Offside and icing are his too. Otherwise the linesman calls them as always.
var lines: bool
var tuning: RefTuning
## Where he is on the ice. Null in Style.ASK.
var body: SkaterState = null
## Not called yet, the newest last.
var open: Array[Play] = []
## He blew it, or he is asked, and has this long to say what it was.
var asking: bool = false
var answer_left: float = 0.0
## In Style.ASK: what it is about.
var about: Play = null
var right: int = 0
var wrong: int = 0
var missed: int = 0
## Whose men are angry with him, or -1, and for how long.
var angry: int = -1
var angry_left: float = 0.0
var _wait: float = 0.0
var _ask_in: float = 0.0
var _safe: float = 0.0
var _last_hitter: Array[int] = [-1, -1]
var _whistle_was: bool = false
var _choice_was: int = 0


func _init(p_style: Style, p_lines: bool, p_tuning: RefTuning) -> void:
	style = p_style
	lines = p_lines
	tuning = p_tuning
	if style == Style.SKATE:
		body = SkaterState.new()
		# Not anybody who could have the puck.
		body.id = -9
		body.team = -1
		body.stand_ready(0.0)
		body.stamina = 1.0
		body.defending = true
		body.pos = Vector2(9.0, 3.0)
		body.facing = PI


## The players' tuning when a person is the referee.
static func loosen(t: SimTuning, by: RefTuning) -> void:
	for name: StringName in [&"trip_chance", &"slash_chance", &"hook_chance"]:
		t.set(name, minf(float(t.get(name)) * by.foul_factor, 1.0))


func choices() -> Array[Say]:
	if style == Style.ASK:
		return [Say.YES, Say.NO]
	return [Say.TEAM_0, Say.TEAM_1, Say.OFFSIDE, Say.ICING] if lines else [Say.TEAM_0, Say.TEAM_1]


## 0 to 100.
func percent() -> int:
	var good: float = tuning.start_good + right
	var bad: float = tuning.start_bad + wrong * tuning.wrong_weight + missed * tuning.missed_weight
	return roundi(100.0 * good / (good + bad))


func letter() -> String:
	return letter_of(percent(), tuning)


static func letter_of(at: int, t: RefTuning) -> String:
	for i: int in t.letters.size():
		if at >= t.letters[i]:
			return "ABCD"[i]
	return "F"


# ---- what the sim tells ----

func saw_foul(sim: MatchSim, kind: String, by: SkaterState, on: SkaterState, major: bool, free_shot: bool) -> void:
	var play := Play.new()
	play.kind = kind
	play.team = by.team
	play.by = by.id
	play.on = on.id
	play.major = major
	play.free_shot = free_shot
	play.spot = sim.rink.nearest_dot(Vector2((signf(on.pos.x) if on.pos.x != 0.0 else 1.0) * 0.1, -MatchSim.attack_dir(by.team) * sim.rink.goal_line_z()))
	_add(play)


func saw_line(sim: MatchSim, kind: String, team: int, spot: Vector2, real: bool = true) -> void:
	if not real and (style != Style.ASK or sim.rng.randf() > tuning.ask_close):
		return
	var play := Play.new()
	play.kind = kind
	play.team = team
	play.by = -1
	play.spot = spot
	play.real = real
	_add(play)


## A hit there was nothing wrong with.
func saw_clean(sim: MatchSim, by: SkaterState, on: SkaterState) -> void:
	_last_hitter[by.team] = by.id
	if style == Style.ASK and not _is_busy() and sim.rng.randf() < tuning.ask_clean:
		saw_foul(sim, "interference", by, on, false, false)
		open.back().real = false


func _is_busy() -> bool:
	return _wait > 0.0 or not open.is_empty() or asking


func _add(play: Play) -> void:
	if play.by >= 0:
		_last_hitter[play.team] = play.by
	if style == Style.ASK:
		if _is_busy():
			return
		_ask_in = tuning.ask_delay
	play.left = tuning.call_window
	open.append(play)


## The computer's men are hot-headed when a person is the referee: now and then one goes for the
## nearest man, puck or not. How that ends decides what it is.
func tempt(sim: MatchSim, s: SkaterState, input: SkaterInput) -> void:
	if s.check_wait > 0.0 or s.stun_left > 0.0 or sim.phase != MatchSim.Phase.PLAY or sim.team_in_control() == s.team or sim.rng.randf() > tuning.hot_heads * MatchSim.DT:
		return
	var foe: SkaterState = IceSense.nearest_opponent(sim, s.pos, s.team)
	if foe == null or foe.down or foe.steady_left > 0.0 or foe.pos.distance_to(s.pos) > sim.tuning.check_assist_range:
		return
	input.aim = Vector3(foe.pos.x, 0.0, foe.pos.y)
	input.shoot = true


# ---- every tick ----

## Before anything else moves. True if everything stands still until he has answered.
func begin(sim: MatchSim, input: RefInput) -> bool:
	var choice: int = input.choice if input.choice != _choice_was else 0
	_choice_was = input.choice
	if style == Style.SKATE:
		return false
	if not asking:
		_wait = maxf(_wait - MatchSim.DT, 0.0)
		_ask_in -= MatchSim.DT
		if open.is_empty() or _ask_in > 0.0 or sim.phase not in [MatchSim.Phase.PLAY, MatchSim.Phase.DEAD] or sim.solo != null or sim.fight != null:
			if sim.phase in [MatchSim.Phase.FACEOFF, MatchSim.Phase.OVER]:
				# Something else came first.
				open.clear()
			return false
		about = open.pop_back()
		open.clear()
		asking = true
		answer_left = tuning.answer_time
		sim.emit(SimEvent.REF_ASK, sim.puck.pos, about.by, 0.0, about.kind if about.kind in LINES else "penalty", about.team, about.on)
		return true
	answer_left -= MatchSim.DT
	if choice in [1, 2]:
		_answer(sim, choice == 1)
	elif answer_left <= 0.0:
		_answer(sim, false)
	return true


func _answer(sim: MatchSim, yes: bool) -> void:
	var play: Play = about
	about = null
	asking = false
	_wait = tuning.ask_gap
	if yes:
		if sim.phase == MatchSim.Phase.PLAY:
			sim.blow(sim.tuning.freeze_pause, play.spot, "" if play.kind not in LINES else play.kind)
		_count(sim, play.real, play)
		_punish(sim, play)
	elif play.real:
		_miss(sim, play)
	else:
		_count(sim, true, play)


## After everybody has moved.
func step(sim: MatchSim, input: RefInput) -> void:
	if style == Style.ASK:
		return
	_wait = maxf(_wait - MatchSim.DT, 0.0)
	_safe = maxf(_safe - MatchSim.DT, 0.0)
	angry_left = maxf(angry_left - MatchSim.DT, 0.0)
	_lunge(sim, input.skate)
	_skate(sim, input.skate)
	var pressed: bool = input.whistle and not _whistle_was
	_whistle_was = input.whistle
	if asking:
		sim.dead_timer = maxf(sim.dead_timer, sim.tuning.freeze_pause)
		answer_left -= MatchSim.DT
		if input.choice > 0 and input.choice <= choices().size() and input.choice == _choice_was and answer_left < tuning.answer_time - 0.1:
			_say(sim, choices()[input.choice - 1])
		elif answer_left <= 0.0:
			# He blew it and does not know why.
			_stop_asking()
			_count(sim, false, null)
		return
	for play: Play in open.duplicate():
		play.left -= MatchSim.DT
		if play.left <= 0.0 or sim.phase in [MatchSim.Phase.FACEOFF, MatchSim.Phase.OVER, MatchSim.Phase.FIGHT]:
			open.erase(play)
			_miss(sim, play)
	if pressed and can_blow(sim):
		asking = true
		answer_left = tuning.answer_time
		if sim.phase == MatchSim.Phase.PLAY:
			sim.blow(sim.tuning.freeze_pause, sim.rink.nearest_dot(sim.puck.flat_pos()), "referee")
		sim.emit(SimEvent.REF_ASK, sim.puck.pos, -1)


func can_blow(sim: MatchSim) -> bool:
	return body != null and not asking and _wait == 0.0 and not body.down and sim.solo == null and sim.fight == null and sim.ref.shot_for < 0 \
		and sim.phase in [MatchSim.Phase.PLAY, MatchSim.Phase.DEAD] and not sim.is_decided() and not sim.ice_clear


func _stop_asking() -> void:
	asking = false
	_wait = tuning.whistle_wait


## What he says it was. It counts for the newest play of that kind.
func _say(sim: MatchSim, what: Say) -> void:
	_stop_asking()
	var kinds: Array[String] = []
	if what in [Say.OFFSIDE, Say.ICING]:
		kinds.append(LINES[what - Say.OFFSIDE])
	var found: Play = null
	for play: Play in open:
		if play.kind in kinds or kinds.is_empty() and play.kind not in LINES and play.team == int(what):
			found = play
	if found != null:
		open.erase(found)
		_count(sim, true, found)
		_punish(sim, found)
		return
	var made := Play.new()
	made.real = false
	made.spot = sim.faceoff_spot
	if kinds.is_empty():
		made.team = int(what)
		made.by = _someone(sim, made.team)
		made.kind = "interference"
	else:
		made.kind = kinds[0]
		made.by = -1
		made.team = sim.skaters[sim.puck.last_touch].team if sim.puck.last_touch >= 0 else 0
	_count(sim, false, made)
	_punish(sim, made)


## Somebody has to go to the box for it: who hit last, or whoever is nearest.
func _someone(sim: MatchSim, team: int) -> int:
	var last: int = _last_hitter[team]
	if last >= 0 and sim.skaters[last].place == SkaterState.Place.ICE and not sim.ref._owes(last):
		return last
	var best: SkaterState = null
	for s: SkaterState in sim.active:
		if s.team == team and s.id not in sim.extras and (best == null or s.pos.distance_to(sim.puck.flat_pos()) < best.pos.distance_to(sim.puck.flat_pos())):
			best = s
	return best.id if best != null else -1


func _punish(sim: MatchSim, play: Play) -> void:
	sim.faceoff_spot = play.spot if not sim._period_over and sim.star < 0 else sim.faceoff_spot
	if play.kind in LINES:
		sim.emit(SimEvent.REF_CALL, sim.puck.pos, -1, 0.0, play.kind, play.team)
		return
	if play.by < 0:
		return
	var by: SkaterState = sim.skaters[play.by]
	if sim.is_decided() or sim.ref._owes(by.id):
		return
	var given := Penalty.new(by.id, by.team, play.kind, Referee.length_of(sim, play.major), play.major)
	GoaliePull.hand_over(sim, given)
	sim.dead_timer = maxf(sim.dead_timer, sim.tuning.penalty_pause)
	if play.free_shot and play.real:
		sim.ref.shot_for = play.on
		sim.emit(SimEvent.PENALTY, sim.on_ice(by.pos), by.id, 0.0, given.kind, by.team, play.on)
		return
	sim.ref.penalties.append(given)
	sim.emit(SimEvent.PENALTY, sim.on_ice(by.pos), by.id, given.length, given.kind, by.team, play.on)


func _count(sim: MatchSim, good: bool, play: Play) -> void:
	var team: int = play.team if play != null else -1
	if good:
		right += 1
	else:
		wrong += 1
		_get_angry(sim, team)
	sim.emit(SimEvent.REF_RIGHT if good else SimEvent.REF_WRONG, sim.puck.pos, play.by if play != null else -1, 0.0, play.kind if play != null else "", team, play.on if play != null else -1)


func _miss(sim: MatchSim, play: Play) -> void:
	if not play.real:
		return
	missed += 1
	sim.emit(SimEvent.REF_MISSED, sim.puck.pos, play.by, 0.0, play.kind, play.team, play.on)
	if play.on >= 0:
		_yell(sim, sim.skaters[play.on])


# ---- what they think of him ----

func _get_angry(sim: MatchSim, team: int) -> void:
	angry = team
	angry_left = tuning.angry_time if team >= 0 else 0.0
	var men: Array[SkaterState] = _angry_men(sim)
	if not men.is_empty():
		sim.dead_timer = maxf(sim.dead_timer, tuning.angry_time)
		_yell(sim, men[0])


func _yell(sim: MatchSim, s: SkaterState) -> void:
	if s.place == SkaterState.Place.ICE:
		sim.emit(SimEvent.REF_YELL, sim.on_ice(s.pos), s.id, 0.0, "", s.team)


func _angry_men(sim: MatchSim) -> Array[SkaterState]:
	var men: Array[SkaterState] = []
	if angry < 0 or angry_left <= 0.0:
		return men
	var at: Vector2 = body.pos if body != null else sim.puck.flat_pos()
	for s: SkaterState in sim.active:
		if s.team == angry and not s.down:
			men.append(s)
	men.sort_custom(func(a: SkaterState, b: SkaterState) -> bool: return a.pos.distance_to(at) < b.pos.distance_to(at))
	return men.slice(0, tuning.angry_men)


## They skate over and tell him. After enough wrong calls they do more than that.
func steer(sim: MatchSim, inputs: Array[SkaterInput]) -> void:
	if body == null or sim.phase != MatchSim.Phase.DEAD or sim.fight != null:
		return
	for s: SkaterState in _angry_men(sim):
		var way: Vector2 = body.pos - s.pos
		var made := SkaterInput.new()
		var shoves: bool = wrong >= tuning.shove_after and _safe == 0.0 and not body.down
		if shoves or way.length() > tuning.angry_gap:
			made.move = way.normalized()
		inputs[s.id] = made
		if shoves and way.length() < sim.tuning.skater_radius * 2.0 + 0.1:
			_fall(sim, s, way.normalized() * tuning.knock_speed, "shove")


## He can throw a check like anybody else, and nobody can send him off for it.
func _lunge(sim: MatchSim, input: SkaterInput) -> void:
	body.check_left = maxf(body.check_left - MatchSim.DT, 0.0)
	body.check_wait = maxf(body.check_wait - MatchSim.DT, 0.0)
	if input.shoot and not body.shoot_was_down and body.check_wait == 0.0 and not body.down:
		var way: Vector2 = input.move if input.move.length() > 0.1 else body.vel if body.vel.length() > 1.0 else body.facing_dir()
		input.aim = Vector3(body.pos.x + way.x * 5.0, 0.0, body.pos.y + way.y * 5.0)
		Contact._lunge(sim, body, input)
	body.shoot_was_down = input.shoot


## Down he goes. The puck is loose if he had it.
func _flatten(sim: MatchSim, s: SkaterState, way: Vector2) -> void:
	body.check_left = 0.0
	if s.steady_left > 0.0 or s.stun_left > 0.0:
		return
	var force: float = maxf((body.vel - s.vel).dot(way), sim.tuning.knock_down_force)
	if sim.puck.carrier == s.id:
		sim.lose_puck(s)
	s.down = true
	s.flying = true
	s.flew = 0.0
	s.stun_left = sim.tuning.down_time
	s.vel += way * force * sim.tuning.hit_push
	s.check_left = 0.0
	s.poke_left = 0.0
	_safe = maxf(_safe, tuning.down_time)
	sim.emit(SimEvent.REF_HIT, sim.on_ice(s.pos), s.id, force, "", s.team)


func _skate(sim: MatchSim, input: SkaterInput) -> void:
	if body.down:
		body.stun_left = maxf(body.stun_left - MatchSim.DT, 0.0)
		body.down = body.stun_left > 0.0
		_safe = tuning.safe_time
	Skating.step(body, input, sim.puck, sim.tuning, MatchSim.DT)
	Skating.collide(body, sim.rink, sim.tuning)
	for g: GoalieState in sim.goalies:
		Skating.collide_goalie(body, g, sim.tuning)
	for s: SkaterState in sim.active:
		var gap: Vector2 = body.pos - s.pos
		var room: float = sim.tuning.skater_radius * 2.0
		if gap.length() >= room or body.down or s.down:
			continue
		var way: Vector2 = gap.normalized() if gap.length() > 0.01 else Vector2.RIGHT
		if body.check_left > 0.0 and sim.phase in [MatchSim.Phase.PLAY, MatchSim.Phase.DEAD]:
			_flatten(sim, s, -way)
			continue
		if (s.vel - body.vel).dot(way) > tuning.knock_speed and _safe == 0.0 and sim.phase == MatchSim.Phase.PLAY:
			_fall(sim, s, s.vel, "hit")
		else:
			# Only he gives way, so he never decides a play.
			body.pos += way * (room - gap.length())
	Skating.collide(body, sim.rink, sim.tuning)


func _fall(sim: MatchSim, by: SkaterState, push: Vector2, how: String) -> void:
	body.down = true
	body.stun_left = tuning.down_time
	body.vel = push * tuning.knock_push
	sim.emit(SimEvent.REF_DOWN, sim.on_ice(body.pos), by.id, push.length(), how, by.team)
