class_name ProNight
extends RefCounted
## One game of your pro: counts what he does, grades it, and watches the coach's goals.

enum Part { OFFENSE, DEFENSE, TEAM }

const PARTS: Array[String] = ["Offense", "Defense", "Team play"]
const LETTERS: Array[String] = ["A+", "A", "A-", "B+", "B", "B-", "C+", "C", "C-", "D+", "D", "D-", "F"]
## What each thing the coach can ask for is called, what is counted, and how many. With
## "most" it is no more than that.
const TASKS: Array[Dictionary] = [
	{"words": "Score a goal", "what": "goal", "least": 1, "worth": 5},
	{"words": "Get a point", "what": "point", "least": 1, "worth": 4},
	{"words": "Set up a goal", "what": "assist", "least": 1, "worth": 4},
	{"words": "Take 3 shots", "what": "shot", "least": 3, "worth": 3},
	{"words": "Land 3 hits", "what": "hit", "least": 3, "worth": 3},
	{"words": "Win the puck back twice", "what": "steal", "least": 2, "worth": 3},
	{"words": "Complete 6 passes", "what": "pass", "least": 6, "worth": 3},
	{"words": "Win 3 faceoffs", "what": "draw_won", "least": 3, "worth": 3, "only": ProLines.Position.CENTRE},
	{"words": "Block a shot", "what": "block", "least": 1, "worth": 4, "only": ProLines.Position.DEFENSE},
	{"words": "Stay out of the box", "what": "penalty", "least": 0, "worth": 2, "most": true},
	{"words": "No goals against while you're out there", "what": "goal_against", "least": 0, "worth": 4, "most": true},
	{"words": "Come off when I call you", "what": "late", "least": 0, "worth": 2, "most": true},
]

var tuning: ProTuning
var team: int = 0
var man: int = 0
var counts: Dictionary[String, int] = {}
var tasks: Array[Dictionary] = []
## Seconds on the ice.
var ice: float = 0.0
## The score when he last sat down.
var score_then: Array[int] = [0, 0]
var hurt: bool = false
## Hurt by a punch, and who did it when: "Hit by Berg in the 2nd period".
var knocked_out: bool = false
var hurt_words: String = ""
## Whoever hit him last.
var _hitter: int = -1
var _sums: Array[float] = [0.0, 0.0, 0.0]
## His team's last men on the puck since the other team had it, as places on the roster.
var _touches: Array[int] = []
var _shift: float = 0.0
var _was_late: bool = false
var _passing: bool = false


func _init(p_tuning: ProTuning, p_man: int, position: int, seed_value: int, p_team: int = 0) -> void:
	tuning = p_tuning
	man = p_man
	team = p_team
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var left: Array[Dictionary] = TASKS.filter(func(task: Dictionary) -> bool: return int(task.get("only", position)) == position)
	while tasks.size() < tuning.task_count and not left.is_empty():
		tasks.append(left.pop_at(rng.randi_range(0, left.size() - 1)))


func count(what: String) -> int:
	return counts.get("goal", 0) + counts.get("assist", 0) if what == "point" else counts.get(what, 0)


func _add(what: String) -> void:
	counts[what] = counts.get(what, 0) + 1
	if tuning.worth.has(what):
		var worth: Vector2 = tuning.worth[what]
		_sums[int(worth.x)] += worth.y


## Once a tick.
func update(sim: MatchSim) -> void:
	var me: int = Shifts.skater_of(sim, team, man)
	var out: bool = me >= 0 and sim.skaters[me].place == SkaterState.Place.ICE
	for e: SimEvent in sim.events:
		_notice(e, sim, me, out)
	if not out:
		return
	if sim.phase == MatchSim.Phase.PLAY and sim.solo == null:
		ice += MatchSim.DT
		_shift += MatchSim.DT
	if sim.skaters[me].called_for > tuning.late_after and not _was_late:
		_was_late = true
		_add("late")


func _notice(e: SimEvent, sim: MatchSim, me: int, out: bool) -> void:
	var mine: bool = me >= 0 and e.skater == me
	match e.type:
		SimEvent.LINE_CHANGE:
			if e.team == team and e.other == man:
				counts["shifts"] = counts.get("shifts", 0) + 1
				if not _was_late:
					_add("shift")
				_was_late = false
				_shift = 0.0
				score_then = sim.score.duplicate()
		SimEvent.SHOT:
			if mine and sim.shootout == null:
				_add("shot")
		SimEvent.PASS:
			_passing = mine
			if mine and e.other >= 0:
				counts["tries"] = counts.get("tries", 0) + 1
		SimEvent.PASS_DONE:
			if mine:
				_add("pass")
			_passing = false
		SimEvent.PICKUP:
			if e.team != team:
				if _passing:
					_add("bad_pass")
				_touches.clear()
			else:
				var who: int = sim.skaters[e.skater].man
				_touches.erase(who)
				_touches.append(who)
			_passing = false
		SimEvent.PUCK_LOST:
			if mine:
				_add("giveaway")
		SimEvent.HIT:
			if mine:
				_add("hit")
			elif me >= 0 and e.other == me:
				_hitter = e.skater
		SimEvent.POKE, SimEvent.STICK_LIFT:
			if mine and e.detail == "won":
				_add("steal")
		SimEvent.BODY:
			if mine and sim.puck.vel.length() > sim.tuning.intercept_hard_speed * 0.5 and sim.skaters[me].team != _shooting(sim):
				_add("block")
		SimEvent.FACEOFF_WON:
			if out and sim.centre_of(team) == sim.skaters[me]:
				_add("draw_won" if e.team == team else "draw_lost")
		SimEvent.PENALTY:
			if mine:
				_add("penalty")
		SimEvent.FIGHT_OVER:
			if mine or me >= 0 and e.other == me:
				_add("fight_won" if mine else "fight_lost")
		SimEvent.INJURY:
			if mine and not hurt:
				hurt = true
				knocked_out = e.detail == "knockout"
				hurt_words = _how(sim, e.other if knocked_out else _hitter)
		SimEvent.GOAL:
			_count_goal(e, sim, me, out)


