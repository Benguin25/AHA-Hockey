class_name ProPage
extends Control
## Your career on one screen: the next game on the left, your skills, seasons or the table
## on the right, and over it all whatever you have to read or answer first.

signal clicked
signal play_pressed
signal rules_pressed
signal new_pressed
signal back_pressed
## One of SoundBoard's sounds.
signal heard(sound: String, loudness: float)
## Something changed, so the career should be kept.
signal moved_on

enum View { SKILLS, CAREER, TABLE }

const VIEWS: Array[String] = ["Skills", "Career", "Table"]
const LEFT: float = 67.0
const CARD: float = 660.0
const RIGHT: float = 790.0
const WIDE: float = 1063.0
const TOP: float = 296.0
const LINE: float = 41.0
const SKILL_TALL: float = 92.0
const SHEET := Rect2(410, 210, 1100, 660)
const GREY := Color(0.16, 0.19, 0.24, 0.92)
const FAINT := Color(1, 1, 1, 0.05)
const MOST_ANSWERS: int = 3

var career: ProCareer
var view: View = View.SKILLS
## How many games Sim goes through.
var count: int = 1
var _photo: TextureRect
var _stage: Control
var _sheet: Control
var _over: Control
var _over_sheet: Control
var _play: Button
var _sim: Button
var _less: Button
var _more: Button
var _views: Array[Button] = []
var _buys: Array[Button] = []
var _answers: Array[Button] = []
var _others: Array[Button] = []
var _ring: ButtonRing
var _over_ring: ButtonRing
var _show: SimShow
var _trade: Button
var _trade_box: TradeBox
## What came of the last answer, until he has read it.
var _outcome: String = ""


func build() -> void:
	UiKit.cover(self, Color8(11, 14, 21))
	_photo = UiKit.backdrop(self)
	UiKit.cover(self, Color(UiKit.NIGHT, 0.82)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage = UiKit.stage(self)
	_sheet = _layer(_stage)
	_ring = ButtonRing.new(_stage)
	_play = _button("Play", 80, Rect2(LEFT, 640, CARD, 112), Color.WHITE, UiKit.INK, 0, _on_play)
	_less = _button("\u2039", 60, Rect2(LEFT, 784, 80, 76), GREY, Color.WHITE, 40, func() -> void: _turn(-1))
	_more = _button("\u203a", 60, Rect2(LEFT + 380, 784, 80, 76), GREY, Color.WHITE, 40, func() -> void: _turn(1))
	_less.accessibility_name = "Fewer games"
	_more.accessibility_name = "More games"
	_sim = _button("Sim", 50, Rect2(LEFT + 480, 784, 180, 76), GREY, Color.WHITE, 40, _skip_games)
	for i: int in VIEWS.size():
		_views.append(_button(VIEWS[i], 40, Rect2(RIGHT + i * 216, 212, 200, 62), GREY, Color.WHITE, 40, func() -> void:
			view = i as View
			refresh()))
	for i: int in Skills.NAMES.size():
		var buy: Button = _button("+1", 40, Rect2(RIGHT + WIDE - 210, TOP + 74 + i * SKILL_TALL, 200, 66), Color.WHITE, UiKit.INK, 40, func() -> void:
			career.buy(i)
			moved_on.emit()
			refresh())
		buy.accessibility_name = "More " + Skills.NAMES[i]
		_buys.append(buy)
	_others.append(_button("Back", 41, Rect2(LEFT, 975, 180, 67), GREY, Color.WHITE, 40, back_pressed.emit))
	_others.append(_button("Match settings", 41, Rect2(LEFT + 200, 975, 290, 67), GREY, Color.WHITE, 40, rules_pressed.emit))
	_others.append(_button("New career", 41, Rect2(LEFT + 510, 975, 240, 67), GREY, Color.WHITE, 40, new_pressed.emit))
	_trade = _button("Ask for a trade", 41, Rect2(LEFT + 770, 975, 300, 67), GREY, Color.WHITE, 40, func() -> void: _trade_box.open(career.club))
	_others.append(_trade)
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_over)
	# Catches every click meant for what is under it.
	UiKit.cover(_over, Color(UiKit.NIGHT, 0.75))
	var top: Control = UiKit.stage(_over)
	_over_sheet = _layer(top)
	_over_ring = ButtonRing.new(top)
	for i: int in MOST_ANSWERS:
		var answer: Button = UiKit.pill(top, "", 34, Rect2(SHEET.position.x + 60, 0, SHEET.size.x - 120, 88), GREY, Color.WHITE, 0)
		answer.pressed.connect(func() -> void:
			clicked.emit()
			_answer(i))
		_over_ring.add(answer)
		_answers.append(answer)
	_trade_box = TradeBox.new()
	add_child(_trade_box)
	_trade_box.build()
	_trade_box.clicked.connect(func() -> void: clicked.emit())
	_trade_box.asked.connect(func(teams: Array[int]) -> void:
		career.ask_for_trade(teams)
		moved_on.emit()
		open(career))
	# On top of the cards: what a game led to waits until it is over.
	_show = SimShow.new()
	add_child(_show)
	_show.build()
	_show.heard.connect(func(sound: String, loudness: float) -> void: heard.emit(sound, loudness))


