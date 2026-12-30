class_name Night
extends RefCounted
## A tournament or a season with friends. The host has the real one, and everybody else sees a copy.
## Either all are on one team, or each has his own. Then whoever meets the computer plays that game
## at his own PC, all at the same time, and friends who meet each other play it online.

## Who may be picked in a tournament.
enum Field { COUNTRIES, CLUBS, MIXED }

const CUP_FILE := "user://cup_online.cfg"
const SEASON_FILE := "user://season_online.cfg"
const NOBODY: int = -1
## More names than places, because some of them are not here tonight.
const MOST_MEN: int = 12
## A long season is about 40 KB.
const MOST_BYTES: int = 400000


class Man:
	extends RefCounted
	## Where he sits in the lobby, or NOBODY while he is not here.
	var place: int = NOBODY
	var name: String = ""
	## His team, or NOBODY: he came in when it was too late, and watches.
	var club: int = NOBODY
	## He is playing against the computer right now.
	var away: bool = false


## Null while everybody picks a team.
var season: Season
var own: bool = false
var is_cup: bool = true
var field: Field = Field.COUNTRIES
var many: int = 8
var needed: int = 2
## The host is always the first.
var men: Array[Man] = []
## What was played today, by the number of the game in the season: home, away, and 1 if it was late.
var results: Dictionary[int, Vector3i] = {}
## The host's sliders, so everybody plays the same game.
var picks: Array[int] = []
## It is kept in a file, to go on another evening. Only the host's real one.
var kept: bool = false


static func teams_in(which: Field) -> Array[int]:
	if which == Field.MIXED:
		return League.teams_of(League.Group.AHA) + League.teams_of(League.Group.INTERNATIONAL)
	return League.teams_of(League.Group.AHA if which == Field.CLUBS else League.Group.INTERNATIONAL)


func man_at(place: int) -> Man:
	for man: Man in men:
		if man.place == place:
			return man
	return null


func here() -> Array[Man]:
	return men.filter(func(man: Man) -> bool: return man.place != NOBODY)


# ---- who plays for whom ----

## Somebody is here. Under the same name he gets his old team back.
func meet(place: int, name: String, likes: int) -> void:
	var man: Man = man_at(place)
	if man != null:
		man.name = name
		return
	for old: Man in men:
		if old.place == NOBODY and old.name == name:
			man = old
	if man == null:
		man = Man.new()
		man.name = name
		if not own:
			man.club = season.club if season != null else likes
		elif season == null:
			man.club = likes if _is_free(likes) else _any_free()
		men.append(man)
	man.place = place
	man.away = false
	if season == null and own and man.club != NOBODY and not _is_free(man.club, man):
		man.club = _any_free()


func lose(place: int) -> void:
	var man: Man = man_at(place)
	if man == null:
		return
	man.place = NOBODY
	man.away = false
	if season == null or man.club == NOBODY or men.size() >= MOST_MEN:
		men.erase(man)
	_end_day()


func _is_free(club: int, but: Man = null) -> bool:
	return club in teams_in(field) and not men.any(func(man: Man) -> bool: return man != but and man.club == club)


func _any_free() -> int:
	for club: int in teams_in(field):
		if _is_free(club):
			return club
	return NOBODY


## True if he can have it.
func choose(place: int, club: int) -> bool:
	var man: Man = man_at(place)
	if man == null or season != null or not own or not _is_free(club, man):
		return false
	man.club = club
	return true


## The next team nobody has, this way.
func next_free(place: int, way: int) -> int:
	var man: Man = man_at(place)
	var all: Array[int] = teams_in(field)
	var at: int = all.find(man.club)
	for i: int in all.size():
		at = posmod(at + way, all.size())
		if _is_free(all[at], man):
			return all[at]
	return man.club


## The first free one of the other league, if both are in it.
func other_league(place: int) -> int:
	var man: Man = man_at(place)
	if field != Field.MIXED:
		return man.club
	var there: League.Group = League.Group.INTERNATIONAL if League.group_of(man.club) == League.Group.AHA else League.Group.AHA
	for club: int in League.teams_of(there):
		if _is_free(club, man):
			return club
	return man.club


## Everybody has a team, so the others are drawn from a hat.
func draw(seed_value: int) -> void:
	var sure: Array[int] = []
	for man: Man in men:
		if man.club != NOBODY and man.club not in sure:
			sure.append(man.club)
	season = Season.begin_cup(men[0].club, Season.draw_field(sure, teams_in(field), many, seed_value), needed, seed_value)


# ---- who plays when ----

## The day everybody is at. Less than any other while the teams are picked.
func day() -> int:
	return season.next_day() if season != null else -2


func club_of(place: int) -> int:
	if season == null:
		return NOBODY
	if not own:
		return season.club
	var man: Man = man_at(place)
	return man.club if man != null else NOBODY


## The number of this team's game today, or NOBODY.
func game_of(club: int) -> int:
	if season == null or club == NOBODY:
		return NOBODY
	var today: int = day()
	if today < 0:
		return NOBODY
	for i: int in season.games.size():
		if season.games[i].day == today and season.games[i].has(club):
			return i
	return NOBODY


## Who of us is in this game.
func players_of(game: int) -> Array[Man]:
	var clubs: Vector2i = season.games[game].clubs
	return here().filter(func(man: Man) -> bool: return not own or man.club != NOBODY and (man.club == clubs.x or man.club == clubs.y))


## On one team everybody plays together. With your own team only a friend on the other side makes it an online game.
func is_online(game: int) -> bool:
	return not own or players_of(game).size() > 1


