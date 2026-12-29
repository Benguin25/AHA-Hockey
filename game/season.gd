class_name Season
extends RefCounted
## One season for one team: who plays when, every result, the table and the playoffs.
## Everybody plays on the same days. No nodes in here, so it can be tested by itself.

const FILE := "user://season.cfg"
const NOBODY: int = -1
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


class Series:
	extends RefCounted
	var round: int = 0
	## The better team first: where each finished in the table, from 0, and who it is.
	var seeds := Vector2i.ZERO
	var clubs := Vector2i.ZERO
	var wins := Vector2i.ZERO


var tuning: SeasonTuning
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


func _init(p_tuning: SeasonTuning = null) -> void:
	tuning = p_tuning if p_tuning != null else load("res://tuning/season.tres") as SeasonTuning
	var sums := Vector2.ZERO
	for i: int in League.size():
		var kit: TeamData = League.club(i)
		_attack.append(float(kit.offense()))
		_shut.append(lerpf(kit.defense(), kit.goalie(), tuning.goalie_share))
		sums += Vector2(_attack[i], _shut[i])
	for i: int in League.size():
		_attack[i] -= sums.x / League.size()
		_shut[i] -= sums.y / League.size()


static func begin(p_club: int, p_length: int, seed_value: int, p_tuning: SeasonTuning = null) -> Season:
	var made := Season.new(p_tuning)
	made.club = p_club
	made.length = p_length
	made._rng.seed = seed_value
	made._draw_up()
	return made


# ---- the calendar ----

## Everybody meets everybody in turn, in a new order every time round.
func _draw_up() -> void:
	var day: int = 0
	var at_home: Array[int] = []
	at_home.resize(League.size())
	var order: Array[int] = []
	for i: int in League.size():
		order.append(i)
	var rounds: int = League.size() - 1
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
	return ["%s %s, champions" % [League.club(champion()).city, League.club(champion()).nickname], "Season %d-%02d" % [tuning.first_year + year, (tuning.first_year + year + 1) % 100]]


# ---- playing ----

## Your next game was played for real. Home score first. Everybody else plays that day too.
func play(score: Vector2i, late: bool) -> void:
	var game: Game = next_game()
	if game == null or score.x == score.y:
		return
	game.score = score
	game.late = late
	_finish_day(game.day)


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
	var lines: Array[Line] = table()
	if which == 0:
		for seat: int in _bracket(tuning.playoff_teams):
			meets.append(Vector2i(seat, tuning.playoff_teams - 1 - seat))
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
		fight.clubs = Vector2i(lines[seeds.x].club, lines[seeds.y].club)
		series.append(fight)
		_next_in(series.size() - 1, day)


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
	return maxi(fight.wins.x, fight.wins.y) >= tuning.series_wins


func _seed_of_winner(fight: Series) -> int:
	return fight.seeds.x if fight.wins.x > fight.wins.y else fight.seeds.y


## Who took a series, or -1 while it goes on.
func _winner_of(fight: Series) -> int:
	if not _is_won(fight):
		return NOBODY
	return fight.clubs.x if fight.wins.x > fight.wins.y else fight.clubs.y


func rounds() -> int:
	return roundi(log(tuning.playoff_teams) / log(2.0))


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
	for i: int in League.size():
		lines.append(Line.new())
		lines[i].club = i
	for game: Game in games:
		if game.series >= 0 or not game.played():
			continue
		for side: int in 2:
			var line: Line = lines[game.clubs[side]]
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
	if GameSettings.keep_file and file in [FILE, ProCareer.SEASON_FILE]:
		return
	var kept := ConfigFile.new()
	kept.set_value("season", "clubs", League.CLUBS)
	kept.set_value("season", "club", club)
	kept.set_value("season", "length", length)
	kept.set_value("season", "year", year)
	# As text: a config file rounds nothing, but this is safe whatever its size.
	kept.set_value("season", "state", str(_rng.state))
	var flat: PackedInt32Array = []
	for game: Game in games:
		flat.append_array([game.day, game.clubs.x, game.clubs.y, game.score.x, game.score.y, int(game.late), game.series])
	kept.set_value("season", "games", flat)
	flat = []
	for fight: Series in series:
		flat.append_array([fight.round, fight.seeds.x, fight.seeds.y, fight.clubs.x, fight.clubs.y, fight.wins.x, fight.wins.y])
	kept.set_value("season", "series", flat)
	kept.save(file)


## The season you were in, or null. One that no longer fits the league is dropped.
static func read(file: String = FILE) -> Season:
	var kept := ConfigFile.new()
	if kept.load(file) != OK:
		return null
	var clubs: Array = kept.get_value("season", "clubs", []) as Array
	var flat: PackedInt32Array = kept.get_value("season", "games", PackedInt32Array()) as PackedInt32Array
	var fights: PackedInt32Array = kept.get_value("season", "series", PackedInt32Array()) as PackedInt32Array
	if clubs != Array(League.CLUBS) or flat.is_empty() or flat.size() % 7 != 0 or fights.size() % 7 != 0:
		return null
	var made := Season.new()
	made.club = clampi(int(kept.get_value("season", "club", 0)), 0, League.size() - 1)
	made.length = int(kept.get_value("season", "length", 0))
	made.year = int(kept.get_value("season", "year", 0))
	made._rng.state = str(kept.get_value("season", "state", "0")).to_int()
	for i: int in range(0, fights.size(), 7):
		var fight := Series.new()
		fight.round = fights[i]
		fight.seeds = Vector2i(fights[i + 1], fights[i + 2])
		fight.clubs = Vector2i(fights[i + 3], fights[i + 4])
		fight.wins = Vector2i(fights[i + 5], fights[i + 6])
		if not _is_pair(fight.clubs):
			return null
		made.series.append(fight)
	for i: int in range(0, flat.size(), 7):
		var clubs_of := Vector2i(flat[i + 1], flat[i + 2])
		if not _is_pair(clubs_of) or flat[i + 6] >= made.series.size():
			return null
		made._add_game(flat[i], clubs_of, flat[i + 6])
		made.games.back().score = Vector2i(flat[i + 3], flat[i + 4])
		made.games.back().late = flat[i + 5] == 1
	return made


static func _is_pair(clubs: Vector2i) -> bool:
	return clubs.x != clubs.y and mini(clubs.x, clubs.y) >= 0 and maxi(clubs.x, clubs.y) < League.size()
