class_name SimShow
extends Control
## A skipped game in a few seconds: the clock races, and goals, saves, hits and fights
## pop up as they come. Several games skipped at once flash by, one score each.
## Any click or key goes to the end, and the next one leaves.

## Something to hear, one of the names in SoundBoard.
signal heard(sound: String, loudness: float)
signal finished

## Seconds the clock runs for, and how long it stands still for each goal. All the goals
## together never take longer than GOALS_LONGEST.
const RUN_TIME: float = 5.2
const GOAL_STOP: float = 0.55
const GOALS_LONGEST: float = 3.6
const POP_TIME: float = 0.8
## Seconds for each of several games, and for all of them together.
const EACH: float = 1.0
const ALL_LONGEST: float = 12.0
## In each of those, the part before the score is known.
const ROLLING: float = 0.45
const SCORERS: int = 9
const DOUBLE_MSEC: int = 300
const SIDE_X: Array[float] = [110.0, 1210.0]
const SIDE_WIDE: float = 600.0

var _season: Season
## Whose games these are. A pro may have been traded since.
var _club: int = 0
## The team he was on in each game, if that changed on the way.
var _teams: Dictionary[Season.Game, int] = {}
var _games: Array[Season.Game] = []
var _story: SimStory
## Where the clock is, in minutes of the game.
var _at: float = 0.0
var _next: int = 0
var _stop: float = 0.0
var _goal_stop: float = 0.0
var _pop: float = 0.0
var _score := Vector2i.ZERO
var _which: int = 0
var _each: float = EACH
var _game_time: float = 0.0
var _over: bool = false
var _pushed_at: int = 0

var _photo: TextureRect
var _stage: Control
var _crests: Array[TextureRect] = []
var _clubs: Array[Label] = []
var _numbers: Array[Label] = []
var _scorers: Array[Label] = []
var _washes: Array[TextureRect] = []
var _period: Label
var _clock: Label
var _track: ColorRect
var _done: ColorRect
var _dots: Control
var _banner: Panel
var _banner_words: Label
var _banner_who: Label
var _tally: Label
var _hint: Label


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)
	UiKit.cover(self, UiKit.NIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo = UiKit.backdrop(self)
	_photo.modulate = Color(0.30, 0.33, 0.40)
	for i: int in 2:
		var way: Vector2 = Vector2.RIGHT if i == 0 else Vector2.LEFT
		var start: Vector2 = Vector2.ZERO if i == 0 else Vector2(1, 0)
		_washes.append(UiKit.fade(self, Rect2(), way, start, Color.WHITE, Color(1, 1, 1, 0), Vector2(0.42 if i == 0 else 0.58, 0)))
	_stage = UiKit.stage(self)
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i: int in 2:
		var x: float = SIDE_X[i]
		_crests.append(UiKit.picture(_stage, null, Rect2(x + SIDE_WIDE * 0.5 - 130, 90, 260, 260)))
		_clubs.append(UiKit.placed(_stage, "", 64, Rect2(x, 356, SIDE_WIDE, 76), Color.WHITE, UiKit.HEAVY))
		_numbers.append(UiKit.placed(_stage, "0", 230, Rect2(710 if i == 0 else 960, 150, 250, 240), Color.WHITE, UiKit.HEAVY))
		_numbers[i].pivot_offset = Vector2(125, 120)
		var list: Label = UiKit.placed(_stage, "", 38, Rect2(x, 610, SIDE_WIDE, 370), Color.WHITE, UiKit.BOLD)
		list.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_scorers.append(list)
	_period = UiKit.placed(_stage, "", 44, Rect2(710, 70, 500, 60), UiKit.SOFT)
	_clock = UiKit.placed(_stage, "", 84, Rect2(710, 396, 500, 100), Color.WHITE, UiKit.HEAVY)
	_track = ColorRect.new()
	_track.color = Color(1, 1, 1, 0.16)
	_track.position = Vector2(110, 520)
	_track.size = Vector2(1700, 8)
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_track)
	_done = ColorRect.new()
	_done.color = UiKit.ICE
	_done.size = Vector2(0, 8)
	_done.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.add_child(_done)
	_dots = Control.new()
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_dots)
	_tally = UiKit.placed(_stage, "", 60, Rect2(110, 600, 1700, 330), Color.WHITE, UiKit.HEAVY)
	_banner = UiKit.plate(_stage, Rect2(700, 600, 520, 190), UiKit.DARK, 0.0)
	_banner.pivot_offset = Vector2(260, 95)
	_banner_words = UiKit.placed(_banner, "", 84, Rect2(0, 12, 520, 96), Color.WHITE, UiKit.HEAVY)
	_banner_who = UiKit.placed(_banner, "", 48, Rect2(0, 108, 520, 62), Color.WHITE, UiKit.BOLD)
	_hint = UiKit.placed(_stage, "", 38, Rect2(660, 985, 600, 56), UiKit.SOFT)


