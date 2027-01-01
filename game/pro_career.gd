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
## Came later, so a career from before goes on without them.
const NEWER: Array[StringName] = [&"wishes", &"injuries", &"trades", &"letter", &"out_games", &"sore_games", &"asked", &"asked_left", &"book", &"country", &"called"]

## How a career begins.
enum Way { DRAFT, WISHES, PICK }
## What is on his chest.
enum Letter { NONE, ASSISTANT, CAPTAIN }

const LETTERS: Array[String] = ["", "A", "C"]
## How many teams he may name, for the draft and when he asks for a trade.
const MOST_WISHES: int = 3


## What is chosen before the first game.
class Plan:
	extends RefCounted
	var way: Way = Way.DRAFT
	## The teams he would like, best first. The first is his with PICK.
	var wishes: Array[int] = []
	var style: int = 0
	## Where he is from, as League.CLUBS numbers them. -1 is nowhere in particular.
	var country: int = -1
	var injuries: bool = true
	## Whether a team may get rid of him without being asked.
	var trades: bool = true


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
## His games of this season, one page each: day, club, foe, home, us, them, late, series, goals,
## assists, shots, hits, plus and grade, "sim" if he did not play it himself, and "men" with
## everybody's goals and assists by (club, place on the roster) if he did.
var book: Array[Dictionary] = []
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
## Teams he would like to be drafted by.
var wishes: Array[int] = []
var injuries: bool = true
var trades: bool = true
var letter: int = Letter.NONE
## Games he still has to sit out, and games he plays although he should not.
var out_games: int = 0
var sore_games: int = 0
## The teams he asked to be traded to, and games until there is an answer.
var asked: Array[int] = []
var asked_left: int = 0
## What happened while he was out.
var missed_words: String = ""
## Where he is from, or -1.
var country: int = -1
## The tournament between two seasons that his country called him up for. Null when there is none.
var worlds: Season
## What the file has of it.
var called: Dictionary = {}
## The season or the tournament that his team has just won, until the next thing happens.
var won: Season
var _rng := RandomNumberGenerator.new()


static func begin(p_player: CreatedPlayer, p_position: int, p_size: int, p_length: int, seed_value: int, plan := Plan.new()) -> ProCareer:
	var made := ProCareer.new()
	made.player = p_player
	made.position = p_position
	made.size = p_size
	made.length = p_length
	made._rng.seed = seed_value
	var t: ProTuning = made.tuning
	made.player.budget = t.start_points
	made.player.skills = rookie_skills(p_position, plan.style, t)
	made.wishes = plan.wishes.duplicate()
	made.injuries = plan.injuries
	made.trades = plan.trades
	made.country = plan.country
	made.coach = t.start_trust
	made.mates = t.start_mates
	made.fans = t.start_fans
	made.tryout.x = made._rng.randi_range(0, League.SIZES[0] - 1)
	made.tryout.y = League.next(made.tryout.x, made._rng.randi_range(1, League.SIZES[0] - 1))
	if plan.way == Way.PICK:
		made._sign_with(plan.wishes[0])
	return made


## What he is good at before he has trained anything.
static func rookie_skills(p_position: int, style: int, t: ProTuning) -> PackedInt32Array:
	var all: PackedInt32Array = _spread(p_position, t.start_points)
	for i: int in all.size():
		all[i] += t.styles[style][i]
	return all


## No tryout and no draft: straight to the team he wants, at the bottom of it.
func _sign_with(which: int) -> void:
	_start_at(which, 0.0)
	var kit: TeamData = League.club(which)
	_tell("Welcome to the %s" % kit.nickname, "%s a year for %d years, with no tryout and no questions. You start on the %s. The coach says you'll play more when you've earned it." % [money(pay), years_left, line_words()])


## The first contract. good is how much they think of him, 0 to 1.
func _start_at(which: int, good: float) -> void:
	drafted = true
	years_left = tuning.rookie_years
	pay = roundi(tuning.least_pay * lerpf(1.0, 1.25, good))
	_join(which, tuning.start_trust + good * tuning.top_pick_trust)
	season = Season.begin(club, length, _rng.randi())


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


