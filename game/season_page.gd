class_name SeasonPage
extends Control
## Your season on one screen: the next game to play or skip on the left, and the
## calendar, the table or the playoffs on the right.

signal clicked
signal play_pressed
signal rules_pressed
signal new_pressed
signal back_pressed
signal cup_won
## Something was worked out, so the season should be kept.
signal moved_on
## One of SoundBoard's sounds, for the show of a skipped game.
signal heard(sound: String, loudness: float)

enum View { CALENDAR, TABLE, PLAYOFFS }
## How far to skip in the playoffs, where nobody knows how many games are left.
enum Skip { GAME, ROUND, ALL }

const VIEWS: Array[String] = ["Calendar", "Table", "Playoffs"]
const LEFT: float = 67.0
const CARD: float = 660.0
const RIGHT: float = 790.0
const WIDE: float = 1063.0
const TOP: float = 296.0
const DAYS: int = 7
const WEEKS: int = 6
const DAY_WIDE: float = WIDE / DAYS
const DAY_TALL: float = 98.0
const DAYS_TOP: float = TOP + 72.0
const LINE: float = 41.0
const SERIES_TALL: float = 78.0
const MOST_ROWS: int = 16
const GREY := Color(0.16, 0.19, 0.24, 0.92)
const FAINT := Color(1, 1, 1, 0.05)

var season: Season
var view: View = View.CALENDAR
## How many of your games to skip, or one of Skip in the playoffs.
var count: int = 1
var _photo: TextureRect
var _stage: Control
## Everything that is drawn again whenever something changes.
var _sheet: Control
var _play: Button
var _sim: Button
var _less: Button
var _more: Button
var _views: Array[Button] = []
var _months: Array[Button] = []
var _days: Array[Button] = []
var _back: Button
var _rules: Button
var _new: Button
var _ring: ButtonRing
var _show: SimShow
var _cup_due: bool = false
## Which month the calendar shows, counted in months from year 0.
var _month: int = 0
## The bracket was opened by itself once, when the playoffs started.
var _seen_playoffs: bool = false