## The games have been worked out already. Yours only. A story is only told of a single game.
func open(season: Season, games: Array[Season.Game], club: int, story: SimStory = null, teams: Dictionary[Season.Game, int] = {}) -> void:
	_season = season
	_club = club
	_teams = teams
	_games = games
	_over = false
	_which = 0
	_at = 0.0
	_next = 0
	_stop = 0.0
	_pop = 0.0
	_game_time = 0.0
	_each = minf(EACH, ALL_LONGEST / games.size())
	_done.size.x = 0.0
	_pushed_at = Time.get_ticks_msec()
	_banner.visible = false
	_tally.text = ""
	name_keys()
	for child: Node in _dots.get_children():
		child.queue_free()
	_photo.texture = load(TeamSelect.rink_picture(games[0].clubs.x)) as Texture2D
	_story = null if games.size() > 1 else story if story != null else SimStory.of(games[0], season.year)
	if _story != null:
		_goal_stop = minf(GOAL_STOP, GOALS_LONGEST / maxf(games[0].score.x + games[0].score.y, 1.0))
	for list: Label in _scorers:
		list.text = ""
	_set_game(0)
	visible = true
	set_process(true)
	heard.emit("whistle", 0.5)


func _set_game(which: int) -> void:
	_which = which
	_game_time = 0.0
	_score = Vector2i.ZERO
	var game: Season.Game = _games[which]
	for side: int in 2:
		var kit: TeamData = League.club(game.clubs[side])
		_crests[side].texture = kit.crest
		_clubs[side].text = kit.nickname
		_washes[side].modulate = Color(kit.brand_colour, 0.55)
		_numbers[side].modulate = Color.WHITE
	_write_score()
	_clock.text = "20:00" if _story != null else ""
	_period.text = "1st period" if _story != null else "Game %d of %d" % [which + 1, _games.size()]


func _process(dt: float) -> void:
	for number: Label in _numbers:
		number.scale = number.scale.lerp(Vector2.ONE, 1.0 - exp(-9.0 * dt))
	if _pop > 0.0:
		_pop -= dt
		_banner.scale = _banner.scale.lerp(Vector2.ONE, 1.0 - exp(-14.0 * dt))
		_banner.modulate.a = clampf(_pop / 0.15, 0.0, 1.0)
		_banner.visible = _pop > 0.0
	if _over:
		return
	if _story != null:
		_run_game(dt)
	else:
		_run_games(dt)


func _run_game(dt: float) -> void:
	if _stop > 0.0:
		_stop -= dt
		return
	_at = minf(_at + dt * SimStory.FULL / RUN_TIME, _story.ends)
	# The clock never runs past what it stops for.
	while _next < _story.moments.size() and _story.moments[_next].at <= _at:
		var it: SimStory.Moment = _story.moments[_next]
		_next += 1
		_tell(it)
		if it.kind == SimStory.Kind.GOAL:
			_at = it.at
			_stop = _goal_stop
			break
	_write_clock()
	if _at >= _story.ends and _next >= _story.moments.size() and _stop <= 0.0:
		_finish()


func _write_clock() -> void:
	_period.text = SimStory.period_words(minf(_at, _story.ends))
	_clock.text = SimStory.clock_words(_at)
	_done.size.x = _track.size.x * _at / _story.ends


func _tell(it: SimStory.Moment, quiet: bool = false) -> void:
	var game: Season.Game = _games[0]
	var kit: TeamData = League.club(game.clubs[it.side])
	var ours: bool = game.clubs[it.side] == _club
	var goal: bool = it.kind == SimStory.Kind.GOAL
	if goal:
		_score[it.side] += 1
		_write_score()
		_numbers[it.side].scale = Vector2.ONE * (1.0 if quiet else 1.5)
		var dot: TextureRect = UiKit.picture(_dots, kit.crest, Rect2(_track.position.x + _track.size.x * it.at / _story.ends - 24, 500, 48, 48))
		dot.modulate.a = 1.0
		_write_scorers()
	if quiet:
		return
	_banner_words.text = "Goal!" if goal else SimStory.SAYS[it.kind]
	_banner_who.text = it.who if it.kind != SimStory.Kind.FIGHT else "%s drops the gloves" % it.who
	_banner.add_theme_stylebox_override("panel", UiKit.panel(kit.brand_colour.darkened(0.25) if goal else UiKit.DARK))
	_banner.scale = Vector2.ONE * (1.35 if goal else 1.12)
	_banner.visible = true
	_pop = POP_TIME if goal else POP_TIME * 0.75
	match it.kind:
		SimStory.Kind.GOAL:
			heard.emit(kit.rink.horn if ours else "buzzer", 0.8 if ours else 0.35)
			heard.emit("cheer" if ours else "groan", 0.9)
		SimStory.Kind.SAVE:
			heard.emit("glove", 0.7)
			heard.emit("ooh", 0.5)
		SimStory.Kind.POST:
			heard.emit("post", 0.8)
		SimStory.Kind.HIT:
			heard.emit("hit_big", 0.8)
		SimStory.Kind.FIGHT:
			heard.emit("punch", 0.9)