# ---- his country ----

func in_worlds() -> bool:
	return worlds != null


## What he plays in now, and for whom.
func now_in() -> Season:
	return worlds if in_worlds() else season


func team() -> int:
	return country if in_worlds() else club


## The season is over and nothing else is on.
func is_resting() -> bool:
	return closed and not in_worlds()


## A good season is noticed at home.
func _call_up() -> void:
	var played: int = totals.get("games", 0)
	if country < 0 or played < tuning.call_games or float(totals.get("grade", 0)) / played < tuning.call_grade:
		return
	var kit: TeamData = League.club(country)
	_tell("Your country calls", "Somebody at home watched you play. The %s want you for the World Cup of Hockey-ish: 8 countries, one game a round, and a very shiny cup." % kit.nickname,
		[["Pack the bags", "You pack three sticks and one sock.", {"worlds": true}], ["Stay home and rest", "You watch it on the couch with a bag of ice on everything.", {"fans": -2}]])


## Lost, or won it all: either way it is back to the club.
func _end_worlds() -> void:
	var cup: Season = worlds
	cup.sim_all()
	var kit: TeamData = League.club(country)
	var best: TeamData = League.club(cup.champion())
	if cup.champion() == country:
		won = cup
		feel("fans", tuning.call_fans)
		history.back()["worlds"] = "won"
		_tell("World champions!", "The %s are the best in the world, and you were there. The anthem plays. Everybody hums, because nobody knows the words." % kit.nickname)
	else:
		history.back()["worlds"] = cup.round_words(cup.own_series().round)
		_tell("Going home", "The %s are out. The %s won it. You swap jerseys with somebody and get the worse one." % [kit.nickname, best.nickname])
	worlds = null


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
		var man: int = worst_of(kit)
		kit.sign_up(man, _as_he_is())
		if which == club:
			kit.letters[man] = LETTERS[letter]


## Playing hurt, he is not what he was.
func _as_he_is() -> CreatedPlayer:
	if sore_games == 0:
		return player
	var him := CreatedPlayer.new()
	him.name = player.name
	him.number = player.number
	him.left = player.left
	him.face = player.face
	him.skills = player.skills.duplicate()
	for i: int in him.skills.size():
		him.skills[i] = maxi(him.skills[i] - tuning.sore_cost, Skills.LEAST)
	return him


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
		var game: Season.Game = now_in().next_game()
		var home: bool = game.clubs.x == team()
		made = League.Matchup.new(team(), game.other(team()), 0 if home else 1,
			Vector2i(League.Wear.HOME, League.Wear.AWAY) if home else Vector2i(League.Wear.AWAY, League.Wear.HOME))
	made.casting = func(kit: TeamData, side: int) -> void: cast(kit, made.clubs[side], side == 0)
	return made


## His team has just won it all.
func is_champion() -> bool:
	return won != null


## The final once more, for the cup.
func cup_matchup() -> League.Matchup:
	var made := League.Matchup.new(won.champion(), won.beaten())
	made.casting = func(kit: TeamData, side: int) -> void: cast(kit, made.clubs[side], side == 0)
	return made


## Under the photo with the cup.
func photo_words() -> PackedStringArray:
	var words: PackedStringArray = won.photo_words()
	if won.is_cup:
		words[1] = "World champions.  %s was there" % player.name.capitalize()
		return words
	var done: Dictionary = history.back()
	words[1] += ".  %s: %d goals, %d assists%s" % [player.name.capitalize(), done["goals"], done["assists"], ", MVP" if done.get("mvp", false) else ""]
	return words


## The lines of both teams, for Shifts.
func lines_for(game: League.Matchup) -> Array[Array]:
	var kit: TeamData = game.squad(0)
	var both: Array[Array] = []
	both.append(ProLines.draw_up(kit.all_skills(), kit.backs, size, place_on(kit), tuning.call_line if in_worlds() or not drafted else line, position))
	both.append(ProLines.draw_up(game.squad(1).all_skills(), game.squad(1).backs, size))
	return both


