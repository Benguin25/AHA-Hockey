class_name Season
extends RefCounted
## One season for one team: who plays when, every result, the table and the playoffs.
## Everybody plays on the same days. No nodes in here, so it can be tested by itself.

const FILE := "user://season.cfg"
## The tournament you are in is kept beside the season.
const CUP_FILE := "user://cup.cfg"
const NOBODY: int = -1
## Best of seven is the longest series.
const MOST_NEEDED: int = 4
const DAY_SECONDS: int = 86400
const MONTHS: Array[String] = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const WEEKDAYS: Array[String] = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]


class Game:
	extends RefCounted
	## Days after the season opener.
	var day: int = 0
	## Home team first, as League.CLUBS numbers them.
	var clubs := Vector2i.ZERO
	## Same order. Not played yet if either is -1.
	var score := Vector2i(-1, -1)
	## Decided in overtime or a shootout.
	var late: bool = false
	## Which playoff series it belongs to, or -1.
	var series: int = -1

	func played() -> bool:
		return score.x >= 0

	func has(club: int) -> bool:
		return clubs.x == club or clubs.y == club

	func other(club: int) -> int:
		return clubs.y if clubs.x == club else clubs.x

	func winner() -> int:
		return clubs.x if score.x > score.y else clubs.y

	func goals_of(club: int) -> int:
		return score.x if clubs.x == club else score.y


## One line of the table.
class Line:
	extends RefCounted
	var club: int = 0
	var wins: int = 0
	var losses: int = 0
	var late_losses: int = 0
	var points: int = 0
	var scored: int = 0
	var let_in: int = 0

	func games() -> int:
		return wins + losses + late_losses

	func record() -> String:
		return "%d-%d-%d" % [wins, losses, late_losses]


## How a season is set up.
class Plan:
	extends RefCounted
	var league: League.Group = League.Group.AHA
	var teams_in: int = 16
	var needed: int = 2


class Series:
	extends RefCounted
	var round: int = 0
	## The better team first: where each finished in the table, from 0, and who it is.
	var seeds := Vector2i.ZERO
	var clubs := Vector2i.ZERO
	var wins := Vector2i.ZERO


var tuning: SeasonTuning
## Who is in it. In a cup in the order of the bracket's seeds, best first.
var teams: Array[int] = League.teams_of(League.Group.AHA)
## How many of them make the playoffs, and the wins that take a series.
var teams_in: int = 0
var needed: int = 0
## Only the playoffs, from the first day.
var is_cup: bool = false
## Your team.
var club: int = 0
## Games each team plays before the playoffs.
var length: int = 0
## Seasons since the first one, for the date.
var year: int = 0
var games: Array[Game] = []
## Round by round, in the order they meet again.
var series: Array[Series] = []
var _rng := RandomNumberGenerator.new()
## What each team scores and keeps out, against the average team.
var _attack: Array[float] = []
var _shut: Array[float] = []
## The same for everybody, worked out once.
static var _known: Array[Vector2] = []
static var _known_share: float = -1.0


func _init(p_tuning: SeasonTuning = null) -> void:
	tuning = p_tuning if p_tuning != null else load("res://tuning/season.tres") as SeasonTuning
	teams_in = tuning.playoff_teams
	needed = tuning.series_wins
	if _known.is_empty() or _known_share != tuning.goalie_share:
		_rate_everybody()
	for worth: Vector2 in _known:
		_attack.append(worth.x)
		_shut.append(worth.y)


## It takes a moment, and friends get a whole new season after every game.
func _rate_everybody() -> void:
	var sums := Vector2.ZERO
	_known.clear()
	_known_share = tuning.goalie_share
	for i: int in League.size():
		var kit: TeamData = League.club(i)
		_known.append(Vector2(kit.offense(), lerpf(kit.defense(), kit.goalie(), tuning.goalie_share)))
		# The average is that of the clubs, also in a cup with countries in it.
		if League.group_of(i) == League.Group.AHA:
			sums += _known[i]
	for i: int in League.size():
		_known[i] -= sums / League.SIZES[League.Group.AHA]


static func begin(p_club: int, p_length: int, seed_value: int, p_tuning: SeasonTuning = null, plan: Plan = null) -> Season:
	var made := Season.new(p_tuning)
	if plan != null:
		made.teams = League.teams_of(plan.league)
		made.teams_in = mini(plan.teams_in, made.teams.size())
		made.needed = plan.needed
	made.club = p_club
	made.length = p_length
	made._rng.seed = seed_value
	made._draw_up()
	return made


