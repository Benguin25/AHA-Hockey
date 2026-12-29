class_name SimStory
extends RefCounted
## What happened in a skipped game. Only the score was worked out, so this makes up the
## rest to fit it: who scored, when, and what else there was to see. The same game always
## gives the same story. No nodes in here, so it can be tested by itself.

enum Kind { GOAL, SAVE, POST, HIT, FIGHT }

const PERIOD: float = 20.0
const FULL: float = 60.0
## No two goals closer than this, in minutes.
const GAP: float = 0.6
## How often a defender is the one who scores, against a forward as good as he is.
const BACK_SHARE: float = 0.35
## How much more a better shooter scores.
const SKILL_WORTH: float = 0.045
const SAYS: Dictionary[Kind, String] = {Kind.SAVE: "Huge save", Kind.POST: "Off the post", Kind.HIT: "Big hit", Kind.FIGHT: "Fight"}


class Moment:
	extends RefCounted
	## Minutes since the start.
	var at: float = 0.0
	var kind: Kind = Kind.GOAL
	## 0 for the home team.
	var side: int = 0
	## Their places on the roster, for a goal: the scorer first.
	var men: Array[int] = []
	var who: String = ""
	var helpers: PackedStringArray = []


class Pro:
	extends RefCounted
	## The man whose career it is. What he did was worked out already, so the story has to fit.
	var side: int = 0
	## His place on the roster.
	var man: int = 0
	## NOBODY_KNOWS leaves both to luck.
	var goals: int = NOBODY_KNOWS
	var assists: int = 0


const NOBODY_KNOWS: int = -1

var moments: Array[Moment] = []
## When the game ended, in minutes.
var ends: float = FULL
## The home team first.
var _kits: Array[TeamData] = []
var _pro: Pro
## How often each man scores, by side.
var _chances: Array[PackedFloat64Array] = [PackedFloat64Array(), PackedFloat64Array()]
## What he did in each of his team's goals still to come: "goal", "assist" or nothing.
var _his: Array[String] = []


## Without kits, the two clubs as everybody knows them.
static func of(game: Season.Game, year: int, kits: Array[TeamData] = [], pro: Pro = null) -> SimStory:
	var story := SimStory.new()
	story._kits.assign(kits if not kits.is_empty() else [League.club(game.clubs.x), League.club(game.clubs.y)])
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([year, game.day, game.clubs, game.score])
	if pro != null and pro.goals != NOBODY_KNOWS:
		story._pro = pro
		story._deal_his(dice, game.score[pro.side])
	var goals: Array[int] = []
	for side: int in 2:
		for i: int in game.score[side]:
			goals.append(side)
	var last: int = 0 if game.score.x > game.score.y else 1
	if game.late:
		goals.erase(last)
	for i: int in range(goals.size() - 1, 0, -1):
		var k: int = dice.randi_range(0, i)
		var was: int = goals[i]
		goals[i] = goals[k]
		goals[k] = was
	# Random moments in order, then spread by the gap, so they never land on each other.
	var gap: float = minf(GAP, 30.0 / maxf(goals.size(), 1.0))
	var times: Array[float] = []
	for i: int in goals.size():
		times.append(dice.randf_range(0.4, FULL - 0.4 - gap * goals.size()))
	times.sort()
	for i: int in goals.size():
		story._goal(dice, goals[i], times[i] + gap * i)
	if game.late:
		story.ends = FULL + dice.randf_range(0.5, 4.8)
		story._goal(dice, last, story.ends)
	for i: int in dice.randi_range(4, 6):
		var it := Moment.new()
		it.at = dice.randf_range(1.0, FULL - 1.0)
		it.side = dice.randi_range(0, 1)
		var luck: float = dice.randf()
		it.kind = Kind.SAVE if luck < 0.45 else Kind.HIT if luck < 0.80 else Kind.POST if luck < 0.93 else Kind.FIGHT
		var kit: TeamData = story._kits[it.side]
		it.who = kit.player_names[kit.skaters()] if it.kind == Kind.SAVE else kit.player_names[dice.randi_range(0, mini(kit.skaters(), TeamData.CORE) - 1)]
		story.moments.append(it)
	story.moments.sort_custom(func(a: Moment, b: Moment) -> bool: return a.at < b.at)
	return story


## Which of his team's goals he scored and which he set up.
func _deal_his(dice: RandomNumberGenerator, team_goals: int) -> void:
	for i: int in team_goals:
		_his.append("goal" if i < _pro.goals else "assist" if i < _pro.goals + _pro.assists else "")
	for i: int in range(_his.size() - 1, 0, -1):
		var k: int = dice.randi_range(0, i)
		var was: String = _his[i]
		_his[i] = _his[k]
		_his[k] = was


func _goal(dice: RandomNumberGenerator, side: int, at: float) -> void:
	var it := Moment.new()
	it.at = at
	it.side = side
	var kit: TeamData = _kits[side]
	if _chances[side].is_empty():
		for man: int in kit.skaters():
			_chances[side].append(exp((Skills.offense(kit.skills_of(man)) - 75) * SKILL_WORTH) * (BACK_SHARE if man in kit.backs else 1.0))
	var chances: PackedFloat64Array = _chances[side].duplicate()
	var did: String = ""
	if _pro != null and _pro.side == side:
		did = _his.pop_back()
		chances[_pro.man] = 0.0
	var men: Array[int] = []
	if did == "goal":
		men.append(_pro.man)
	var count: int = 1 + (0 if dice.randf() < 0.1 else 1 if dice.randf() < 0.25 else 2)
	if did == "assist":
		count = maxi(count, 2)
	while men.size() < mini(count, chances.size()):
		if did == "assist" and men.size() == 1:
			men.append(_pro.man)
			continue
		men.append(_draw(dice, chances))
		chances[men.back()] = 0.0
	it.men = men
	it.who = kit.player_names[men[0]]
	for i: int in range(1, men.size()):
		it.helpers.append(kit.player_names[men[i]])
	moments.append(it)


static func _draw(dice: RandomNumberGenerator, chances: PackedFloat64Array) -> int:
	var all: float = 0.0
	for one: float in chances:
		all += one
	var left: float = dice.randf() * all
	for i: int in chances.size():
		left -= chances[i]
		if left <= 0.0 and chances[i] > 0.0:
			return i
	var best: int = 0
	for i: int in chances.size():
		if chances[i] > chances[best]:
			best = i
	return best


## The scoreboard clock counts down.
static func clock_words(at: float, over: bool = false) -> String:
	var into: float = at - FULL if at > FULL else fmod(at, PERIOD)
	var left: float = 0.0 if over else (5.0 if at > FULL else PERIOD) - into
	return "%d:%02d" % [int(left), int(fmod(left, 1.0) * 60.0)]


static func period_words(at: float) -> String:
	return "Overtime" if at > FULL else ["1st period", "2nd period", "3rd period"][clampi(int(at / PERIOD), 0, 2)]