# ---- after a game ----

## He played it. His team's goals first. Men is what everybody did, as MatchStats counts it.
func finish_game(night: ProNight, score: Vector2i, late: bool, men: Dictionary[Vector2i, Dictionary] = {}) -> void:
	var grade: float = snappedf(night.grade(), 0.1)
	won = null
	if in_worlds():
		var match_up: Season.Game = worlds.next_game()
		worlds.play(score if match_up.clubs.x == country else Vector2i(score.y, score.x), late)
		worlds.sim_wait()
		_after_worlds(night.counts, grade, _worth(grade))
		last = _look_back(grade, night, score, last["points"])
		return
	if not drafted:
		last = _look_back(grade, night, score, 0)
		_draft(grade)
		_see_trainer(night)
		return
	var game: Season.Game = season.next_game()
	var home: bool = game.clubs.x == club
	season.play(score if home else Vector2i(score.y, score.x), late)
	# Through to the next round is not out.
	season.sim_wait()
	var gained: float = _worth(grade) + night.task_points() * _season_share()
	_take_in(night.counts, grade, gained, night.task_points())
	last = _look_back(grade, night, score, last.get("points", 0))
	_write_page(game, night.counts, grade)
	for who: Vector2i in men:
		var did := Vector2i(int(men[who].get("goal", 0)), int(men[who].get("assist", 0)))
		if who.y != MatchStats.GOALIE and who != Vector2i(0, night.man) and did != Vector2i.ZERO:
			(book.back()["men"] as Dictionary)[Vector2i(game.clubs[who.x if home else 1 - who.x], who.y)] = did
	if season.next_game() != null:
		_see_trainer(night)
	_what_now(score.x > score.y)


## A game for his country is not in the books of the season, but he learns as much from it.
func _after_worlds(counts: Dictionary[String, int], grade: float, gained: float) -> void:
	part_points += gained
	var whole: int = floori(part_points)
	part_points -= whole
	points += whole
	last["points"] = whole
	feel("fans", counts.get("goal", 0) * tuning.goal_worth + counts.get("assist", 0) * tuning.goal_worth * 0.4)
	if worlds.next_game() == null:
		_end_worlds()


func _write_page(game: Season.Game, counts: Dictionary[String, int], grade: float) -> void:
	book.append({"day": game.day, "club": club, "foe": game.other(club), "home": game.clubs.x == club, "us": game.goals_of(club), "them": game.goals_of(game.other(club)),
		"late": game.late, "series": game.series, "goals": counts.get("goal", 0), "assists": counts.get("assist", 0), "shots": counts.get("shot", 0),
		"hits": counts.get("hit", 0), "plus": counts.get("goal_for", 0) - counts.get("goal_against", 0), "grade": grade, "sim": false, "men": {}})


## What he did before the playoffs. A season that began before there was a book has all of
## its games in the totals.
func regular_totals() -> Dictionary[String, int]:
	var made: Dictionary[String, int] = {"games": totals.get("games", 0), "goal": totals.get("goal", 0), "assist": totals.get("assist", 0)}
	for page: Dictionary in book:
		if int(page["series"]) >= 0:
			made["games"] -= 1
			made["goal"] -= int(page["goals"])
			made["assist"] -= int(page["assists"])
	return made


## How bad is it? Only what happens in a game he plays himself can hurt him for longer.
func _see_trainer(night: ProNight) -> void:
	if not night.hurt or not injuries:
		return
	var all: Array[Array] = ProInjuries.KNOCKED_OUT if night.knocked_out else ProInjuries.HIT
	var which: Array = all[_rng.randi_range(0, all.size() - 1)]
	var most: int = tuning.knockout_games if night.knocked_out else tuning.injury_games
	var games: int = _rng.randi_range(1, most)
	var left: Array[Season.Game] = season.own_games().filter(func(game: Season.Game) -> bool: return not game.played())
	var back: Season.Game = left[games] if games < left.size() else null
	sore_games = 0
	out_games = games
	cards.push_front({"title": which[0], "text": which[1], "kind": "injury", "how": night.hurt_words, "games": games,
		"day": back.day if back != null else -1, "foe": back.other(club) if back != null else -1,
		"answers": [["Sim to my return", "", {"rest": games}], ["Play through it (skills down)", "The trainer tapes everything that moves, and two things that don't.", {"sore": games}]]})


