class_name ProCareer
extends RefCounted
## One player's whole career: the tryout, the draft, his seasons, what the coach thinks of
## him, his points, and what happens between games. No nodes, so it can be tested by itself.

const FILE := "user://pro.cfg"
const SEASON_FILE := "user://pro_season.cfg"
const COUNTED: Array[String] = ["goal", "assist", "shot", "hit", "steal", "block", "penalty", "goal_for", "goal_against"]
const FEELINGS: Array[String] = ["coach", "mates", "fans"]
## Everything that is written down as it is.
const KEPT: Array[StringName] = [&"position", &"size", &"length", &"drafted", &"pick", &"club", &"line", &"coach", &"mates", &"fans", &"points",
	&"part_points", &"grades", &"totals", &"history", &"years_left", &"pay", &"year", &"cards", &"seen", &"tryout", &"last", &"closed"]


var tuning: ProTuning = load("res://tuning/pro.tres") as ProTuning
var player := CreatedPlayer.new()
var position: int = ProLines.Position.CENTRE
## Skaters a side, and games in a season.
var size: int = 5
var length: int = 20
var season: Season
var drafted: bool = false
var pick: int = 0
var club: int = 0
## 0 is the first line.
var line: int = 3
var coach: float = 0.0
var mates: float = 0.0
var fans: float = 0.0
## Skill points to spend, and the part of one that is left over.
var points: int = 0
var part_points: float = 0.0
## Every grade since he came to this team, newest last.
var grades: Array[float] = []
## This season, by what is counted.
var totals: Dictionary[String, int] = {}
## One entry for every finished season.
var history: Array[Dictionary] = []
var years_left: int = 0
## Thousands a year.
var pay: int = 0
var year: int = 0
## What he has to read or answer before the next game.
var cards: Array[Dictionary] = []
var seen: Array[String] = []
## The two teams whose jerseys the tryout is in.
var tryout := Vector2i(0, 1)
## How the last game went: grade, points and so on. Empty before the first.
var last: Dictionary = {}
## This season is in the books.
var closed: bool = false
var _rng := RandomNumberGenerator.new()


static func begin(p_player: CreatedPlayer, p_position: int, p_size: int, p_length: int, seed_value: int) -> ProCareer:
	var made := ProCareer.new()
	made.player = p_player
	made.position = p_position
	made.size = p_size
	made.length = p_length
	made._rng.seed = seed_value
	var t: ProTuning = made.tuning
	made.player.budget = t.start_points
	made.player.skills = _spread(p_position, t.start_points)
	made.coach = t.start_trust
	made.mates = t.start_mates
	made.fans = t.start_fans
	made.tryout.x = made._rng.randi_range(0, League.size() - 1)
	made.tryout.y = League.next(made.tryout.x, made._rng.randi_range(1, League.size() - 1))
	return made


## A rookie is a bit better at what his position needs.
static func _spread(p_position: int, sum: int) -> PackedInt32Array:
	var all := PackedInt32Array()
	all.resize(Skills.NAMES.size())
	all.fill(sum / Skills.NAMES.size())
	for i: int in all.size():
		var probe := PackedInt32Array()
		probe.resize(all.size())
		probe[i] = 2
		all[i] += 4 if ProLines.fit_for(probe, p_position) >= 2.0 else -3 if ProLines.fit_for(probe, p_position) == 0.0 else 1
	return all


## How good he is at his job, 40 to 99.
func overall() -> int:
	return overall_of(player.skills, position)


static func overall_of(all: PackedInt32Array, p_position: int) -> int:
	return roundi(ProLines.fit_for(all, p_position) / 2.5)


# ---- the teams ----

## The weakest man who plays where he does: he gives his place to the pro.
func worst_of(kit: TeamData) -> int:
	var worst: int = -1
	var least: float = INF
	for man: int in kit.skaters():
		if (man in kit.backs) != (position == ProLines.Position.DEFENSE):
			continue
		var value: float = ProLines.fit_for(kit.skills_of(man), position)
		if value <= least:
			least = value
			worst = man
	return worst