static func _layer(parent: Control) -> Control:
	var made := Control.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(made)
	return made


func _button(words: String, letters: int, box: Rect2, colour: Color, ink: Color, corner: int, press: Callable) -> Button:
	var made: Button = UiKit.pill(_stage, words, letters, box, colour, ink, corner)
	made.pressed.connect(func() -> void:
		clicked.emit()
		press.call())
	_ring.add(made, corner)
	return made


func open(p_career: ProCareer) -> void:
	career = p_career
	_outcome = ""
	count = 1
	_photo.texture = load(TeamSelect.rink_picture(career.club if career.drafted else career.tryout.x)) as Texture2D
	refresh()
	_ring.open(_play)


func close() -> void:
	_show.shut()
	_trade_box.cancel()
	_photo.texture = null


func _on_play() -> void:
	if career.closed:
		career.start_season()
		moved_on.emit()
		open(career)
	else:
		play_pressed.emit()


func _left() -> int:
	return career.season.own_games().filter(func(game: Season.Game) -> bool: return not game.played()).size() if career.drafted else 1


func _turn(way: int) -> void:
	count = posmod(count - 1 + way, maxi(_left(), 1)) + 1
	refresh()


func _skip_games() -> void:
	var tried_out: bool = not career.drafted
	var club: int = career.tryout.x if tried_out else career.club
	var game: Season.Game = career.tryout_game() if tried_out else career.season.next_game()
	var before: Array[Season.Game] = _played()
	# Drawn up now: the game may get him traded.
	var sides: League.Matchup = career.matchup()
	var pro := SimStory.Pro.new()
	pro.side = 0 if game.clubs.x == club else 1
	pro.man = career.place_on(sides.squad(0))
	career.sim_games(count)
	# Kept first, so nothing is lost if he quits during the show.
	moved_on.emit()
	open(career)
	var skipped: Array[Season.Game] = [game]
	if not tried_out:
		skipped = _played(club).filter(func(one: Season.Game) -> bool: return one not in before)
		pro.goals = career.last["goals"]
		pro.assists = career.last["assists"]
	if skipped.is_empty():
		return
	var kits: Array[TeamData] = [sides.squad(pro.side), sides.squad(1 - pro.side)]
	_show.open(career.season, skipped, club, SimStory.of(game, career.season.year, kits, pro) if skipped.size() == 1 else null)


func _played(club: int = career.club) -> Array[Season.Game]:
	if not career.drafted:
		return []
	return career.season.games.filter(func(game: Season.Game) -> bool: return game.played() and game.has(club))


## The shoulder buttons, or Q and E.
func change(way: int) -> void:
	if _show.visible or _is_over() or _trade_box.visible:
		return
	view = posmod(view + way, VIEWS.size() if career.drafted else VIEWS.size() - 1) as View
	UiKit.tick()
	refresh()


## True if there was a show to end, or to hurry to its end, or the box for a trade to close.
func end_show() -> bool:
	if _trade_box.cancel():
		return true
	if not _show.visible:
		return false
	_show.push()
	return true


# ---- what he has to read ----