func build() -> void:
	UiKit.cover(self, Color8(11, 14, 21))
	_photo = UiKit.backdrop(self)
	UiKit.cover(self, Color(UiKit.NIGHT, 0.82)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage = UiKit.stage(self)
	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The logos are drawn small here.
	_sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stage.add_child(_sheet)
	_ring = ButtonRing.new(_stage)
	_play = _button("Play", 80, Rect2(LEFT, 640, CARD, 112), Color.WHITE, UiKit.INK, 0, _press_play)
	_less = _button("\u2039", 60, Rect2(LEFT, 784, 80, 76), GREY, Color.WHITE, 40, func() -> void: _turn(-1))
	_more = _button("\u203a", 60, Rect2(LEFT + 380, 784, 80, 76), GREY, Color.WHITE, 40, func() -> void: _turn(1))
	_less.accessibility_name = "Fewer games"
	_more.accessibility_name = "More games"
	_sim = _button("Sim", 50, Rect2(LEFT + 480, 784, 180, 76), GREY, Color.WHITE, 40, _skip_games)
	for i: int in VIEWS.size():
		_views.append(_button(VIEWS[i], 40, Rect2(RIGHT + i * 216, 212, 200, 62), GREY, Color.WHITE, 40, _show_view.bind(i as View)))
	for i: int in 2:
		_months.append(_button("\u2039" if i == 0 else "\u203a", 50, Rect2(RIGHT + WIDE - 150 + i * 80, 212, 70, 62), GREY, Color.WHITE, 40,
			func() -> void:
				_month += -1 if i == 0 else 1
				refresh()))
		_months[i].accessibility_name = "Month before" if i == 0 else "Next month"
	for i: int in DAYS * WEEKS:
		var day: Button = UiKit.clear_button(_stage, "Day", Rect2(RIGHT + (i % DAYS) * DAY_WIDE + 3, DAYS_TOP + i / DAYS * DAY_TALL + 3, DAY_WIDE - 6, DAY_TALL - 6))
		day.pressed.connect(func() -> void:
			clicked.emit()
			_pick_day(_day_in(i)))
		_ring.add(day)
		_days.append(day)
	_back = _button("Back", 41, Rect2(LEFT, 975, 180, 67), GREY, Color.WHITE, 40, back_pressed.emit)
	_rules = _button("Match settings", 41, Rect2(LEFT + 200, 975, 290, 67), GREY, Color.WHITE, 40, rules_pressed.emit)
	_new = _button("New season", 41, Rect2(LEFT + 510, 975, 300, 67), GREY, Color.WHITE, 40, new_pressed.emit)
	_show = SimShow.new()
	add_child(_show)
	_show.build()
	_show.finished.connect(_after_show)
	_show.heard.connect(func(sound: String, loudness: float) -> void: heard.emit(sound, loudness))


func _button(words: String, letters: int, box: Rect2, colour: Color, ink: Color, corner: int, press: Callable) -> Button:
	var made: Button = UiKit.pill(_stage, words, letters, box, colour, ink, corner)
	made.pressed.connect(func() -> void:
		clicked.emit()
		press.call())
	_ring.add(made, corner)
	return made


func _press_play() -> void:
	play_pressed.emit()


func open(p_season: Season) -> void:
	if p_season != season:
		view = View.CALENDAR
		_seen_playoffs = false
	season = p_season
	if season.is_cup:
		view = View.PLAYOFFS
	_new.text = "New tournament" if season.is_cup else "New season"
	_photo.texture = load(TeamSelect.rink_picture(season.club)) as Texture2D
	_look_ahead()
	refresh()
	_ring.open(_first())


func close() -> void:
	_show.shut()
	_photo.texture = null


## What Enter should do first.
func _first() -> Button:
	return _play if _play.visible else _sim if _sim.visible else _new


## After games were played: the calendar and the playoffs follow, and the count starts over.
func _look_ahead() -> void:
	count = Skip.GAME if season.in_playoffs() else 1
	if season.in_playoffs() and not _seen_playoffs:
		view = View.PLAYOFFS
		_seen_playoffs = true
	var next: Season.Game = season.next_game()
	var date: Dictionary = season.date_of(next.day if next != null else season.own_games().back().day)
	_month = int(date["year"]) * 12 + int(date["month"]) - 1


## The shoulder buttons, or Q and E.
func change(way: int) -> void:
	if _show.visible or season.is_cup:
		return
	view = posmod(view + way, VIEWS.size() if season.in_playoffs() else VIEWS.size() - 1) as View
	UiKit.tick()
	refresh()


func _show_view(which: View) -> void:
	view = which
	refresh()


## Your games of the regular season that are still to come.
func _left_to_play() -> Array[Season.Game]:
	return season.own_games().filter(func(game: Season.Game) -> bool: return not game.played())


func _turn(way: int) -> void:
	if season.in_playoffs():
		count = posmod(count + way, Skip.size())
	else:
		count = posmod(count - 1 + way, _left_to_play().size()) + 1
		_follow_count()
	refresh()


## The calendar turns to the day the skipping stops on.
func _follow_count() -> void:
	var date: Dictionary = season.date_of(_left_to_play()[count - 1].day)
	_month = int(date["year"]) * 12 + int(date["month"]) - 1


func _pick_day(day: int) -> void:
	var before: int = 0
	for game: Season.Game in _left_to_play():
		before += int(game.day <= day)
	if before > 0 and not season.in_playoffs():
		count = before
		refresh()


func _skip_games() -> void:
	var before: Array[Season.Game] = season.own_games().filter(func(game: Season.Game) -> bool: return game.played())
	if season.in_playoffs():
		match count:
			Skip.GAME:
				season.sim_day()
				# Through to the next round is not out.
				season.sim_wait()
			Skip.ROUND:
				season.sim_round()
			_:
				season.sim_all()
	else:
		season.sim_to(_left_to_play()[count - 1].day)
	_cup_due = season.champion() == season.club
	# Kept first, so nothing is lost if he quits during the show.
	moved_on.emit()
	_look_ahead()
	refresh()
	var skipped: Array[Season.Game] = season.own_games().filter(func(game: Season.Game) -> bool: return game.played() and game not in before)
	if not skipped.is_empty():
		_show.open(season, skipped, season.club)


# ---- drawing ----

func refresh() -> void:
	for child: Node in _sheet.get_children():
		child.queue_free()
	var lines: Array[Season.Line] = season.table()
	var over: bool = season.is_over()
	_play.visible = season.next_game() != null
	for button: Button in [_sim, _less, _more]:
		button.visible = not over
	for i: int in _views.size():
		_views[i].visible = not season.is_cup and (i != View.PLAYOFFS or season.in_playoffs())
		UiKit.tint(_views[i], Color.WHITE if i == view else GREY, UiKit.INK if i == view else Color.WHITE, 40)
	for i: int in 2:
		var edge: Dictionary = season.date_of(0 if i == 0 else season.games.back().day)
		_months[i].visible = view == View.CALENDAR and _month != int(edge["year"]) * 12 + int(edge["month"]) - 1
	_draw_team(lines)
	_draw_next(lines)
	for day: Button in _days:
		day.visible = false
	match view:
		View.CALENDAR:
			_draw_calendar()
		View.TABLE:
			_draw_table()
		View.PLAYOFFS:
			_draw_playoffs()
	_lead()
	_ring.refresh(_first())


## The card on the left and the page on the right are beside each other, whatever the rows are.
func _lead() -> void:
	var page: Array[Button] = [_views[view]]
	for button: Button in [_play, _more, _sim]:
		_ring.lead(button, Vector2i.RIGHT, page)
	_ring.lead(_views[0], Vector2i.LEFT, [_play, _sim])
	for day: Button in _days:
		_ring.lead(day, Vector2i.LEFT, [_play, _sim])


func _say(words: String, letters: int, box: Rect2, colour := Color.WHITE, face: String = UiKit.BOLD, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return UiKit.placed(_sheet, words, letters, box, colour, face, align)


static func _order(place: int) -> String:
	var last: int = place % 10
	return "%d%s" % [place, "th" if place / 10 % 10 == 1 or last == 0 or last > 3 else ["st", "nd", "rd"][last - 1]]


## Nobody has a place before the first game.
static func _place_words(line: Season.Line, place: int) -> String:
	return _order(place + 1) if line.games() > 0 else "-"


func _draw_team(lines: Array[Season.Line]) -> void:
	var kit: TeamData = League.club(season.club)
	UiKit.picture(_sheet, kit.crest, Rect2(LEFT, 36, 140, 140))
	_say(kit.city, 40, Rect2(235, 38, 700, 46), UiKit.SOFT)
	_say(kit.nickname, 100, Rect2(235, 76, 800, 104), Color.WHITE, UiKit.HEAVY)
	var place: int = Season.place_of(season.club, lines)
	var own: Season.Line = lines[place]
	var tells: Array[Array] = [["Record", own.record()], ["Points", str(own.points)], ["Place", _place_words(own, place)]]
	if season.is_cup:
		var won: int = season.own_games().filter(func(game: Season.Game) -> bool: return game.played() and game.winner() == season.club).size()
		var played: int = season.own_games().filter(func(game: Season.Game) -> bool: return game.played()).size()
		tells = [["Record", "%d-%d" % [won, played - won]], ["Seed", str(season.teams.find(season.club) + 1)], ["Each round", series_words(season.needed)]]
	for i: int in tells.size():
		var x: float = 1100.0 + i * 260
		_say(tells[i][1], 84 if tells[i][1].length() < 8 else 60, Rect2(x, 34, 250, 90), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_CENTER)
		_say(tells[i][0], 36, Rect2(x, 126, 250, 44), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_CENTER)


static func series_words(needed: int) -> String:
	return "1 game" if needed == 1 else "Best of %d" % (needed * 2 - 1)


func _draw_next(lines: Array[Season.Line]) -> void:
	UiKit.plate(_sheet, Rect2(LEFT, 212, CARD, 400), Color(1, 1, 1, 0.07), 0.0)
	var next: Season.Game = season.next_game()
	var middle := HORIZONTAL_ALIGNMENT_CENTER
	if season.is_over():
		var best: int = season.champion()
		UiKit.picture(_sheet, League.club(best).crest, Rect2(LEFT + CARD * 0.5 - 120, 232, 240, 240))
		_say("You won it all!" if best == season.club else "The %s win it all" % League.club(best).nickname, 62, Rect2(LEFT, 480, CARD, 76), Color.WHITE, UiKit.HEAVY, middle)
		_say(_how_you_did(lines), 36, Rect2(LEFT, 552, CARD, 46), UiKit.SOFT, UiKit.BOLD, middle)
		return
	if next == null:
		_say("You are out", 90, Rect2(LEFT, 330, CARD, 100), Color.WHITE, UiKit.HEAVY, middle)
		_say(_how_you_did(lines), 40, Rect2(LEFT, 440, CARD, 50), UiKit.SOFT, UiKit.BOLD, middle)
	else:
		var number: int = season.own_games().find(next) + 1
		var words: String = "Game %d of %d" % [number, season.length]
		if next.series >= 0:
			var fight: Season.Series = season.series[next.series]
			var mine: int = 0 if fight.clubs.x == season.club else 1
			words = "%s, game %d (%d-%d)" % [season.round_words(fight.round), fight.wins.x + fight.wins.y + 1, fight.wins[mine], fight.wins[1 - mine]]
		_say(season.date_words(next.day), 44, Rect2(LEFT + 24, 222, 300, 54), Color.WHITE, UiKit.HEAVY)
		_say(words, 36, Rect2(LEFT + 236, 222, CARD - 260, 54), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		var other: int = next.other(season.club)
		# The home team is on the left, as in the game itself.
		for side: int in 2:
			UiKit.picture(_sheet, League.club(next.clubs[side]).crest, Rect2(LEFT + 60 + side * 340, 290, 200, 200))
		_say("v", 60, Rect2(LEFT + 260, 350, 140, 80), UiKit.SOFT, UiKit.HEAVY, middle)
		var kit: TeamData = League.club(other)
		_say("%s the %s" % ["Home to" if next.clubs.x == season.club else "Away at", kit.nickname], 50, Rect2(LEFT, 496, CARD, 60), Color.WHITE, UiKit.HEAVY, middle)
		var place: int = Season.place_of(other, lines)
		_say("Seed %d" % (season.teams.find(other) + 1) if season.is_cup else lines[place].record() + (", " + _order(place + 1) if lines[place].games() > 0 else ""), 36, Rect2(LEFT, 552, CARD, 46), UiKit.SOFT, UiKit.BOLD, middle)
	_say(_skip_words(), 38, Rect2(LEFT + 80, 784, 300, 76), Color.WHITE, UiKit.BOLD, middle)
	_say(_last_words(), 36, Rect2(LEFT, 884, CARD, 50), UiKit.SOFT, UiKit.BOLD, middle)


func _skip_words() -> String:
	if season.in_playoffs():
		return ["1 game", "This round", "To the end"][count]
	var date: String = season.date_words(_left_to_play()[count - 1].day).get_slice(", ", 1)
	return "%d game%s, to %s" % [count, "" if count == 1 else "s", date]


## Your last result, in words.
func _last_words() -> String:
	var last: Season.Game = null
	for game: Season.Game in season.own_games():
		if game.played():
			last = game
	if last == null:
		return ""
	var other: int = last.other(season.club)
	var ours: int = last.goals_of(season.club)
	var theirs: int = last.goals_of(other)
	return "Last game: %s the %s %d-%d%s" % ["beat" if ours > theirs else "lost to", League.club(other).nickname, maxi(ours, theirs), mini(ours, theirs), " in overtime" if last.late else ""]


func _how_you_did(lines: Array[Season.Line]) -> String:
	var fight: Season.Series = season.own_series()
	if fight == null:
		return "You missed the playoffs in %s" % _order(Season.place_of(season.club, lines) + 1)
	var mine: int = 0 if fight.clubs.x == season.club else 1
	var other: String = League.club(fight.clubs[1 - mine]).nickname
	if fight.wins[mine] > fight.wins[1 - mine]:
		return "%d-%d over the %s in the final" % [fight.wins[mine], fight.wins[1 - mine], other]
	return "You lost to the %s in %s" % [other, ("" if fight.round == 0 else "the ") + season.round_words(fight.round).to_lower()]


## The day a box of the calendar stands for, counted from the opener.
func _day_in(box: int) -> int:
	var first: int = Time.get_unix_time_from_datetime_dict({"year": _month / 12, "month": _month % 12 + 1, "day": 1})
	var opener: int = Time.get_unix_time_from_datetime_dict(season.date_of(0))
	return (first - opener) / Season.DAY_SECONDS - int(Time.get_date_dict_from_unix_time(first)["weekday"]) + box


func _draw_calendar() -> void:
	_say("%s %d" % [Season.MONTHS[_month % 12], _month / 12], 40, Rect2(RIGHT + 480, 212, 410, 62), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	for i: int in DAYS:
		_say(Season.WEEKDAYS[i], 32, Rect2(RIGHT + i * DAY_WIDE, TOP + 16, DAY_WIDE, 44), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var own: Dictionary[int, Season.Game] = {}
	for game: Season.Game in season.own_games():
		own[game.day] = game
	var stop: int = -1
	if not season.in_playoffs():
		stop = _left_to_play()[count - 1].day
	var today: int = season.next_day()
	for i: int in _days.size():
		var day: int = _day_in(i)
		var date: Dictionary = season.date_of(day)
		if int(date["month"]) != _month % 12 + 1:
			continue
		var box := Rect2(_days[i].position, _days[i].size)
		var picked: bool = stop >= 0 and today >= 0 and day >= today and day <= stop
		UiKit.plate(_sheet, box, Color(UiKit.ICE, 0.42) if day == stop and picked else Color(UiKit.ICE, 0.16) if picked else FAINT, 0.0)
		_say(str(int(date["day"])), 28, Rect2(box.position + Vector2(9, 1), Vector2(40, 36)), UiKit.SOFT)
		_days[i].visible = not season.in_playoffs() and day >= today and today >= 0
		_days[i].accessibility_name = season.date_words(day)
		if not own.has(day):
			continue
		var game: Season.Game = own[day]
		var other: int = game.other(season.club)
		UiKit.picture(_sheet, League.club(other).crest, Rect2(box.position + Vector2(42, 6), Vector2(62, 62) if game.played() else Vector2(80, 80)))
		if game.clubs.y == season.club:
			_say("at", 26, Rect2(box.position + Vector2(9, 32), Vector2(36, 32)), UiKit.SOFT)
		if game.played():
			var won: bool = game.winner() == season.club
			_say("%s %d-%d%s" % ["W" if won else "L", game.goals_of(season.club), game.goals_of(other), " OT" if game.late else ""], 28,
				Rect2(box.position + Vector2(0, box.size.y - 32), Vector2(box.size.x, 30)), UiKit.GREEN if won else UiKit.RED, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_table() -> void:
	draw_table(_sheet, season, Rect2(RIGHT, TOP, WIDE, 0))


## Everybody, in two columns if there are many. A line goes under the last one in the playoffs.
static func draw_table(sheet: Control, of: Season, box: Rect2) -> void:
	var lines: Array[Season.Line] = of.table()
	var half: float = (box.size.x - 30.0) * 0.5
	var rows: int = lines.size() if lines.size() <= MOST_ROWS else ceili(lines.size() * 0.5)
	for i: int in lines.size():
		var x: float = box.position.x + (i / rows) * (half + 30.0)
		var y: float = box.position.y + (i % rows) * LINE
		var mine: bool = lines[i].club == of.club
		if mine:
			UiKit.plate(sheet, Rect2(x, y, half, LINE), Color(UiKit.ICE, 0.35), 0.0)
		elif i % rows % 2 == 0:
			UiKit.plate(sheet, Rect2(x, y, half, LINE), FAINT, 0.0)
		var kit: TeamData = League.club(lines[i].club)
		if i == of.teams_in - 1 and lines.size() > of.teams_in:
			UiKit.plate(sheet, Rect2(x, y + LINE - 2, half, 3), UiKit.GOLD, 0.0)
		UiKit.placed(sheet, str(i + 1), 28, Rect2(x + 4, y, 40, LINE), UiKit.GOLD if i < of.teams_in else UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		UiKit.picture(sheet, kit.crest, Rect2(x + 54, y + 2, LINE - 4, LINE - 4))
		UiKit.placed(sheet, kit.nickname, 32, Rect2(x + 104, y, 190, LINE), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
		UiKit.placed(sheet, lines[i].record(), 30, Rect2(x + 290, y, 130, LINE), UiKit.SOFT)
		UiKit.placed(sheet, str(lines[i].points), 34, Rect2(x + 425, y, 76, LINE), Color.WHITE, UiKit.HEAVY)
	UiKit.placed(sheet, ("The top %d make the playoffs" % of.teams_in if of.teams_in < lines.size() else "Everybody makes the playoffs") + ". Wins, losses, overtime losses, points.", 32, Rect2(box.position.x, 966, box.size.x, 60), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_playoffs() -> void:
	draw_bracket(_sheet, season, Vector2(RIGHT, TOP))
	# A cup has it at the top.
	if not season.is_cup:
		draw_length(_sheet, season)


## How long a series is, beside the tabs.
static func draw_length(sheet: Control, of: Season) -> void:
	UiKit.placed(sheet, series_words(of.needed), 40, Rect2(RIGHT + WIDE - 210, 212, 200, 62), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)


## Every series there has been, round by round. The fewer teams, the bigger.
static func draw_bracket(sheet: Control, of: Season, at: Vector2) -> void:
	var rounds: int = of.rounds()
	var column: float = WIDE / rounds
	var big: float = 1.0 if of.teams_in >= 16 else 1.45 if of.teams_in == 8 else 1.75
	var tall: float = 8.0 * SERIES_TALL
	var each: float = SERIES_TALL * big - 6
	var seen: Array[int] = []
	seen.resize(rounds)
	for i: int in rounds:
		UiKit.placed(sheet, of.round_words(i), 34, Rect2(at.x + i * column, at.y - 8, column - 20, 44), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_CENTER)
	for fight: Season.Series in of.series:
		# Each one stands level with the middle of the two it came from.
		var room: float = tall / (of.teams_in >> (fight.round + 1))
		var box := Rect2(at.x + fight.round * column, at.y + 42 + (seen[fight.round] + 0.5) * room - each * 0.5, column - 20, each)
		seen[fight.round] += 1
		var mine: bool = fight.clubs.x == of.club or fight.clubs.y == of.club
		UiKit.plate(sheet, box, Color(UiKit.ICE, 0.35) if mine else Color(1, 1, 1, 0.08), 0.0)
		var ended: bool = maxi(fight.wins.x, fight.wins.y) >= of.needed
		for side: int in 2:
			var kit: TeamData = League.club(fight.clubs[side])
			var y: float = box.position.y + side * box.size.y * 0.5
			var ink := Color(1, 1, 1, 0.45) if ended and fight.wins[side] < fight.wins[1 - side] else Color.WHITE
			var half: float = each * 0.5
			UiKit.picture(sheet, kit.crest, Rect2(box.position.x + 6, y + 2, half - 4, half - 4)).modulate.a = ink.a
			var name: Label = UiKit.placed(sheet, kit.nickname, roundi(28 * big), Rect2(box.position.x + half + 10, y, column - half - 80, half), ink, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
			UiKit.shrink(name, column - half - 80, roundi(28 * big))
			UiKit.placed(sheet, str(fight.wins[side]), roundi(32 * big), Rect2(box.end.x - 46, y, 40, half), ink, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_CENTER)


## A simmed final that your team won ends with the cup.
func _after_show() -> void:
	if _cup_due:
		_cup_due = false
		cup_won.emit()


## True if a show was on, which this ends.
func end_show() -> bool:
	if not _show.visible:
		return false
	_show.push()
	return true


## The controller was picked up, or put down.
func name_keys() -> void:
	_show.name_keys()


func steer(way: Vector2i) -> void:
	if _show.visible:
		return
	_ring.steer(way)


func accept() -> void:
	if end_show():
		return
	_ring.accept()