## Puts the pro on a team if it is his. Pass a copy.
func cast(kit: TeamData, which: int, his: bool) -> void:
	if not drafted:
		_cast_prospects(kit, which)
	if his:
		kit.sign_up(worst_of(kit), player)


## At the tryout nobody is anybody yet: the last men of many teams.
func _cast_prospects(kit: TeamData, which: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = which * 977 + 5
	var from: int = which
	for man: int in kit.player_names.size():
		from = League.next(from, 1)
		var other: TeamData = League.club(from)
		kit.player_names[man] = other.player_names[TeamData.CORE + man % (other.skaters() - TeamData.CORE)] if man < kit.skaters() else other.player_names[-1]
	for i: int in kit.skater_skills.size():
		kit.skater_skills[i] = tuning.prospect_skill + rng.randi_range(-tuning.prospect_spread, tuning.prospect_spread)
	kit.goalie_skills.fill(tuning.prospect_skill + tuning.prospect_spread)


## His place on the roster of a team that cast() went over.
func place_on(kit: TeamData) -> int:
	return kit.player_names.find(player.name)


## Who he plays next, and where. Side 0 is his.
func matchup() -> League.Matchup:
	var made: League.Matchup
	if not drafted:
		made = League.Matchup.new(tryout.x, tryout.y)
	else:
		var game: Season.Game = season.next_game()
		var home: bool = game.clubs.x == club
		made = League.Matchup.new(club, game.other(club), 0 if home else 1,
			Vector2i(League.Wear.HOME, League.Wear.AWAY) if home else Vector2i(League.Wear.AWAY, League.Wear.HOME))
	made.casting = func(kit: TeamData, side: int) -> void: cast(kit, made.clubs[side], side == 0)
	return made


## The lines of both teams, for Shifts.
func lines_for(game: League.Matchup) -> Array[Array]:
	var kit: TeamData = game.squad(0)
	var both: Array[Array] = []
	both.append(ProLines.draw_up(kit.all_skills(), kit.backs, size, place_on(kit), line if drafted else 1, position))
	both.append(ProLines.draw_up(game.squad(1).all_skills(), game.squad(1).backs, size))
	return both


# ---- after a game ----

## He played it. His team's goals first.
func finish_game(night: ProNight, score: Vector2i, late: bool) -> void:
	var grade: float = snappedf(night.grade(), 0.1)
	if not drafted:
		last = _look_back(grade, night, score, 0)
		_draft(grade)
		return
	var home: bool = season.next_game().clubs.x == club
	season.play(score if home else Vector2i(score.y, score.x), late)
	var gained: float = _worth(grade) + night.task_points() * _season_share()
	_take_in(night.counts, grade, gained, night.task_points())
	last = _look_back(grade, night, score, last.get("points", 0))
	_what_now(score.x > score.y)


func _look_back(grade: float, night: ProNight, score: Vector2i, gained: int) -> Dictionary:
	return {"grade": grade, "points": gained, "goals": night.count("goal"), "assists": night.count("assist"), "won": score.x > score.y,
		"done": night.tasks.filter(night.has_done).size(), "tasks": night.tasks.size()}


## Points a game are worth less in a long season, or he would be the best there is by Christmas.
func _season_share() -> float:
	return pow(tuning.par_season / length, tuning.season_power)


func _worth(grade: float) -> float:
	return maxf(tuning.game_points + (grade - tuning.middle) * tuning.grade_points, 0.5) * _season_share()


func _take_in(counts: Dictionary[String, int], grade: float, gained: float, done: int = 0) -> void:
	totals["games"] = totals.get("games", 0) + 1
	for what: String in COUNTED:
		totals[what] = totals.get(what, 0) + counts.get(what, 0)
	grades.append(grade)
	totals["grade"] = totals.get("grade", 0) + roundi(grade)
	part_points += gained
	var whole: int = floori(part_points)
	part_points -= whole
	points += whole
	feel("coach", (grade - tuning.middle) * tuning.trust_step + done * 0.15)
	feel("mates", (grade - tuning.middle) * tuning.mates_step + counts.get("assist", 0))
	feel("fans", counts.get("goal", 0) * tuning.goal_worth + counts.get("assist", 0) * tuning.goal_worth * 0.4)
	last["points"] = whole
	_set_line()


func feel(who: String, by: float) -> void:
	# Rounded, so a saved career goes on exactly like the one it was saved from.
	set(who, snappedf(clampf(float(get(who)) + by, 0.0, 100.0), 0.01))


## The trust that each line but the last asks for.
func _asked() -> PackedInt32Array:
	return tuning.pair_trust if position == ProLines.Position.DEFENSE else tuning.line_trust


func _line_for(trust: float, slack: bool = false) -> int:
	var asked: PackedInt32Array = _asked()
	for i: int in asked.size():
		if trust >= asked[i] - (tuning.line_slack if slack and line <= i else 0):
			return i
	return asked.size()


func is_on_last_line() -> bool:
	return line == _asked().size()


## A good spot is kept until the trust has really gone.
func _set_line() -> void:
	var before: int = line
	line = _line_for(coach, true)
	if line < before:
		_tell("You're moving up", "The coach has you on the %s now. More ice, better linemates, no excuses." % line_words())
	elif line > before:
		_tell("Down a line", "The coach has you on the %s for now. Play well and you'll get your spot back." % line_words())


func line_words() -> String:
	return words_for(line)


func words_for(which: int) -> String:
	return ["first", "second", "third", "fourth"][which] + (" pair" if position == ProLines.Position.DEFENSE else " line")


func _tell(title: String, text: String, answers: Array = []) -> void:
	cards.append({"title": title, "text": text, "answers": answers})


## The average of his last games, or the middle before there are any.
func form() -> float:
	if grades.is_empty():
		return tuning.middle
	var sum: float = 0.0
	var some: Array[float] = grades.slice(-tuning.slump_games)
	for grade: float in some:
		sum += grade
	return sum / some.size()


func in_slump() -> bool:
	return grades.size() >= tuning.slump_games and form() < tuning.slump_grade


## Trouble, a story, or the end of the season.
func _what_now(won: bool) -> void:
	if season.next_game() == null:
		_close_season()
		return
	if not season.in_playoffs() and in_slump():
		if coach <= tuning.cut_trust:
			_move(true)
			return
		if _rng.randf() < tuning.trade_chance:
			_move(false)
			return
	if cards.is_empty() and _rng.randf() < tuning.story_chance:
		var moods: Array[String] = ["any", "won" if won else "lost"]
		if in_slump():
			moods.append("cold")
		elif grades.size() >= 3 and form() > tuning.middle + 10.0:
			moods.append("hot")
		if line == 0:
			moods.append("star")
		elif is_on_last_line():
			moods.append("benched")
		var fits: Array[Dictionary] = ProStories.fitting(moods, seen)
		var story: Dictionary = fits[_rng.randi_range(0, fits.size() - 1)]
		seen.append(story["id"])
		if seen.size() > ProStories.ALL.size() - 6:
			seen.pop_front()
		_tell(story["title"], story["text"], story["answers"])


## Traded, or cut and picked up by somebody who needs anybody.
func _move(cut: bool) -> void:
	var from: TeamData = League.club(club)
	var table: Array[Season.Line] = season.table()
	var to: int = club
	if cut:
		for i: int in range(table.size() - 1, -1, -1):
			if table[i].club != club:
				to = table[i].club
				break
		pay = roundi(tuning.least_pay)
		years_left = 1
	else:
		to = League.next(club, _rng.randi_range(1, League.size() - 1))
	_join(to, tuning.new_team_trust)
	season.club = to
	var kit: TeamData = League.club(to)
	if cut:
		_tell("You've been cut", "The %s have let you go. The %s, last time anyone looked at the bottom of the table, will take you for the least money allowed." % [from.nickname, kit.nickname])
	else:
		var price: String = ["a used zamboni", "a bag of pucks and a vending machine", "a draft pick and half a sandwich", "two goalies and a goat"][_rng.randi_range(0, 3)]
		_tell("You've been traded", "The %s are tired of waiting. You're off to the %s for %s. New team, clean slate." % [from.nickname, kit.nickname, price])
	if season.next_game() == null:
		_close_season()


func _join(to: int, trust: float) -> void:
	club = to
	grades.clear()
	coach = trust
	mates = tuning.start_mates
	line = _line_for(trust)


# ---- the draft ----

## The better the tryout, the earlier he goes, and the worst teams pick first.
func _draft(grade: float) -> void:
	var good: float = clampf(inverse_lerp(tuning.letters[-1], tuning.letters[0], grade), 0.0, 1.0)
	pick = 1 + roundi(pow(1.0 - good, 1.5) * (tuning.draft_picks - 1))
	var order: Array[int] = []
	for i: int in League.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return _strength(a) < _strength(b))
	points = roundi(good * tuning.top_pick_points)
	drafted = true
	years_left = tuning.rookie_years
	pay = roundi(tuning.least_pay * lerpf(1.0, 1.25, good))
	_join(order[(pick - 1) % order.size()], tuning.start_trust + good * tuning.top_pick_trust)
	season = Season.begin(club, length, _rng.randi())
	var kit: TeamData = League.club(club)
	_tell("Draft day", "Your tryout: %s. With pick number %d, the %s %s select... you. You shake a lot of hands, one of them twice." % [ProNight.letter(grade, tuning), pick, kit.city, kit.nickname])
	_tell("Your first contract", "%s a year for %d years. You start on the %s. The coach says you'll play more when you've earned it.%s" % [money(pay), years_left, line_words(),
		" You also get %d skill points to spend." % points if points > 0 else ""])