func _answer(which: int) -> void:
	if _outcome != "":
		_outcome = ""
	else:
		_outcome = career.answer(which)
		moved_on.emit()
	var kept: String = _outcome
	open(career)
	_outcome = kept
	refresh()


func _is_over() -> bool:
	return _outcome != "" or not career.cards.is_empty()


func _draw_card() -> void:
	for child: Node in _over_sheet.get_children():
		child.queue_free()
	_over.visible = _is_over()
	if not _over.visible:
		return
	UiKit.plate(_over_sheet, SHEET, Color8(20, 25, 35), 0.0)
	var injury: Dictionary = career.cards[0] if _outcome == "" and career.cards[0].get("kind", "") == "injury" else {}
	UiKit.plate(_over_sheet, Rect2(SHEET.position, Vector2(SHEET.size.x, 10)), UiKit.GOLD if injury.is_empty() else UiKit.RED, 0.0)
	var words: Array[String] = ["OK"]
	var notes: Array[String] = [""]
	var title: String = ""
	var text: String = _outcome
	if _outcome == "":
		var card: Dictionary = career.cards[0]
		title = card["title"]
		text = card["text"]
		if not (card["answers"] as Array).is_empty():
			words.clear()
			notes.clear()
			for answer: Array in card["answers"]:
				words.append(answer[0])
				notes.append(ProCareer.effect_words(answer[2]))
	var x: float = SHEET.position.x + 60
	if not injury.is_empty():
		_draw_injury(injury, x)
		title = ""
		text = ""
		notes = ["", ""]
	UiKit.placed(_over_sheet, title, 72, Rect2(x, SHEET.position.y + 34, SHEET.size.x - 120, 84), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	var body: Label = UiKit.placed(_over_sheet, text, 42, Rect2(x, SHEET.position.y + 124, SHEET.size.x - 120, 210), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# It grew to fit one long line before it could wrap.
	body.custom_minimum_size = Vector2.ZERO
	body.set_deferred("size", Vector2(SHEET.size.x - 120, 210))
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP if title != "" else VERTICAL_ALIGNMENT_CENTER
	for i: int in _answers.size():
		_answers[i].visible = i < words.size()
		if not _answers[i].visible:
			continue
		var y: float = SHEET.end.y - 40 - (words.size() - i) * 100.0
		_answers[i].text = words[i] if notes[i] == "" else words[i] + "\n" + notes[i]
		_answers[i].position.y = y
	_over_ring.open(_answers[0])


## The trainer's report: what it is, who did it, and how long.
func _draw_injury(card: Dictionary, x: float) -> void:
	var left := HORIZONTAL_ALIGNMENT_LEFT
	var y: float = SHEET.position.y
	var wide: float = SHEET.size.x - 120
	UiKit.placed(_over_sheet, "Trainer's report", 34, Rect2(x, y + 30, wide, 46), UiKit.SOFT, UiKit.BOLD, left)
	var name: Label = UiKit.placed(_over_sheet, card["title"], 80, Rect2(x, y + 70, wide, 92), Color.WHITE, UiKit.HEAVY, left)
	UiKit.shrink(name, wide, 80)
	UiKit.placed(_over_sheet, card["how"], 34, Rect2(x, y + 160, wide, 46), UiKit.SOFT, UiKit.BOLD, left)
	UiKit.placed(_over_sheet, card["text"], 34, Rect2(x, y + 202, wide, 46), Color.WHITE, UiKit.LIGHT, left)
	UiKit.placed(_over_sheet, _count(int(card["games"]), "game"), 72, Rect2(x, y + 262, 330, 84), UiKit.GOLD, UiKit.HEAVY, left)
	UiKit.placed(_over_sheet, "out of the lineup", 32, Rect2(x, y + 340, 330, 44), UiKit.SOFT, UiKit.BOLD, left)
	var back: bool = int(card["day"]) >= 0
	UiKit.placed(_over_sheet, career.season.date_words(int(card["day"])).get_slice(", ", 1) if back else "Next season", 72, Rect2(x + 350, y + 262, 600, 84), Color.WHITE, UiKit.HEAVY, left)
	UiKit.placed(_over_sheet, "back against the %s" % League.club(int(card["foe"])).nickname if back else "if there are no playoffs", 32, Rect2(x + 350, y + 340, 600, 44), UiKit.SOFT, UiKit.BOLD, left)


# ---- drawing ----

func refresh() -> void:
	for child: Node in _sheet.get_children():
		child.queue_free()
	if not career.drafted and view == View.TABLE:
		view = View.SKILLS
	var next: Season.Game = career.season.next_game() if career.drafted else null
	_play.text = "Play" if not career.closed else "Next season"
	var can_skip: bool = not career.closed
	_sim.visible = can_skip
	_less.visible = can_skip and career.drafted
	_more.visible = _less.visible
	for i: int in _views.size():
		_views[i].visible = i != View.TABLE or career.drafted
		UiKit.tint(_views[i], Color.WHITE if i == view else GREY, UiKit.INK if i == view else Color.WHITE, 40)
	for i: int in _buys.size():
		_buys[i].visible = view == View.SKILLS and career.drafted
		_buys[i].disabled = not career.can_buy(i)
		_buys[i].text = "MAX" if career.player.skills[i] >= Skills.MOST else "+1  for %d" % career.price_of(i)
		_buys[i].modulate.a = 1.0 if career.can_buy(i) else 0.35
	_trade.visible = career.drafted and not career.closed
	_trade.disabled = not career.can_ask()
	_trade.modulate.a = 0.35 if _trade.disabled else 1.0
	_trade.text = "Trade asked for" if not career.asked.is_empty() else "Ask for a trade"
	_draw_him()
	_draw_next(next)
	match view:
		View.SKILLS:
			_draw_skills()
		View.CAREER:
			_draw_career()
		View.TABLE:
			_draw_table()
	_ring.refresh(_play)
	_draw_card()


func _say(words: String, letters: int, box: Rect2, colour := Color.WHITE, face: String = UiKit.BOLD, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return UiKit.placed(_sheet, words, letters, box, colour, face, align)


func _draw_him() -> void:
	var him: CreatedPlayer = career.player
	if career.drafted:
		UiKit.picture(_sheet, League.club(career.club).crest, Rect2(LEFT, 36, 140, 140))
	else:
		UiKit.picture(_sheet, load("res://assets/textures/league.png") as Texture2D, Rect2(LEFT, 46, 140, 110))
	var job: String = ProLines.WORDS[career.position]
	_say("%s%s, %s" % ["Captain, " if career.letter == ProCareer.Letter.CAPTAIN else "Assistant captain, " if career.letter == ProCareer.Letter.ASSISTANT else "", job if career.letter == 0 else job.to_lower(), League.club(career.club).nickname if career.drafted else "not drafted yet"], 40, Rect2(235, 38, 700, 46), UiKit.SOFT)
	_say("#%d  %s" % [him.number, him.name], 90, Rect2(235, 78, 800, 100), Color.WHITE, UiKit.HEAVY)
	var tells: Array[Array] = [["Overall", str(career.overall())]]
	if career.drafted:
		tells.append(["Your spot", career.line_words().capitalize()])
		tells.append(["Contract", ProCareer.money(career.pay).replace(" million", "M")])
		tells.append(["Points", str(career.points)])
	for i: int in tells.size():
		var x: float = RIGHT + WIDE - (tells.size() - i) * 230
		_say(tells[i][1], 48 if i > 0 and i < 3 else 84, Rect2(x, 34, 225, 90), UiKit.GOLD if i == 3 and career.points > 0 else Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_CENTER)
		_say(tells[i][0], 34, Rect2(x, 126, 225, 44), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_next(next: Season.Game) -> void:
	UiKit.plate(_sheet, Rect2(LEFT, 212, CARD, 400), Color(1, 1, 1, 0.07), 0.0)
	var middle := HORIZONTAL_ALIGNMENT_CENTER
	var clubs: Vector2i = career.tryout
	var below: String = "Every team is watching"
	if career.closed:
		var last: Dictionary = career.history.back()
		_say("Season %d is over" % career.history.size(), 80, Rect2(LEFT, 280, CARD, 100), Color.WHITE, UiKit.HEAVY, middle)
		_say("%s, %s in %d games" % [_count(last["goals"], "goal"), _count(last["assists"], "assist"), last["games"]], 44, Rect2(LEFT, 390, CARD, 56), UiKit.SOFT, UiKit.BOLD, middle)
		_say("%d year%s left on your contract" % [career.years_left, "" if career.years_left == 1 else "s"], 40, Rect2(LEFT, 450, CARD, 56), UiKit.SOFT, UiKit.BOLD, middle)
	else:
		if next != null:
			clubs = next.clubs
			var season: Season = career.season
			var words: String = "Game %d of %d" % [season.own_games().find(next) + 1, season.length]
			if next.series >= 0:
				words = season.round_words(season.series[next.series].round)
			_say(season.date_words(next.day), 44, Rect2(LEFT + 24, 222, 300, 54), Color.WHITE, UiKit.HEAVY)
			_say(words, 36, Rect2(LEFT + 236, 222, CARD - 260, 54), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
			below = "%s the %s" % ["Home to" if clubs.x == career.club else "Away at", League.club(next.other(career.club)).nickname]
		else:
			_say("The tryout", 44, Rect2(LEFT + 24, 222, 400, 54), Color.WHITE, UiKit.HEAVY)
			_say("One game decides the draft", 36, Rect2(LEFT + 236, 222, CARD - 260, 54), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		for side: int in 2:
			UiKit.picture(_sheet, League.club(clubs[side]).crest, Rect2(LEFT + 60 + side * 340, 290, 200, 200))
		_say("v", 60, Rect2(LEFT + 260, 350, 140, 80), UiKit.SOFT, UiKit.HEAVY, middle)
		_say(below, 50, Rect2(LEFT, 510, CARD, 70), Color.WHITE, UiKit.HEAVY, middle)
		_say("%d game%s" % [count, "" if count == 1 else "s"] if career.drafted else "Skip the tryout", 38, Rect2(LEFT + 80, 784, 300, 76), Color.WHITE, UiKit.BOLD, middle)
	if career.sore_games > 0:
		_say("Playing hurt for %s: skills down by %d" % [_count(career.sore_games, "more game"), career.tuning.sore_cost], 36, Rect2(LEFT, 926, CARD, 46), UiKit.RED, UiKit.BOLD, middle)
	if not career.last.is_empty():
		_say(last_words(career), 36, Rect2(LEFT, 884, CARD, 50), UiKit.SOFT, UiKit.BOLD, middle)


## "Last game: B+, 1 goal, 0 assists, 6 points"
static func last_words(pro: ProCareer) -> String:
	var last: Dictionary = pro.last
	return "Last game: %s, %d G, %d A%s" % [ProNight.letter(last["grade"], pro.tuning), last["goals"], last["assists"], ", %d skill points" % last["points"] if int(last["points"]) > 0 else ""]


static func _count(number: int, what: String) -> String:
	return "%d %s%s" % [number, what, "" if number == 1 else "s"]


func _bar(x: float, y: float, wide: float, share: float, colour: Color) -> void:
	UiKit.plate(_sheet, Rect2(x, y, wide, 18), Color(1, 1, 1, 0.14), 0.0)
	UiKit.plate(_sheet, Rect2(x, y, maxf(wide * share, 1.0), 18), colour, 0.0)


func _draw_skills() -> void:
	_say("Spend skill points here. You earn them in games." if career.drafted else "You can train these once you are drafted.", 36, Rect2(RIGHT, TOP, WIDE, 56), UiKit.SOFT)
	for i: int in Skills.NAMES.size():
		var y: float = TOP + 74 + i * SKILL_TALL
		if i % 2 == 0:
			UiKit.plate(_sheet, Rect2(RIGHT, y - 12, WIDE, SKILL_TALL), FAINT, 0.0)
		_say(Skills.NAMES[i], 46, Rect2(RIGHT + 20, y, 230, 66), Color.WHITE, UiKit.HEAVY)
		_bar(RIGHT + 260, y + 24, 430, inverse_lerp(Skills.LEAST, Skills.MOST, career.player.skills[i]), UiKit.ICE)
		_say(str(career.player.skills[i]), 52, Rect2(RIGHT + 715, y, 110, 66), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_career() -> void:
	var feel: Array[Array] = [["Coach", career.coach, "gives you ice time"], ["Teammates", career.mates, "pass to you when you call"], ["Fans", career.fans, "make you worth more money"]]
	for i: int in feel.size():
		var y: float = TOP + 6 + i * 60
		_say(feel[i][0], 40, Rect2(RIGHT + 20, y, 200, 52), Color.WHITE, UiKit.HEAVY)
		_bar(RIGHT + 230, y + 18, 340, feel[i][1] / 100.0, UiKit.GREEN if feel[i][1] >= 60 else UiKit.GOLD if feel[i][1] >= 30 else UiKit.RED)
		_say(feel[i][2], 32, Rect2(RIGHT + 600, y, 450, 52), UiKit.SOFT)
	if career.drafted and career.in_slump() and not career.closed:
		_say("You're in a slump. Keep it up and you'll be traded or cut.", 34, Rect2(RIGHT + 20, TOP + 186, WIDE, 50), UiKit.RED, UiKit.HEAVY)
	elif career.drafted:
		_say("%s %d year%s left on your contract." % ["Drafted number %d." % career.pick if career.pick > 0 else "Never drafted.", career.years_left, "" if career.years_left == 1 else "s"], 34, Rect2(RIGHT + 20, TOP + 186, WIDE, 50), UiKit.SOFT)
	var at: Array[float] = [20.0, 170.0, 470.0, 600.0, 720.0, 840.0, 950.0]
	var heads: Array[String] = ["Season", "Team", "Games", "Goals", "Assists", "Points", "Grade"]
	for i: int in heads.size():
		_say(heads[i], 30, Rect2(RIGHT + at[i], TOP + 246, 280 if i == 1 else 110, 44), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT if i < 2 else HORIZONTAL_ALIGNMENT_CENTER)
	var rows: Array[Dictionary] = career.history.duplicate()
	if career.drafted and not career.closed:
		rows.append({"year": career.season.tuning.first_year + career.year, "club": career.club, "games": career.totals.get("games", 0), "goals": career.totals.get("goal", 0),
			"assists": career.totals.get("assist", 0), "grade": float(career.totals.get("grade", 0)) / maxi(career.totals.get("games", 0), 1), "cup": false})
	var all: Dictionary = {"games": 0, "goals": 0, "assists": 0}
	for row: Dictionary in rows:
		for part: String in all:
			all[part] += int(row[part])
	var shown: Array[Dictionary] = rows.slice(-6)
	for i: int in shown.size() + 1:
		var y: float = TOP + 292 + i * 50
		var whole: bool = i == shown.size()
		var row: Dictionary = all if whole else shown[i]
		if whole and rows.is_empty():
			return
		if i % 2 == 0:
			UiKit.plate(_sheet, Rect2(RIGHT, y, WIDE, 50), FAINT, 0.0)
		var grade: String = "" if whole or int(row["games"]) == 0 else ProNight.letter(row["grade"], career.tuning)
		var cells: Array[String] = ["All" if whole else "%d-%02d" % [row["year"], (int(row["year"]) + 1) % 100], "" if whole else League.club(row["club"]).nickname + (" (cup)" if row["cup"] else ""),
			str(row["games"]), str(row["goals"]), str(row["assists"]), str(int(row["goals"]) + int(row["assists"])), grade]
		for k: int in cells.size():
			_say(cells[k], 34, Rect2(RIGHT + at[k], y, 290 if k == 1 else 110, 50), UiKit.GOLD if whole else Color.WHITE, UiKit.HEAVY if k != 1 else UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT if k < 2 else HORIZONTAL_ALIGNMENT_CENTER)


func _draw_table() -> void:
	SeasonPage.draw_table(_sheet, career.season, Rect2(RIGHT, TOP, WIDE, 0))


## The controller was picked up, or put down.
func name_keys() -> void:
	_show.name_keys()


func steer(way: Vector2i) -> void:
	if _show.visible:
		return
	if _trade_box.visible:
		_trade_box.steer(way)
		return
	(_over_ring if _is_over() else _ring).steer(way)


func accept() -> void:
	if end_show():
		return
	if _trade_box.visible:
		_trade_box.accept()
		return
	(_over_ring if _is_over() else _ring).accept()