## Today's games that one of us still has to play.
func to_play() -> Array[int]:
	var found: Array[int] = []
	if season == null:
		return found
	var today: int = day()
	for i: int in season.games.size():
		var game: Season.Game = season.games[i]
		if today >= 0 and game.day == today and not results.has(i):
			if game.has(season.club) if not own else not players_of(i).is_empty():
				found.append(i)
	return found


## Those of them that are played online, and so by the host.
func online_games() -> Array[int]:
	return to_play().filter(is_online)


## One of today's games is over. True if it counts.
func record(game: int, score: Vector2i, late: bool) -> bool:
	if game not in to_play() or score.x == score.y or mini(score.x, score.y) < 0:
		return false
	results[game] = Vector3i(score.x, score.y, int(late))
	for man: Man in players_of(game):
		man.away = false
	_end_day()
	return true


## A friend says how his own game against the computer ended.
func hear_score(place: int, game: int, score: Vector2i, late: bool) -> bool:
	if season == null or not own or game != game_of(club_of(place)) or is_online(game):
		return false
	return record(game, score, late)


## Once all of ours are played, so is everybody else's day.
func _end_day() -> void:
	if season == null or results.is_empty() or not to_play().is_empty():
		return
	season.play_day(results)
	results.clear()


# ---- keeping it ----

func file() -> String:
	return CUP_FILE if is_cup else SEASON_FILE


func keep(at: String = "") -> void:
	if season == null or at == "" and (GameSettings.keep_file or not kept):
		return
	var into := ConfigFile.new()
	var all: Dictionary = season.to_save()
	for part: String in all:
		into.set_value("season", part, all[part])
	into.set_value("night", "own", own)
	into.set_value("night", "names", PackedStringArray(men.map(func(man: Man) -> String: return man.name)))
	into.set_value("night", "clubs", PackedInt32Array(men.map(func(man: Man) -> int: return man.club)))
	into.save(at if at != "" else file())


## The last one that was not finished, or null. Only the host is here yet.
static func read_file(at: String) -> Night:
	var kept := ConfigFile.new()
	if kept.load(at) != OK or not kept.has_section("season"):
		return null
	var all: Dictionary = {}
	for part: String in kept.get_section_keys("season"):
		all[part] = kept.get_value("season", part)
	var made := Night.new()
	made.season = Season.from_save(all)
	var names: Variant = kept.get_value("night", "names", null)
	var clubs: Variant = kept.get_value("night", "clubs", null)
	if made.season == null or not names is PackedStringArray or not clubs is PackedInt32Array or names.size() != clubs.size() or names.is_empty() or names.size() > MOST_MEN:
		return null
	made.own = kept.get_value("night", "own", false) == true
	made.is_cup = made.season.is_cup
	for i: int in names.size():
		var man := Man.new()
		man.name = GameSettings.clean_name(names[i])
		man.club = clubs[i] if clubs[i] in made.season.teams else NOBODY
		made.men.append(man)
	made.men[0].place = 0
	return made


# ---- telling the others ----

func write(p: Packet) -> void:
	for value: int in [int(season != null), int(own), int(is_cup), field, many, needed, picks.size()] + picks:
		p.put_u8(value)
	p.put_u8(men.size())
	for man: Man in men:
		p.put_i8(man.place)
		p.put_i8(man.club)
		p.put_u8(int(man.away))
		Person.write_name(p, man.name)
	p.put_u8(results.size())
	for game: int in results:
		p.put_u16(game)
		for value: int in [results[game].x, results[game].y, results[game].z]:
			p.put_u8(value)
	if season == null:
		return
	var plain: PackedByteArray = var_to_bytes(season.to_save())
	var small: PackedByteArray = plain.compress(FileAccess.COMPRESSION_DEFLATE)
	p.put_u32(plain.size())
	# So nobody unpacks a broken one.
	p.put_u32(hash(small) ^ plain.size())
	p.put_u32(small.size())
	p.bytes.append_array(small)


## Null if it makes no sense.
static func read(p: Packet) -> Night:
	var made := Night.new()
	var going: bool = p.get_u8() == 1
	made.own = p.get_u8() == 1
	made.is_cup = p.get_u8() == 1
	var raw_field: int = p.get_u8()
	made.many = p.get_u8()
	made.needed = p.get_u8()
	if raw_field >= Field.size() or p.get_u8() != GameSettings.new().picks.size():
		return null
	made.field = raw_field as Field
	for i: int in GameSettings.new().picks.size():
		made.picks.append(p.get_u8())
	var count: int = p.get_u8()
	if p.bad or count > MOST_MEN + Link.MOST_PEOPLE or made.picks.max() > RuleSlider.MOST:
		return null
	for i: int in count:
		var man := Man.new()
		man.place = p.get_i8()
		man.club = p.get_i8()
		man.away = p.get_u8() == 1
		man.name = Person.read_name(p)
		if p.bad or man.club < NOBODY or man.club >= League.size() or man.place < NOBODY or man.place >= Link.MOST_PEOPLE:
			return null
		made.men.append(man)
	var played: int = p.get_u8()
	for i: int in played:
		var game: int = p.get_u16()
		var home: int = p.get_u8()
		var away: int = p.get_u8()
		made.results[game] = Vector3i(home, away, p.get_u8())
	if p.bad:
		return null
	if not going:
		return made
	var plain: int = p.get_u32()
	var print_of: int = p.get_u32()
	var small: PackedByteArray = p.get_rest(p.get_u32())
	if p.bad or plain <= 0 or plain > MOST_BYTES or hash(small) ^ plain != print_of:
		return null
	var whole: PackedByteArray = small.decompress(plain, FileAccess.COMPRESSION_DEFLATE)
	var all: Variant = bytes_to_var(whole) if whole.size() == plain else null
	if not all is Dictionary:
		return null
	made.season = Season.from_save(all as Dictionary)
	return made if made.season != null else null