static func _strength(which: int) -> int:
	var kit: TeamData = League.club(which)
	return kit.offense() + kit.defense() + kit.goalie()


static func money(thousands: int) -> String:
	return "$%.1f million" % (thousands / 1000.0) if thousands >= 1000 else "$%d,000" % thousands


# ---- the end of a season ----

func _close_season() -> void:
	if closed:
		return
	closed = true
	season.sim_all()
	var played: int = totals.get("games", 0)
	history.append({"year": season.tuning.first_year + year, "club": club, "games": played, "goals": totals.get("goal", 0), "assists": totals.get("assist", 0),
		"grade": snappedf(float(totals.get("grade", 0)) / maxi(played, 1), 0.1), "cup": season.champion() == club})
	var best: TeamData = League.club(season.champion())
	_tell("You won it all!" if season.champion() == club else "The season is over",
		"%d games, %d goals, %d assists, and a %s from the coach for the season. %s" % [played, totals.get("goal", 0), totals.get("assist", 0), ProNight.letter(history.back()["grade"], tuning),
		"The cup is yours. Somebody has already filled it with soup." if season.champion() == club else "The %s took the cup." % best.nickname])
	years_left -= 1
	if years_left <= 0:
		_make_offers()


## His own team first, if the coach still wants him, and then whoever else calls.
func _make_offers() -> void:
	var answers: Array = []
	var asked: Array[int] = []
	if coach >= tuning.start_trust * 0.5:
		asked.append(club)
	while asked.size() < tuning.offers:
		var other: int = _rng.randi_range(0, League.size() - 1)
		if other not in asked and other != club:
			asked.append(other)
	for which: int in asked:
		var years: int = _rng.randi_range(1, tuning.most_years)
		var worth: int = worth_of(_rng.randf_range(0.85, 1.2))
		var trust: float = coach if which == club else clampf(tuning.new_team_trust + (form() - tuning.middle) * 1.2 + (overall() - 70) * 1.5, tuning.new_team_trust, 80.0)
		var kit: TeamData = League.club(which)
		answers.append(["%s%s: %s, %d year%s, %s" % ["Stay with the " if which == club else "", kit.nickname, money(worth), years, "" if years == 1 else "s", words_for(_line_for(trust))],
			"You sign with a pen that doesn't work, and then with one that does. You're one of the %s." % kit.nickname, {"sign": [which, years, worth, trust]}])
	_tell("Your contract is up", "The phone rings. %s" % ("Your own team wants you back, and they aren't alone." if club in asked else "Your own team isn't calling, but others are."), answers)