## A tournament: straight into the bracket. The best teams meet last.
static func begin_cup(p_club: int, entrants: Array[int], p_needed: int, seed_value: int) -> Season:
	var made := Season.new()
	made.club = p_club
	made.is_cup = true
	made.teams = entrants.duplicate()
	made.teams.sort_custom(func(a: int, b: int) -> bool:
		var by: float = made._worth(a) - made._worth(b)
		return by > 0.0 if by != 0.0 else a < b)
	made.teams_in = entrants.size()
	made.needed = p_needed
	made._rng.seed = seed_value
	made._open_round(0, 0)
	return made


## Who fills a bracket of this size: the teams already sure of a place, and a draw from these.
static func draw_field(sure: Array[int], from: Array[int], many: int, seed_value: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var field: Array[int] = []
	for which: int in sure:
		if which not in field:
			field.append(which)
	var hat: Array[int] = from.filter(func(which: int) -> bool: return which not in field)
	while field.size() < many and not hat.is_empty():
		field.append(hat.pop_at(rng.randi_range(0, hat.size() - 1)))
	return field


func _worth(which: int) -> float:
	return _attack[which] + _shut[which]


# ---- the calendar ----

## Everybody meets everybody in turn, in a new order every time round.
func _draw_up() -> void:
	var day: int = 0
	var at_home: Array[int] = []
	at_home.resize(League.size())
	var order: Array[int] = teams.duplicate()
	var rounds: int = teams.size() - 1
	for n: int in length:
		if n % rounds == 0:
			_shuffle(order)
		for clubs: Vector2i in _pairs(order, n % rounds):
			# Whoever has been at home least is at home.
			var lean: int = at_home[clubs.x] - at_home[clubs.y]
			if lean > 0 or lean == 0 and _rng.randf() < 0.5:
				clubs = Vector2i(clubs.y, clubs.x)
			at_home[clubs.x] += 1
			at_home[clubs.y] -= 1
			_add_game(day, clubs)
		day += tuning.gaps[n % tuning.gaps.size()]


func _shuffle(order: Array[int]) -> void:
	for i: int in range(order.size() - 1, 0, -1):
		var k: int = _rng.randi_range(0, i)
		var kept: int = order[i]
		order[i] = order[k]
		order[k] = kept


## The first stands still while the others move round the table one seat a turn.
static func _pairs(order: Array[int], turn: int) -> Array[Vector2i]:
	var others: int = order.size() - 1
	var seats: Array[int] = [order[0]]
	for i: int in others:
		seats.append(order[1 + (i + turn) % others])
	var made: Array[Vector2i] = []
	for i: int in seats.size() / 2:
		made.append(Vector2i(seats[i], seats[seats.size() - 1 - i]))
	return made


func _add_game(day: int, clubs: Vector2i, which: int = -1) -> void:
	var game := Game.new()
	game.day = day
	game.clubs = clubs
	game.series = which
	games.append(game)


func date_of(day: int) -> Dictionary:
	var first: int = Time.get_unix_time_from_datetime_dict({"year": tuning.first_year + year, "month": tuning.first_month, "day": tuning.first_day})
	return Time.get_date_dict_from_unix_time(first + day * DAY_SECONDS)


## "Tue, Oct 6"
func date_words(day: int) -> String:
	var date: Dictionary = date_of(day)
	return "%s, %s %d" % [WEEKDAYS[int(date["weekday"])], MONTHS[int(date["month"]) - 1].left(3), int(date["day"])]


# ---- what is next ----

func in_playoffs() -> bool:
	return not series.is_empty()


## Your games in order, the playoffs included.
func own_games() -> Array[Game]:
	return games.filter(func(game: Game) -> bool: return game.has(club))


## Your next game, or null if you are out or it is all over.
func next_game() -> Game:
	for game: Game in games:
		if not game.played() and game.has(club):
			return game
	return null


## You won your series, and others are still going: your next game is not drawn up yet.
func is_waiting() -> bool:
	return next_game() == null and not is_over() and in_playoffs() and own_series() != null and _winner_of(own_series()) == club


## The others finish, until you have a game again.
func sim_wait() -> void:
	while is_waiting():
		sim_day()


## The next day anybody plays, or -1 when it is all over.
func next_day() -> int:
	for game: Game in games:
		if not game.played():
			return game.day
	return -1


func is_over() -> bool:
	return next_day() < 0


## Who won it all, or -1.
func champion() -> int:
	return _winner_of(series.back()) if is_over() and in_playoffs() else NOBODY


## Whoever lost the final.
func beaten() -> int:
	var final: Series = series.back()
	return final.clubs.y if final.clubs.x == champion() else final.clubs.x


## Under the photo with the cup.
func photo_words() -> PackedStringArray:
	return ["%s %s, champions" % [League.club(champion()).city, League.club(champion()).nickname], "Tournament" if is_cup else "Season %d-%02d" % [tuning.first_year + year, (tuning.first_year + year + 1) % 100]]


# ---- playing ----

## Your next game was played for real. Home score first. Everybody else plays that day too.
func play(score: Vector2i, late: bool) -> void:
	var game: Game = next_game()
	if game == null or score.x == score.y:
		return
	game.score = score
	game.late = late
	_finish_day(game.day)


## Several games of the next day were played for real, by their number in games: home, away, and
## 1 if it was late.
func play_day(results: Dictionary[int, Vector3i]) -> void:
	var day: int = next_day()
	for i: int in results:
		if i < games.size() and games[i].day == day and not games[i].played() and results[i].x != results[i].y:
			games[i].score = Vector2i(results[i].x, results[i].y)
			games[i].late = results[i].z == 1
	if day >= 0:
		_finish_day(day)


## Works out the next day, your game included.
func sim_day() -> void:
	if not is_over():
		_finish_day(next_day())


## Works out every day up to this one and the day itself.
func sim_to(day: int) -> void:
	while not is_over() and next_day() <= day:
		sim_day()


## This many days with games.
func sim_games(count: int) -> void:
	for i: int in count:
		sim_day()


func sim_round() -> void:
	var now: int = series.size()
	while not is_over() and series.size() == now:
		sim_day()


func sim_all() -> void:
	while not is_over():
		sim_day()


func _finish_day(day: int) -> void:
	for game: Game in games:
		if game.day == day and not game.played():
			_work_out(game)
		if game.day == day and game.series >= 0:
			var fight: Series = series[game.series]
			if game.winner() == fight.clubs.x:
				fight.wins.x += 1
			else:
				fight.wins.y += 1
	if next_day() < 0:
		_go_on(day)


func _work_out(game: Game) -> void:
	var home: int = _count_goals((_attack[game.clubs.x] - _shut[game.clubs.y]), tuning.home_edge)
	var away: int = _count_goals((_attack[game.clubs.y] - _shut[game.clubs.x]), 1.0 / tuning.home_edge)
	game.late = home == away
	if game.late:
		var better: float = _attack[game.clubs.x] + _shut[game.clubs.x] - _attack[game.clubs.y] - _shut[game.clubs.y]
		var chance: float = 1.0 / (1.0 + exp(-better * tuning.rating_worth))
		if _rng.randf() < chance:
			home += 1
		else:
			away += 1
	game.score = Vector2i(home, away)


## Goals come one by one at any moment, so their number is a Poisson draw.
func _count_goals(better: float, edge: float) -> int:
	var stop: float = exp(-tuning.goals * edge * exp(better * tuning.rating_worth))
	var count: int = 0
	var left: float = _rng.randf()
	while left > stop:
		count += 1
		left *= _rng.randf()
	return count


# ---- the playoffs ----

## Nothing is left on the calendar: the next games of the series still going, or a new round.
func _go_on(day: int) -> void:
	if not in_playoffs():
		_open_round(0, day + tuning.playoff_rest)
		return
	var last: int = series.back().round
	var going: bool = false
	for i: int in series.size():
		var fight: Series = series[i]
		if fight.round == last and not _is_won(fight):
			going = true
			_next_in(i, day + tuning.gaps[0])
	if not going and _in_round(last).size() > 1:
		_open_round(last + 1, day + tuning.playoff_rest)


func _open_round(which: int, day: int) -> void:
	var meets: Array[Vector2i] = []
	var order: Array[int] = seeding()
	if which == 0:
		for seat: int in _bracket(teams_in):
			meets.append(Vector2i(seat, teams_in - 1 - seat))
	else:
		var before: Array[Series] = _in_round(which - 1)
		for i: int in range(0, before.size(), 2):
			var one: int = _seed_of_winner(before[i])
			var two: int = _seed_of_winner(before[i + 1])
			meets.append(Vector2i(mini(one, two), maxi(one, two)))
	for seeds: Vector2i in meets:
		var fight := Series.new()
		fight.round = which
		fight.seeds = seeds
		fight.clubs = Vector2i(order[seeds.x], order[seeds.y])
		series.append(fight)
		_next_in(series.size() - 1, day)


## Everybody, best first: as the bracket numbers them.
func seeding() -> Array[int]:
	if is_cup:
		return teams
	var order: Array[int] = []
	for line: Line in table():
		order.append(line.club)
	return order


## The better seeds in an order that keeps the first two apart until the final.
static func _bracket(teams: int) -> Array[int]:
	var order: Array[int] = [0]
	while order.size() * 2 < teams:
		var wide: Array[int] = []
		for seat: int in order:
			wide.append(seat)
			wide.append(order.size() * 2 - 1 - seat)
		order = wide
	return order


## The better team is at home in the first game, and then every other one.
func _next_in(which: int, day: int) -> void:
	var fight: Series = series[which]
	var clubs: Vector2i = fight.clubs
	if (fight.wins.x + fight.wins.y) % 2 == 1:
		clubs = Vector2i(clubs.y, clubs.x)
	_add_game(day, clubs, which)


func _in_round(which: int) -> Array[Series]:
	return series.filter(func(fight: Series) -> bool: return fight.round == which)


func _is_won(fight: Series) -> bool:
	return maxi(fight.wins.x, fight.wins.y) >= needed


func _seed_of_winner(fight: Series) -> int:
	return fight.seeds.x if fight.wins.x > fight.wins.y else fight.seeds.y


## Who took a series, or -1 while it goes on.
func _winner_of(fight: Series) -> int:
	if not _is_won(fight):
		return NOBODY
	return fight.clubs.x if fight.wins.x > fight.wins.y else fight.clubs.y


func rounds() -> int:
	return roundi(log(teams_in) / log(2.0))


func round_words(which: int) -> String:
	match rounds() - which:
		1:
			return "Final"
		2:
			return "Semifinals"
		3:
			return "Quarterfinals"
	return "Round %d" % (which + 1)


## The series you are in now, or the last one you were in. Null if you never were.
func own_series() -> Series:
	for i: int in range(series.size() - 1, -1, -1):
		if series[i].clubs.x == club or series[i].clubs.y == club:
			return series[i]
	return null


# ---- the table ----

## Best first. Playoff games do not count.
func table() -> Array[Line]:
	var lines: Array[Line] = []
	var at: Dictionary[int, Line] = {}
	for which: int in teams:
		lines.append(Line.new())
		lines.back().club = which
		at[which] = lines.back()
	for game: Game in games:
		if game.series >= 0 or not game.played():
			continue
		for side: int in 2:
			var line: Line = at[game.clubs[side]]
			line.scored += game.score[side]
			line.let_in += game.score[1 - side]
			if game.score[side] > game.score[1 - side]:
				line.wins += 1
				line.points += tuning.win_points
			elif game.late:
				line.late_losses += 1
				line.points += tuning.late_loss_points
			else:
				line.losses += 1
	lines.sort_custom(_is_better)
	return lines


static func _is_better(a: Line, b: Line) -> bool:
	if a.points != b.points:
		return a.points > b.points
	if a.wins != b.wins:
		return a.wins > b.wins
	if a.scored - a.let_in != b.scored - b.let_in:
		return a.scored - a.let_in > b.scored - b.let_in
	if a.scored != b.scored:
		return a.scored > b.scored
	return a.club < b.club


## Where a team stands, from 0.
static func place_of(which: int, lines: Array[Line]) -> int:
	for i: int in lines.size():
		if lines[i].club == which:
			return i
	return -1


# ---- keeping it ----

func write(file: String = FILE) -> void:
	if GameSettings.keep_file and file in [FILE, CUP_FILE, ProCareer.SEASON_FILE]:
		return
	var kept := ConfigFile.new()
	var all: Dictionary = to_save()
	for part: String in all:
		kept.set_value("season", part, all[part])
	kept.save(file)


## Everything about it in plain values, for the file and for friends.
func to_save() -> Dictionary:
	var flat: PackedInt32Array = []
	for game: Game in games:
		flat.append_array([game.day, game.clubs.x, game.clubs.y, game.score.x, game.score.y, int(game.late), game.series])
	var fights: PackedInt32Array = []
	for fight: Series in series:
		fights.append_array([fight.round, fight.seeds.x, fight.seeds.y, fight.clubs.x, fight.clubs.y, fight.wins.x, fight.wins.y])
	# The state as text: a config file rounds nothing, but this is safe whatever its size.
	return {"clubs": League.CLUBS, "club": club, "length": length, "year": year, "state": str(_rng.state), "teams": PackedInt32Array(teams),
		"teams_in": teams_in, "needed": needed, "cup": is_cup, "games": flat, "series": fights}


## The season you were in, or null. One that no longer fits the league is dropped.
static func read(file: String = FILE) -> Season:
	var kept := ConfigFile.new()
	if kept.load(file) != OK or not kept.has_section("season"):
		return null
	var all: Dictionary = {}
	for part: String in kept.get_section_keys("season"):
		all[part] = kept.get_value("season", part)
	return from_save(all)


static func _whole(all: Dictionary, part: String, usual: int) -> int:
	return int(all[part]) if all.get(part) is int else usual


static func _wholes(all: Dictionary, part: String) -> PackedInt32Array:
	return all[part] as PackedInt32Array if all.get(part) is PackedInt32Array else PackedInt32Array()


## Null if it makes no sense. A friend may have sent it, so nothing in it is trusted.
static func from_save(all: Dictionary) -> Season:
	var flat: PackedInt32Array = _wholes(all, "games")
	var fights: PackedInt32Array = _wholes(all, "series")
	if not all.get("clubs") is Array or not League.knows(all["clubs"] as Array) or flat.is_empty() or flat.size() % 7 != 0 or fights.size() % 7 != 0:
		return null
	var made := Season.new()
	# Seasons from before the countries say nothing about who is in.
	if all.has("teams"):
		made.teams.assign(Array(_wholes(all, "teams")))
	made.teams_in = _whole(all, "teams_in", made.teams_in)
	made.needed = _whole(all, "needed", made.needed)
	made.is_cup = all.get("cup") is bool and all["cup"]
	var known: Dictionary[int, bool] = {}
	for which: int in made.teams:
		if which < 0 or which >= League.size() or known.has(which):
			return null
		known[which] = true
	if made.teams_in < 2 or made.teams_in > made.teams.size() or not is_power_of_2(made.teams_in) or made.needed < 1 or made.needed > MOST_NEEDED:
		return null
	made.club = _whole(all, "club", 0)
	if not known.has(made.club):
		made.club = made.teams[0]
	made.length = _whole(all, "length", 0)
	made.year = _whole(all, "year", 0)
	made._rng.state = str(all.get("state", "0")).to_int()
	for i: int in range(0, fights.size(), 7):
		var fight := Series.new()
		fight.round = fights[i]
		fight.seeds = Vector2i(fights[i + 1], fights[i + 2])
		fight.clubs = Vector2i(fights[i + 3], fights[i + 4])
		fight.wins = Vector2i(fights[i + 5], fights[i + 6])
		if not made._is_pair(fight.clubs) or fight.round < 0 or fight.round >= made.rounds() or mini(fight.seeds.x, fight.seeds.y) < 0 \
				or maxi(fight.seeds.x, fight.seeds.y) >= made.teams_in:
			return null
		made.series.append(fight)
	for i: int in range(0, flat.size(), 7):
		var clubs_of := Vector2i(flat[i + 1], flat[i + 2])
		if not made._is_pair(clubs_of) or flat[i + 6] >= made.series.size():
			return null
		made._add_game(flat[i], clubs_of, flat[i + 6])
		made.games.back().score = Vector2i(flat[i + 3], flat[i + 4])
		made.games.back().late = flat[i + 5] == 1
	return made


static func is_power_of_2(what: int) -> bool:
	return what > 0 and what & (what - 1) == 0


func _is_pair(clubs: Vector2i) -> bool:
	return clubs.x != clubs.y and clubs.x in teams and clubs.y in teams