func _how(sim: MatchSim, by: int) -> String:
	var when: String = "in overtime" if sim.is_overtime() else "in the %s period" % ["1st", "2nd", "3rd"][clampi(sim.period - 1, 0, 2)]
	if by < 0:
		return "It happened " + when
	var kit: TeamData = League.team(1 - team)
	return "%s by %s %s" % ["Knocked out" if knocked_out else "Hit", kit.player_names[sim.skaters[by].man % kit.player_names.size()].capitalize(), when]


## The team whose shot is on its way: whoever touched it before it hit him.
func _shooting(sim: MatchSim) -> int:
	return 1 - team if _touches.is_empty() else team


func _count_goal(e: SimEvent, sim: MatchSim, me: int, out: bool) -> void:
	if e.detail != "":
		if e.detail == "penalty_shot" and e.skater == me and me >= 0:
			_add("goal")
		return
	if e.team == team:
		var scorer: int = sim.skaters[Celly.scorer_of(sim, e.skater, e.team, e.pos)].man
		if scorer == man:
			_add("goal")
		else:
			_touches.erase(scorer)
			if man in _touches.slice(-2):
				_add("assist")
	if out:
		_add("goal_for" if e.team == team else "goal_against")
	_touches.clear()


## 0 to 100. A man who plays little is judged on what he did with it.
func grade_of(part: Part) -> float:
	var scale: float = sqrt(tuning.par_ice / maxf(ice, tuning.least_ice))
	return clampf(tuning.middle + _sums[part] * scale, 0.0, 100.0)


func grade() -> float:
	var parts: Array[float] = [grade_of(Part.OFFENSE), grade_of(Part.DEFENSE), grade_of(Part.TEAM)]
	parts.sort()
	# What he is best at counts most: nobody has to be good at everything.
	return clampf(parts[2] * 0.5 + parts[1] * 0.3 + parts[0] * 0.2, 0.0, 100.0)


static func letter(value: float, t: ProTuning) -> String:
	for i: int in t.letters.size():
		if value >= t.letters[i]:
			return LETTERS[i]
	return LETTERS[-1]


## Goals that say "no more than" only count once the game is over.
func has_done(task: Dictionary) -> bool:
	return count(task["what"]) <= int(task["least"]) if task.get("most", false) else count(task["what"]) >= int(task["least"])


func has_failed(task: Dictionary) -> bool:
	return task.get("most", false) and not has_done(task)


## "1/3", or nothing for the ones that need no counting.
func progress(task: Dictionary) -> String:
	return "" if task.get("most", false) or int(task["least"]) < 2 else "%d/%d" % [mini(count(task["what"]), int(task["least"])), int(task["least"])]


func task_points() -> int:
	var sum: int = 0
	for task: Dictionary in tasks:
		sum += int(task["worth"]) * int(has_done(task))
	return sum


## What the coach says when he sits down.
func coach_words(rng_pick: int) -> String:
	var worst: Part = Part.OFFENSE
	var best: Part = Part.OFFENSE
	for part: int in PARTS.size():
		if grade_of(part as Part) < grade_of(worst):
			worst = part as Part
		if grade_of(part as Part) > grade_of(best):
			best = part as Part
	var lines: Array[String]
	if _was_late or count("late") > 1:
		lines = ["When I call you, come off. The bench doesn't bite.", "You were out there so long I sold your seat."]
	elif grade_of(worst) < tuning.middle - 12.0:
		lines = [["Shoot the puck. It won't shoot itself.", "The net is the red thing with the holes in it."],
			["Find your man. He's the one scoring.", "Their goalie is asleep. Ours is filing a complaint."],
			["The guys in our jersey are on our team. Pass to them.", "Take care of the puck. It has a family."]][worst]
	elif grade_of(best) > tuning.middle + 12.0:
		lines = [["Keep doing that. Whatever that was.", "That's how you put it in the net. More, please."],
			["Nobody gets past you. I like it.", "You're a wall. A nice wall."],
			["Good shift. The boys love playing with you.", "Smart hockey. I almost smiled."]][best]
	else:
		lines = ["Fine. Not good, not bad. Fine.", "Short shifts. Keep your feet moving.", "Drink some water. Then go do something useful."]
	return lines[rng_pick % lines.size()]
