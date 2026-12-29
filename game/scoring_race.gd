class_name ScoringRace
extends RefCounted
## Who leads the league in points. Nothing of it is kept: every game tells the same story
## each time it is asked (SimStory), and what the pro did is in his own book.
## Only the regular season counts.


class Row:
	extends RefCounted
	var club: int = 0
	## His place on the roster, or HIM.
	var man: int = 0
	var name: String = ""
	var goals: int = 0
	var assists: int = 0
	var games: int = 0

	func points() -> int:
		return goals + assists

	func is_him() -> bool:
		return man == HIM


## The pro, whatever team he was on at the time.
const HIM: int = -1

## Best first.
var rows: Array[Row] = []
var _men: Dictionary[Vector2i, Row] = {}
var _played: Dictionary[int, int] = {}


static func of(pro: ProCareer) -> ScoringRace:
	var race := ScoringRace.new()
	var season: Season = pro.season
	var clubs: Array[TeamData] = []
	for i: int in League.size():
		clubs.append(League.club(i))
	var book: Dictionary[Vector2i, Dictionary] = {}
	for page: Dictionary in pro.book:
		book[Vector2i(int(page["day"]), int(page["club"]))] = page
	for game: Season.Game in season.games:
		if game.series >= 0 or not game.played():
			continue
		var page: Dictionary = {}
		var side: int = -1
		for i: int in 2:
			race._played[game.clubs[i]] = race._played.get(game.clubs[i], 0) + 1
			var found: Dictionary = book.get(Vector2i(game.day, game.clubs[i]), {})
			if not found.is_empty():
				page = found
				side = i
		if not page.is_empty() and not (page.get("men", {}) as Dictionary).is_empty():
			# He was there, so everybody knows who scored.
			var men: Dictionary = page["men"]
			for who: Vector2i in men:
				var did: Vector2i = men[who]
				race._add(clubs, who.x, who.y, did.x, did.y)
			continue
		var kits: Array[TeamData] = [clubs[game.clubs.x], clubs[game.clubs.y]]
		var his: SimStory.Pro = null
		if side >= 0:
			his = SimStory.Pro.new()
			his.side = side
			his.man = pro.worst_of(kits[side])
			his.goals = int(page["goals"])
			his.assists = int(page["assists"])
		for it: SimStory.Moment in SimStory.of(game, season.year, kits, his).moments:
			if it.kind != SimStory.Kind.GOAL:
				continue
			for i: int in it.men.size():
				if his == null or it.side != side or it.men[i] != his.man:
					race._add(clubs, game.clubs[it.side], it.men[i], int(i == 0), int(i > 0))
	var him := Row.new()
	him.club = pro.club
	him.man = HIM
	him.name = pro.player.name
	var regular: Dictionary = pro.regular_totals()
	him.goals = regular["goal"]
	him.assists = regular["assist"]
	him.games = regular["games"]
	race.rows.assign(race._men.values())
	for row: Row in race.rows:
		row.games = race._played.get(row.club, 0)
	race.rows.append(him)
	race.rows.sort_custom(_is_ahead)
	return race


func _add(clubs: Array[TeamData], club: int, man: int, goals: int, assists: int) -> void:
	var key := Vector2i(club, man)
	if not _men.has(key):
		var made := Row.new()
		made.club = club
		made.man = man
		made.name = clubs[club].player_names[man]
		_men[key] = made
	_men[key].goals += goals
	_men[key].assists += assists


## With the same points he comes first, then whoever scored more.
static func _is_ahead(a: Row, b: Row) -> bool:
	if a.points() != b.points():
		return a.points() > b.points()
	if a.is_him() != b.is_him():
		return a.is_him()
	if a.goals != b.goals:
		return a.goals > b.goals
	return Vector2i(a.club, a.man) < Vector2i(b.club, b.man)


## Where he stands, from 0.
func place_of_him() -> int:
	for i: int in rows.size():
		if rows[i].is_him():
			return i
	return -1


## The most points in the league. Nobody wins it without any.
func is_his() -> bool:
	return rows[0].is_him() and rows[0].points() > 0