## What a team would pay him, in thousands. Fans sell jerseys, and a slump costs money.
func worth_of(luck: float = 1.0) -> int:
	var slump: float = clampf(1.0 + (form() - tuning.middle) * 0.015, 0.6, 1.4)
	var raw: float = tuning.least_pay * exp(tuning.pay_growth * (overall() - 64)) * (1.0 + tuning.pay_fans * fans) * slump * luck
	return maxi(roundi(raw / 50.0) * 50, roundi(tuning.least_pay))


## True once the old one is over and there is nothing left to answer.
func can_start_season() -> bool:
	return closed and cards.is_empty()


func start_season() -> void:
	if not can_start_season():
		return
	year += 1
	closed = false
	totals.clear()
	season = Season.begin(club, length, _rng.randi())
	season.year = year


# ---- cards ----

## Takes the first card away. Returns what came of the answer, or "" if there was nothing to say.
func answer(which: int) -> String:
	var card: Dictionary = cards.pop_front()
	var all: Array = card["answers"]
	if all.is_empty():
		return ""
	var picked: Array = all[clampi(which, 0, all.size() - 1)]
	var does: Dictionary = picked[2]
	for who: String in FEELINGS:
		if does.has(who):
			feel(who, does[who])
	points += int(does.get("points", 0))
	if does.has("sign"):
		var deal: Array = does["sign"]
		if int(deal[0]) != club:
			_join(int(deal[0]), float(deal[3]))
		years_left = int(deal[1])
		pay = int(deal[2])
	elif not closed:
		_set_line()
	return picked[1]