## His team plays without him until he is fit again. A season that ends first heals everything.
func _sit_out() -> void:
	var before: Array[Season.Game] = season.own_games().filter(func(game: Season.Game) -> bool: return not game.played())
	while out_games > 0 and season.next_game() != null:
		season.sim_to(season.next_game().day)
		season.sim_wait()
		out_games -= 1
	out_games = 0
	var won: int = 0
	var played: int = 0
	for game: Season.Game in before:
		if game.played():
			played += 1
			won += int(game.winner() == club)
	missed_words = "You missed %d game%s. The %s won %d and lost %d without you." % [played, "" if played == 1 else "s", League.club(club).nickname, won, played - won]
	if season.next_game() == null:
		_close_season()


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
	sore_games = maxi(sore_games - 1, 0)
	_set_line()
	_set_letter()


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


## A letter is earned by good grades for long enough while the room likes him, and a slump costs it.
func _set_letter() -> void:
	var nickname: String = League.club(club).nickname
	if letter != Letter.NONE and in_slump():
		_tell("They took your letter", "The coach asks for the %s back. Somebody has to unpick the stitches, and it's you." % LETTERS[letter])
		letter = Letter.NONE
		feel("mates", -tuning.letter_loss)
		return
	if mates < tuning.letter_mates or in_slump():
		return
	if letter < Letter.CAPTAIN and _has_led(length):
		letter = Letter.CAPTAIN
		_tell("You're the captain", "The %s sew a C on your sweater. You now talk to the referees, and they still don't listen." % nickname)
	elif letter == Letter.NONE and _has_led(ceili(length * 0.5)):
		letter = Letter.ASSISTANT
		_tell("Assistant captain", "The %s sew an A on your sweater. It stands for \"almost\"." % nickname)


func _has_led(games: int) -> bool:
	if grades.size() < games:
		return false
	var sum: float = 0.0
	for grade: float in grades.slice(-games):
		sum += grade
	return sum / games >= tuning.letter_grade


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
	if _hear_back():
		return
	if trades and not season.in_playoffs() and in_slump():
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
		to = League.next(club, _rng.randi_range(1, League.SIZES[0] - 1))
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


# ---- asking for a trade ----

func can_ask() -> bool:
	return drafted and not closed and asked.is_empty() and not season.in_playoffs() and out_games == 0


## The coach and the fans hear about it the same day.
func ask_for_trade(teams: Array[int]) -> void:
	if not can_ask() or teams.is_empty():
		return
	asked = teams.duplicate()
	asked_left = _rng.randi_range(tuning.ask_least, tuning.ask_most)
	feel("coach", -tuning.ask_coach)
	feel("fans", -tuning.ask_fans)
	_set_line()


## How likely one of them says yes: how he plays, how good he is and how many he named.
func ask_chance_of(teams: int) -> float:
	return clampf(tuning.ask_chance + (form() - tuning.middle) * tuning.ask_form + (overall() - 70) * tuning.ask_skill + (teams - 1) * tuning.ask_more, 0.05, 0.95)


## True if he is on his way to another team.
func _hear_back() -> bool:
	if asked.is_empty():
		return false
	asked_left -= 1
	if asked_left > 0 and not season.in_playoffs():
		return false
	var teams: Array[int] = asked.duplicate()
	asked.clear()
	asked_left = 0
	if season.in_playoffs() or _rng.randf() >= ask_chance_of(teams.size()):
		_tell("No trade", "Your agent called everybody on your list. One laughed, one hung up, and one thought it was the pizza." if not season.in_playoffs()
			else "The playoffs are here and nobody trades any more. You're staying, so you may as well win it.")
		return false
	var from: TeamData = League.club(club)
	var to: int = teams[_rng.randi_range(0, teams.size() - 1)]
	_join(to, _trust_at_new_team())
	season.club = to
	_tell("You got your trade", "The %s said yes. You're off, and the %s get a used zamboni and your parking spot." % [League.club(to).nickname, from.nickname])
	if season.next_game() == null:
		_close_season()
	return true


