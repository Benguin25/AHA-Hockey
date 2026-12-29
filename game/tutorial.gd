class_name Tutorial
extends RefCounted
## Runs the lessons: sets up each one, moves the other players, and watches what
## happens in the sim to see if you did it. The lessons are in data/tutorial.tres.

## The words on screen changed.
signal changed
## Everyone was put somewhere new.
signal placed
signal lesson_done
signal finished

const OUR_TEAM: int = 0

var plan: LessonPlan
## Which lesson, from 0. Equal to the number of lessons on the goodbye card.
var at: int = 0
## A tip under way, and whether it is praise.
var note: String = ""
var praise: bool = false

var _sim: MatchSim
var _seat: HumanSeat
var _foe: SkaterState
var _done: bool = false
var _wait: float = 0.0
var _retry: float = 0.0
var _note_left: float = 0.0
var _puck_gone: float = 0.0
## Seconds of whatever has to be held.
var _held: float = 0.0
## The pass on its way, or just taken, is the kind this lesson asks for.
var _right_pass: bool = false
var _leg: int = 0
## Where he had the puck last in front of the opponent: -1 left, 1 right.
var _side: float = 0.0


func _init(p_plan: LessonPlan, sim: MatchSim, seat: HumanSeat) -> void:
	plan = p_plan
	_sim = sim
	_seat = seat
	_foe = sim.centre_of(1 - OUR_TEAM)


func begin() -> void:
	_open(0)


func is_over() -> bool:
	return at >= plan.lessons.size()


func lesson() -> Lesson:
	return null if is_over() else plan.lessons[at]


func skip() -> void:
	if is_over():
		finished.emit()
	else:
		_open(at + 1)


func restart() -> void:
	if not is_over():
		_open(at)


## Moves everyone you are not playing.
func fill(inputs: Array[SkaterInput]) -> void:
	for s: SkaterState in _sim.skaters:
		if inputs[s.id] != null:
			continue
		var input := SkaterInput.new()
		if s == _foe:
			_move_foe(input)
		var ahead: Vector2 = s.pos + s.facing_dir() * 5.0
		input.aim = Vector3(ahead.x, 0.0, ahead.y)
		inputs[s.id] = input


## Call after every sim tick.
func watch() -> void:
	_note_left -= MatchSim.DT
	if note != "" and _note_left <= 0.0 and not _done:
		_say("")
	if _done or is_over():
		_wait -= MatchSim.DT
		if _wait <= 0.0:
			skip()
		return
	for e: SimEvent in _sim.events:
		_judge(e)
	_judge_holding()
	if _done:
		return
	if _retry > 0.0:
		_retry -= MatchSim.DT
		if _retry <= 0.0:
			_place()
	elif _puck_is_gone():
		_place()


func _open(which: int) -> void:
	at = which
	_done = false
	_say("")
	if is_over():
		_wait = plan.done_pause
		return
	_place()


func _place() -> void:
	var l: Lesson = lesson()
	_retry = 0.0
	_puck_gone = 0.0
	_held = 0.0
	_right_pass = false
	_side = 0.0
	_leg = 0
	_seat.skater = l.you
	if l.faceoff:
		_sim.arrange_faceoff(Vector2.ZERO)
	else:
		_sim.arrange(l.places, l.holder)
	placed.emit()


## The controller was picked up, or put down.
func name_keys() -> void:
	note = ""


func _say(words: String, good: bool = false) -> void:
	note = Keys.fill(words)
	praise = good
	_note_left = plan.note_time
	changed.emit()


func _pass_lesson() -> void:
	_done = true
	_wait = plan.done_pause
	_say("NICE", true)
	lesson_done.emit()


func _try_again(words: String) -> void:
	_say(words)
	_retry = plan.retry_pause