## "+6 fans, -2 coach"
static func effect_words(does: Dictionary) -> String:
	var said: PackedStringArray = []
	for who: String in FEELINGS:
		if does.has(who):
			said.append("%s %+d" % [{"coach": "Coach", "mates": "Teammates", "fans": "Fans"}[who], int(does[who])])
	if does.has("points"):
		said.append("Skill points %+d" % int(does["points"]))
	return "   ".join(said)


# ---- skills ----

func price_of(which: int) -> int:
	var cost: int = 0
	for i: int in tuning.price_from.size():
		if player.skills[which] >= tuning.price_from[i]:
			cost = tuning.price[i]
	return cost


func can_buy(which: int) -> bool:
	return player.skills[which] < Skills.MOST and points >= price_of(which)


func buy(which: int) -> void:
	if not can_buy(which):
		return
	points -= price_of(which)
	player.skills[which] += 1
	player.budget += 1


## How much his teammates listen when he shouts for the puck, for Shifts.
func pull() -> float:
	return lerpf(0.4, 1.6, mates / 100.0)


# ---- games he does not play himself ----

## The next game, worked out. Before the draft that is the tryout.
func sim_game() -> void:
	if not cards.is_empty() or closed:
		return
	var grade: float = clampf(_rng.randfn(tuning.middle + (overall() - (tuning.prospect_skill if not drafted else 72)) * tuning.sim_grade_skill, tuning.sim_grade_spread), 5.0, 99.0)
	if not drafted:
		last = {}
		_draft(grade)
		return
	var game: Season.Game = season.next_game()
	season.sim_to(game.day)
	var better: float = tuning.line_worth[line] * exp((overall() - 72) * tuning.skill_worth)
	var counts: Dictionary[String, int] = {}
	var ours: int = game.goals_of(club)
	counts["goal"] = mini(_draw(tuning.sim_goals[position] * better), ours)
	counts["assist"] = mini(_draw(tuning.sim_assists[position] * better), ours - counts["goal"])
	counts["shot"] = counts["goal"] + _draw(2.0 * better)
	counts["hit"] = _draw(1.5 * tuning.line_worth[line])
	counts["steal"] = _draw(1.0 * better)
	grade = snappedf(clampf(grade + counts["goal"] * 9.0 + counts["assist"] * 6.0 - 5.0, 0.0, 100.0), 0.1)
	_take_in(counts, grade, _worth(grade) * tuning.sim_share)
	var won: bool = game.winner() == club
	last = {"grade": grade, "points": last["points"], "goals": counts["goal"], "assists": counts["assist"], "won": won, "done": 0, "tasks": 0}
	_what_now(won)