func _write_score() -> void:
	for side: int in 2:
		_numbers[side].text = str(_score[side])


## Under each team, who scored and when, one line for a man however many he got.
func _write_scorers() -> void:
	for side: int in 2:
		var men: Array[String] = []
		var when: Dictionary[String, PackedStringArray] = {}
		for i: int in _next:
			var it: SimStory.Moment = _story.moments[i]
			if it.kind != SimStory.Kind.GOAL or it.side != side:
				continue
			if it.who not in men:
				men.append(it.who)
				when[it.who] = PackedStringArray()
			when[it.who].append("OT" if it.at > SimStory.FULL else "%d'" % ceili(it.at))
		var lines := PackedStringArray()
		for man: String in men.slice(0, SCORERS):
			lines.append("%s  %s" % [man, ", ".join(when[man])])
		_scorers[side].text = "\n".join(lines)


func _run_games(dt: float) -> void:
	_game_time += dt
	var known: bool = _game_time >= _each * ROLLING
	if known and _clock.text == "":
		_show_result(_which)
	elif not known:
		# Numbers spin until the score is known.
		for side: int in 2:
			_numbers[side].text = str(randi_range(0, 7))
	if _game_time < _each:
		return
	if _which + 1 < _games.size():
		_set_game(_which + 1)
	else:
		_finish()


func _won(game: Season.Game) -> bool:
	return game.winner() == _teams.get(game, _club)


func _show_result(which: int) -> void:
	var game: Season.Game = _games[which]
	var won: bool = _won(game)
	_score = game.score
	_write_score()
	for side: int in 2:
		var best: bool = game.clubs[side] == game.winner()
		_numbers[side].scale = Vector2.ONE * (1.3 if best else 1.0)
		_numbers[side].modulate.a = 1.0 if best else 0.55
	_clock.text = ("Win" if won else "Loss") + (" in OT" if game.late else "")
	_mark(which, won)
	heard.emit("cheer" if won else "groan", 0.5)


## A green or red block for every game along the line.
func _mark(which: int, won: bool) -> void:
	var step: float = _track.size.x / _games.size()
	var wide: float = minf(step - 3.0, 60.0)
	var block := ColorRect.new()
	block.color = UiKit.GREEN if won else UiKit.RED
	block.position = Vector2(_track.position.x + step * (which + 0.5) - wide * 0.5, 506)
	block.size = Vector2(wide, 36)
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.add_child(block)


## Everything as it ended, however far the show had come.
func _finish() -> void:
	if _over:
		return
	_over = true
	name_keys()
	if _story != null:
		while _next < _story.moments.size():
			_next += 1
			_tell(_story.moments[_next - 1], true)
		_at = _story.ends
		_write_clock()
		_clock.text = "Final" + (" in OT" if _games[0].late else "")
		_period.text = ""
		_pop = minf(_pop, 0.3)
		for side: int in 2:
			_numbers[side].modulate.a = 1.0 if _games[0].clubs[side] == _games[0].winner() else 0.55
		heard.emit("cheer" if _won(_games[0]) else "groan", 0.6)
		return
	for child: Node in _dots.get_children():
		_dots.remove_child(child)
		child.queue_free()
	var tally := Vector3i.ZERO
	for i: int in _games.size():
		var won: bool = _won(_games[i])
		_mark(i, won)
		tally += Vector3i(int(won), int(not won and not _games[i].late), int(not won and _games[i].late))
	_show_last()
	var lines: Array[Season.Line] = _season.table()
	var place: int = Season.place_of(_club, lines)
	_tally.text = "%d won, %d lost%s" % [tally.x, tally.y, ", %d lost in overtime" % tally.z if tally.z > 0 else ""]
	if not _season.in_playoffs():
		_tally.text += "\nNow %s, %s in the table" % [lines[place].record(), SeasonPage._order(place + 1)]
	_done.size.x = 0.0


func _show_last() -> void:
	_set_game(_games.size() - 1)
	var game: Season.Game = _games.back()
	_score = game.score
	_write_score()
	for side: int in 2:
		_numbers[side].modulate.a = 1.0 if game.clubs[side] == game.winner() else 0.55
	_clock.text = ("Win" if _won(game) else "Loss") + (" in OT" if game.late else "")
	_period.text = "Last game"


## The controller was picked up, or put down.
func name_keys() -> void:
	_hint.text = Keys.fill("{skip} to go on" if _over else "{skip} to skip")


## To the end of the show, or out of it. Any click or key.
func push() -> void:
	# The second half of a double click is not meant for this.
	if Time.get_ticks_msec() - _pushed_at < DOUBLE_MSEC:
		return
	_pushed_at = Time.get_ticks_msec()
	if not _over:
		_finish()
		return
	shut()
	finished.emit()


func shut() -> void:
	visible = false
	set_process(false)
	_photo.texture = null


func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		push()
