class_name RefCareer
extends RefCounted
## You as a referee: which games they let you do, and how you did in them.

const FILE: String = "user://ref.cfg"
const STEPS: Array[String] = ["Beer league", "House league", "The minors", "The AHA", "Playoffs", "Cup Final"]
## The step a new season starts at once you have done the final.
const HOME_STEP: int = 3
const MOST_KEPT: int = 200
enum News { NOTHING, UP, DOWN, FINAL, FIRED }


## One game to referee.
class Job:
	var style: Whistle.Style = Whistle.Style.SKATE
	var lines: bool = true
	## The home team first.
	var clubs := Vector2i(0, 1)
	var skaters: int = 3
	var minutes: int = 3
	var level: int = 1
	var for_career: bool = false


## A game you did.
class Done:
	var clubs := Vector2i(0, 1)
	var score := Vector2i.ZERO
	var step: int = 0
	var percent: int = 0
	var calls := Vector3i.ZERO


var style: Whistle.Style = Whistle.Style.SKATE
var lines: bool = true
var step: int = 0
## Good and bad games on this step.
var good: int = 0
var bad: int = 0
## Bad games they still remember. A good one makes them forget one.
var strikes: int = 0
var finals: int = 0
var fired: bool = false
var games: Array[Done] = []
var tuning: RefTuning = load("res://tuning/ref.tres") as RefTuning
var _seed: int = 0
## How good each club is, worked out once: it takes a while.
static var _worth: Dictionary[int, int] = {}


static func begin(p_style: Whistle.Style, p_lines: bool, seed_value: int) -> RefCareer:
	var made := RefCareer.new()
	made.style = p_style
	made.lines = p_lines
	made._seed = seed_value
	return made


## The next game. The same until it is done, whenever you look.
func job() -> Job:
	var made := Job.new()
	made.style = style
	made.lines = lines
	made.for_career = true
	made.skaters = tuning.step_sizes[step]
	made.minutes = tuning.step_minutes[step]
	made.level = tuning.step_levels[step]
	var all: Array[int] = League.teams_of(League.Group.AHA)
	if _worth.is_empty():
		for club: int in all:
			_worth[club] = League.club(club).shown_ratings()[0]
	all.sort_custom(func(a: int, b: int) -> bool: return _worth[a] < _worth[b] or _worth[a] == _worth[b] and a < b)
	# The best teams are the last ones, and only they are in the playoffs.
	var half: int = all.size() / 2
	var from: Array[int] = all.slice(0, half) if step < HOME_STEP else all if step == HOME_STEP else all.slice(half)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, games.size()])
	made.clubs.x = from[rng.randi_range(0, from.size() - 1)]
	from.erase(made.clubs.x)
	made.clubs.y = from[rng.randi_range(0, from.size() - 1)]
	return made


func finish(done: Done) -> News:
	done.step = step
	games.append(done)
	if done.percent >= tuning.good_game:
		good += 1
		strikes = maxi(strikes - 1, 0)
		if good < tuning.games_to_move[step]:
			return News.NOTHING
		if step == STEPS.size() - 1:
			finals += 1
			_go_to(HOME_STEP)
			return News.FINAL
		_go_to(step + 1)
		return News.UP
	if done.percent >= tuning.bad_game:
		return News.NOTHING
	bad += 1
	strikes += 1
	if strikes >= tuning.bad_to_fire:
		fired = true
		return News.FIRED
	if step > 0 and bad >= tuning.bad_to_drop:
		_go_to(step - 1)
		return News.DOWN
	return News.NOTHING


func _go_to(where: int) -> void:
	step = where
	good = 0
	bad = 0


## What the last game changed, in words.
func tell(news: News) -> String:
	match news:
		News.UP:
			return "You move up: %s." % STEPS[step]
		News.DOWN:
			return "You drop down: %s." % STEPS[step]
		News.FINAL:
			return "You did the Cup Final!"
		News.FIRED:
			return "You're fired."
	var need: int = tuning.games_to_move[step] - good
	return "%d good %s to go." % [need, "game" if need == 1 else "games"]


## The average of every game, or -1 before the first.
func average() -> int:
	if games.is_empty():
		return -1
	var sum: int = 0
	for done: Done in games:
		sum += done.percent
	return roundi(sum / float(games.size()))


func write(to: String = FILE) -> void:
	if GameSettings.keep_file and to == FILE:
		return
	var file := ConfigFile.new()
	for name: StringName in [&"style", &"lines", &"step", &"good", &"bad", &"strikes", &"finals", &"fired", &"_seed"]:
		file.set_value("career", name, get(name))
	var rows: Array[PackedInt32Array] = []
	for done: Done in games.slice(-MOST_KEPT):
		rows.append(PackedInt32Array([done.clubs.x, done.clubs.y, done.score.x, done.score.y, done.step, done.percent, done.calls.x, done.calls.y, done.calls.z]))
	file.set_value("career", "games", rows)
	file.save(to)


## Null if there is none, or if somebody has been at the file.
static func read(from: String = FILE) -> RefCareer:
	var file := ConfigFile.new()
	if file.load(from) != OK:
		return null
	var made := RefCareer.new()
	for name: StringName in [&"style", &"step", &"good", &"bad", &"strikes", &"finals", &"_seed", &"lines", &"fired"]:
		var kept: Variant = file.get_value("career", name, null)
		if typeof(kept) != typeof(made.get(name)):
			return null
		made.set(name, kept)
	if made.step < 0 or made.step >= STEPS.size() or made.style < 0 or made.style >= Whistle.Style.size():
		return null
	var rows: Variant = file.get_value("career", "games", [])
	if rows is not Array:
		return null
	for row: Variant in rows:
		if row is not PackedInt32Array or (row as PackedInt32Array).size() != 9:
			return null
		var done := Done.new()
		done.clubs = Vector2i(row[0], row[1])
		if done.clubs.x < 0 or done.clubs.y < 0 or maxi(done.clubs.x, done.clubs.y) >= League.size() or row[4] < 0 or row[4] >= STEPS.size():
			return null
		done.score = Vector2i(row[2], row[3])
		done.step = row[4]
		done.percent = row[5]
		done.calls = Vector3i(row[6], row[7], row[8])
		made.games.append(done)
	return made