## The tryout never had a score, only a grade. This makes one up for whoever wants to see it.
func tryout_game() -> Season.Game:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([tryout, player.name])
	var made := Season.Game.new()
	made.clubs = tryout
	made.score = Vector2i(dice.randi_range(1, 5), dice.randi_range(1, 5))
	if made.score.x == made.score.y:
		made.late = true
		made.score[dice.randi_range(0, 1)] += 1
	return made


## This many, or until something needs him.
func sim_games(count: int) -> void:
	for i: int in count:
		if not cards.is_empty() or closed:
			return
		sim_game()


func _draw(mean: float) -> int:
	var stop: float = exp(-mean)
	var count: int = 0
	var left: float = _rng.randf()
	while left > stop:
		count += 1
		left *= _rng.randf()
	return count


# ---- keeping it ----

func write(file: String = FILE, season_file: String = SEASON_FILE) -> void:
	if GameSettings.keep_file and file == FILE:
		return
	var kept := ConfigFile.new()
	kept.set_value("pro", "clubs", League.CLUBS)
	kept.set_value("pro", "player", player.to_save())
	kept.set_value("pro", "state", str(_rng.state))
	for part: StringName in KEPT:
		kept.set_value("pro", part, get(part))
	kept.save(file)
	if season != null:
		season.write(season_file)


## Your career, or null. One that no longer fits the league is dropped.
static func read(file: String = FILE, season_file: String = SEASON_FILE) -> ProCareer:
	var kept := ConfigFile.new()
	if kept.load(file) != OK:
		return null
	var clubs: Array = kept.get_value("pro", "clubs", []) as Array
	if clubs != Array(League.CLUBS):
		return null
	var made := ProCareer.new()
	var him: Dictionary = kept.get_value("pro", "player", {}) as Dictionary
	var skills: PackedInt32Array = him.get("skills", PackedInt32Array()) as PackedInt32Array
	if not Skills.good(skills, Skills.NAMES.size()):
		return null
	made.player.budget = 0
	for value: int in skills:
		made.player.budget += value
	made.player.name = GameSettings.clean_name(str(him.get("name", "")))
	made.player.number = clampi(int(him.get("number", 10)), 1, CreatedPlayer.TOP_NUMBER)
	made.player.left = bool(him.get("left", false))
	made.player.face = clampi(int(him.get("face", 0)), 0, PlayerRig.TONES.size() - 1)
	made.player.skills = skills.duplicate()
	made._rng.state = str(kept.get_value("pro", "state", "0")).to_int()
	for part: StringName in KEPT:
		if not kept.has_section_key("pro", part):
			return null
		var value: Variant = kept.get_value("pro", part)
		if value is Array and typeof(made.get(part)) == TYPE_ARRAY:
			(made.get(part) as Array).assign(value as Array)
		elif value is Dictionary and typeof(made.get(part)) == TYPE_DICTIONARY:
			(made.get(part) as Dictionary).assign(value as Dictionary)
		elif typeof(value) == typeof(made.get(part)):
			made.set(part, value)
		else:
			return null
	if made.size not in GameSettings.PLAYERS or made.position < 0 or made.position >= ProLines.WORDS.size() or made.line < 0 or made.line >= ProLines.lines_of(made.position) \
			or mini(mini(made.club, made.tryout.x), made.tryout.y) < 0 or maxi(maxi(made.club, made.tryout.x), made.tryout.y) >= League.size():
		return null
	if made.drafted:
		made.season = Season.read(season_file)
		if made.season == null:
			return null
		made.season.club = made.club
	return made