func _judge(e: SimEvent) -> void:
	if _done or _retry > 0.0:
		return
	var ours: bool = e.skater >= 0 and _sim.skaters[e.skater].team == OUR_TEAM
	if e.type == SimEvent.PASS and ours and e.other < 0 and lesson().goal in [&"pass", &"one_timer", &"one_touch", &"saucer"] and not _right_pass:
		_say("Keep pointing at your teammate until the pass leaves.")
	match lesson().goal:
		&"pass":
			if e.type == SimEvent.PASS_DONE and ours:
				_pass_lesson()
		&"shot":
			if e.type == SimEvent.SHOT and ours:
				_pass_lesson()
		&"slap":
			if e.type == SimEvent.SHOT and ours:
				if e.detail == "slap":
					_pass_lesson()
				else:
					_try_again("That was a wrist shot. {hold_shoot} longer.")
		&"one_timer":
			if e.type == SimEvent.SHOT and ours:
				if e.detail == "one_timer":
					_pass_lesson()
				else:
					_try_again("The puck has to be on its way when you shoot. Pass first.")
			elif e.type == SimEvent.PASS_DONE and ours:
				# A one-timer in this same tick comes right after and replaces this.
				_say("Too late. {hold_shoot} while the pass is still moving.")
		&"one_touch":
			if e.type == SimEvent.PASS_DONE and ours:
				# The sim starts the next pass by itself if you pressed in time.
				_right_pass = _sim.skaters[e.other].pass_charge > 0.0
				if not _right_pass:
					_say("Too late. Press {pass_puck} again while the pass is still moving.")
			elif e.type == SimEvent.PASS and ours and _right_pass:
				_pass_lesson()
		&"saucer":
			if e.type == SimEvent.PASS and ours:
				_right_pass = e.detail == "saucer"
			elif e.type == SimEvent.PASS_DONE and ours:
				if _right_pass:
					_pass_lesson()
				else:
					_try_again("That one stayed on the ice. Use {saucer}.")
			elif e.type in [SimEvent.PICKUP, SimEvent.TOUCH, SimEvent.BODY] and e.team != OUR_TEAM:
				_try_again("He got in the way. Point at your teammate and use {saucer}.")
		&"deke", &"toe_drag", &"spin", &"one_hand":
			if e.type == SimEvent.DEKE and ours:
				if e.detail != lesson().goal:
					_say("That was a different move. Look below at what to press.")
				elif _foe.pos.distance_to(_sim.skaters[e.skater].pos) <= plan.deke_range:
					_pass_lesson()
				else:
					_say("Get closer to him first.")
		&"faceoff":
			if e.type == SimEvent.FACEOFF_WON:
				if e.team == OUR_TEAM and _sim.faceoff_timer >= -_sim.tuning.faceoff_patience:
					_pass_lesson()
				else:
					_try_again("Too slow. {press_shoot} as soon as the puck drops.")
		&"check":
			if e.type == SimEvent.HIT and ours:
				_pass_lesson()
		&"poke":
			_judge_steal(e, ours, SimEvent.POKE, "{stick_move}")
		&"lift":
			_judge_steal(e, ours, SimEvent.STICK_LIFT, "{stick_lift}")


## Both can fail even when done right, as in a real game.
func _judge_steal(e: SimEvent, ours: bool, wanted: StringName, key: String) -> void:
	if not ours:
		return
	if e.type == wanted:
		if e.detail == "won":
			_pass_lesson()
		else:
			_say("So close. He held on, go again.")
	elif e.type in [SimEvent.HIT, SimEvent.POKE, SimEvent.STICK_LIFT] and (e.type == SimEvent.HIT or e.detail == "won"):
		_try_again("That works too, but this one is %s." % key)


## Lessons about what you are doing rather than something that happened.
func _judge_holding() -> void:
	if _done or _retry > 0.0:
		return
	var me: SkaterState = _sim.skaters[_seat.skater]
	match lesson().goal:
		&"skate":
			_held += MatchSim.DT if me.sprinting else 0.0
			if _held >= plan.sprint_time:
				_pass_lesson()
		&"backwards":
			_held += MatchSim.DT if me.backskating and me.vel.length() > 3.0 and not me.defending else 0.0
			if _held >= plan.backwards_time:
				_pass_lesson()
		&"protect":
			_held += MatchSim.DT if me.protecting else 0.0
			if _held >= plan.protect_time:
				_pass_lesson()
		&"deke":
			# With a controller he does it by hand: across to one side and back to the other.
			if Pad.on and _sim.puck.carrier == me.id and _foe.pos.distance_to(me.pos) <= plan.deke_range:
				var far: float = rad_to_deg(me.stick_angle)
				if absf(far) >= plan.deke_across:
					if _side != 0.0 and signf(far) != _side:
						_pass_lesson()
					_side = signf(far)
		&"switch":
			if _seat.skater != lesson().you:
				_pass_lesson()
		&"faceoff":
			if _sim.phase == MatchSim.Phase.FACEOFF and _sim.faceoff_timer > 0.0 and me.pickup_wait > 0.0 and note == "":
				_say("Too early. Wait for the drop, then try again.")


## True once the team that should have the puck has been without it for a while.
func _puck_is_gone() -> bool:
	if _sim.phase == MatchSim.Phase.FACEOFF:
		return false
	var l: Lesson = lesson()
	var team: int = OUR_TEAM if l.faceoff or l.holder < 0 else _sim.skaters[l.holder].team
	var gone: bool = l.holder >= 0 and _sim.team_in_control() != team
	_puck_gone = _puck_gone + MatchSim.DT if gone else 0.0
	return _puck_gone > plan.lost_puck_time or (_sim.phase == MatchSim.Phase.DEAD and _sim.dead_timer <= MatchSim.DT * 2.0)


func _move_foe(input: SkaterInput) -> void:
	if is_over() or _done:
		return
	var l: Lesson = lesson()
	if l.foe_chases:
		var away: Vector2 = _sim.skaters[_seat.skater].pos - _foe.pos
		if away.length() > plan.chase_gap:
			input.move = away.normalized() * l.foe_speed
	elif not l.foe_path.is_empty():
		var to: Vector2 = l.foe_path[_leg] - _foe.pos
		if to.length() < 1.0:
			_leg = (_leg + 1) % l.foe_path.size()
		input.move = to.normalized() * l.foe_speed