func _trust_at_new_team() -> float:
	return clampf(tuning.new_team_trust + (form() - tuning.middle) * 1.2 + (overall() - 70) * 1.5, tuning.new_team_trust, 80.0)


func _join(to: int, trust: float) -> void:
	if to != club:
		letter = Letter.NONE
		asked.clear()
		asked_left = 0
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
	for i: int in League.teams_of(League.Group.AHA):
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return _strength(a) < _strength(b))
	points = roundi(good * tuning.top_pick_points)
	if not wishes.is_empty() and _rng.randf() < lerpf(tuning.wish_least, tuning.wish_most, good):
		# One of his teams wants him too, and takes him the next time it is up.
		var wanted: int = wishes[0]
		for which: int in wishes:
			if posmod(order.find(which) - (pick - 1), order.size()) < posmod(order.find(wanted) - (pick - 1), order.size()):
				wanted = which
		pick += posmod(order.find(wanted) - (pick - 1), order.size())
	_start_at(order[(pick - 1) % order.size()], good)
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
	if season.champion() == club:
		won = season
	var played: int = totals.get("games", 0)
	var race: ScoringRace = ScoringRace.of(self)
	var mvp: bool = race.is_his()
	history.append({"mvp": mvp, "shots": totals.get("shot", 0), "hits": totals.get("hit", 0), "plus": totals.get("goal_for", 0) - totals.get("goal_against", 0), "year": season.tuning.first_year + year, "club": club, "games": played, "goals": totals.get("goal", 0), "assists": totals.get("assist", 0),
		"grade": snappedf(float(totals.get("grade", 0)) / maxi(played, 1), 0.1), "cup": season.champion() == club})
	var best: TeamData = League.club(season.champion())
	var first: ScoringRace.Row = race.rows[0]
	if mvp:
		_tell("You're the MVP", "%d points in the regular season, more than anybody else. They give you a trophy, a car you can't drive on ice, and a very long handshake." % first.points())
	_tell("You won it all!" if season.champion() == club else "The season is over",
		"%d games, %d goals, %d assists, and a %s from the coach for the season. %s%s" % [played, totals.get("goal", 0), totals.get("assist", 0), ProNight.letter(history.back()["grade"], tuning),
		"The cup is yours. Somebody has already filled it with soup." if season.champion() == club else "The %s took the cup." % best.nickname,
		"" if mvp else " %s of the %s is the MVP with %d points." % [first.name.capitalize(), League.club(first.club).nickname, first.points()]])
	out_games = 0
	sore_games = 0
	asked.clear()
	asked_left = 0
	years_left -= 1
	if years_left <= 0:
		_make_offers()
	_call_up()


## His own team first, if the coach still wants him, and then whoever else calls.
func _make_offers() -> void:
	var answers: Array = []
	var asked: Array[int] = []
	if coach >= tuning.start_trust * 0.5:
		asked.append(club)
	while asked.size() < tuning.offers:
		var other: int = _rng.randi_range(0, League.SIZES[0] - 1)
		if other not in asked and other != club:
			asked.append(other)
	for which: int in asked:
		var years: int = _rng.randi_range(1, tuning.most_years)
		var worth: int = worth_of(_rng.randf_range(0.85, 1.2))
		var trust: float = coach if which == club else _trust_at_new_team()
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
	return is_resting() and cards.is_empty()


func start_season() -> void:
	if not can_start_season():
		return
	year += 1
	closed = false
	won = null
	totals.clear()
	book.clear()
	season = Season.begin(club, length, _rng.randi())
	season.year = year


# ---- cards ----

## Takes the first card away. Returns what came of the answer, or "" if there was nothing to say.
func answer(which: int) -> String:
	won = null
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
	if does.has("worlds"):
		worlds = Season.begin_cup(country, League.teams_of(League.Group.INTERNATIONAL), 1, _rng.randi())
		worlds.year = year
	if does.has("rest"):
		_sit_out()
		return missed_words
	if does.has("sore"):
		sore_games = int(does["sore"])
		out_games = 0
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
	if not cards.is_empty() or is_resting():
		return
	won = null
	var able: int = overall_of(_as_he_is().skills, position)
	var grade: float = clampf(_rng.randfn(tuning.middle + (able - (tuning.prospect_skill if not drafted else 72)) * tuning.sim_grade_skill, tuning.sim_grade_spread), 5.0, 99.0)
	if not drafted:
		last = {}
		_draft(grade)
		return
	var game: Season.Game = now_in().next_game()
	var ours_is: int = team()
	now_in().sim_day()
	now_in().sim_wait()
	var better: float = tuning.line_worth[line] * exp((able - 72) * tuning.skill_worth)
	var counts: Dictionary[String, int] = {}
	var ours: int = game.goals_of(ours_is)
	counts["goal"] = mini(_draw(tuning.sim_goals[position] * better), ours)
	counts["assist"] = mini(_draw(tuning.sim_assists[position] * better), ours - counts["goal"])
	counts["shot"] = counts["goal"] + _draw(2.0 * better)
	counts["hit"] = _draw(1.5 * tuning.line_worth[line])
	counts["steal"] = _draw(1.0 * better)
	# He was out there for his own goals, and for his share of all the others.
	var share: float = tuning.sim_on_ice * tuning.line_worth[line]
	var mine: int = counts["goal"] + counts["assist"]
	counts["goal_for"] = mine + _some_of(ours - mine, share)
	counts["goal_against"] = _some_of(game.goals_of(game.other(ours_is)), share)
	grade = snappedf(clampf(grade + counts["goal"] * 9.0 + counts["assist"] * 6.0 - 5.0, 0.0, 100.0), 0.1)
	var on_top: bool = game.winner() == ours_is
	var away: bool = in_worlds()
	if away:
		_after_worlds(counts, grade, _worth(grade) * tuning.sim_share)
	else:
		_take_in(counts, grade, _worth(grade) * tuning.sim_share)
	last = {"grade": grade, "points": last["points"], "goals": counts["goal"], "assists": counts["assist"], "won": on_top, "done": 0, "tasks": 0}
	if away:
		return
	_write_page(game, counts, grade)
	book.back()["sim"] = true
	_what_now(on_top)


## How many of these came about while something was going on this much of the time.
func _some_of(count: int, share: float) -> int:
	var some: int = 0
	for i: int in count:
		some += int(_rng.randf() < share)
	return some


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
		if not cards.is_empty() or is_resting():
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
	called = worlds.to_save() if in_worlds() else {}
	for part: StringName in KEPT + NEWER:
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
	if not League.knows(clubs):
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
	for part: StringName in KEPT + NEWER:
		if not kept.has_section_key("pro", part):
			if part in NEWER:
				continue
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
			or mini(mini(made.club, made.tryout.x), made.tryout.y) < 0 or maxi(maxi(made.club, made.tryout.x), made.tryout.y) >= League.SIZES[0]:
		return null
	if made.letter < 0 or made.letter >= LETTERS.size() or (made.wishes + made.asked).any(func(which: int) -> bool: return which < 0 or which >= League.SIZES[0]):
		return null
	if made.country >= 0 and (made.country >= League.size() or League.group_of(made.country) != League.Group.INTERNATIONAL):
		made.country = -1
	if made.country >= 0 and not made.called.is_empty():
		made.worlds = Season.from_save(made.called)
		if made.worlds != null and (made.worlds.club != made.country or made.worlds.next_game() == null):
			made.worlds = null
	if made.drafted:
		made.season = Season.read(season_file)
		if made.season == null:
			return null
		made.season.club = made.club
	return made
