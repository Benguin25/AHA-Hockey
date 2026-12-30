class_name NightPage
extends SeasonPage
## The tournament or season you play with friends: the same screen as your own, with what
## everybody is up to. Only the host skips games and starts the ones that are played online.

## Your game against the computer, or one the host starts for everybody in it.
signal game_wanted(game: int)
signal ready_wanted

enum Does { NOTHING, PLAY, START, WATCH, READY, NOT_READY, WAIT }

const PERSON := Vector2(262, 72)
const PEOPLE_TOP: float = 200.0

var night: Night
var _link: Link
var _does: Does = Does.NOTHING
var _game: int = -1
## What is on the screen, so it is only drawn again when something is different.
var _drawn: Array = []


func hosting() -> bool:
	return _link is HostLink


func open_night(link: Link) -> void:
	_link = link
	night = link.night
	_drawn = []
	open(night.season)


## Something was heard. The screen stays on whatever he is looking at.
func hear() -> void:
	if _link == null or _link.night == null or _link.night.season == null:
		return
	night = _link.night
	var day: int = season.next_day()
	season = night.season
	if day != season.next_day():
		_look_ahead()
	refresh()


## Who is in which game, and what he can do about it.
func _decide() -> void:
	_does = Does.NOTHING
	var me: int = _link.myself.place
	_game = night.game_of(night.club_of(me))
	var left: Array[int] = night.to_play()
	if _game >= 0 and _game in left:
		if not night.is_online(_game):
			_does = Does.PLAY
		elif hosting():
			_does = Does.START if _are_ready(_game) else Does.WAIT
		else:
			_does = Does.NOT_READY if _link.myself.stage == Link.Stage.READY else Does.READY
		return
	if not hosting():
		return
	for game: int in night.online_games():
		if _are_ready(game):
			_game = game
			_does = Does.WATCH
			return


## Everybody in it is back here and has pressed Ready. The host presses Start.
func _are_ready(game: int) -> bool:
	for man: Night.Man in night.players_of(game):
		if man.place > 0 and not _link.people.any(func(who: Person) -> bool: return who.place == man.place and who.stage == Link.Stage.READY):
			return false
	return true


func _press_play() -> void:
	match _does:
		Does.PLAY, Does.START, Does.WATCH:
			game_wanted.emit(_game)
		Does.READY, Does.NOT_READY:
			ready_wanted.emit()


func refresh() -> void:
	if _link == null:
		return
	_decide()
	var now: Array = [season, season.next_day(), view, _month, count, _does, _game, _status(), hosting(), night.results.size()]
	for who: Person in _link.people:
		now.append(_words_of(who))
	if now == _drawn:
		return
	_drawn = now
	super.refresh()
	_play.visible = _does != Does.NOTHING
	_play.text = ["", "Play", "Start", "Watch their game", "Ready", "Not ready", "Start"][_does]
	_play.modulate.a = 0.4 if _does == Does.WAIT else 1.0
	# Nobody's game may be skipped behind his back.
	var can_skip: bool = hosting() and not season.is_over() and (not night.own or night.to_play().is_empty())
	for button: Button in [_sim, _less, _more]:
		button.visible = can_skip
	_new.visible = hosting()
	_rules.visible = hosting()
	if season.is_cup:
		_draw_people()
	_ring.refresh(_first())


func _first() -> Button:
	return _play if _play.visible else _sim if _sim.visible else _back


func _skip_words() -> String:
	return super._skip_words() if hosting() and not (night.own and not night.to_play().is_empty()) else ""


func _last_words() -> String:
	return _status()


## What everybody is waiting for.
func _status() -> String:
	if season.is_over():
		return ""
	var me: int = _link.myself.place
	var busy := PackedStringArray()
	var slow := PackedStringArray()
	for game: int in night.to_play():
		for man: Night.Man in night.players_of(game):
			if man.place == me:
				continue
			if not night.is_online(game) or man.away:
				busy.append(Menu.plain(man.name))
			elif _link.people.any(func(who: Person) -> bool: return who.place == man.place and man.place > 0 and who.stage != Link.Stage.READY):
				slow.append(Menu.plain(man.name))
	match _does:
		Does.READY:
			return "Press Ready when you are set."
		Does.NOT_READY:
			return "Waiting for %s to start." % Menu.plain(_link.people[0].title())
		Does.WAIT:
			return "Waiting for %s to press Ready." % Link.list_names(slow)
		Does.PLAY:
			return "You play the computer at your own PC."
		Does.START, Does.WATCH:
			return ""
	var game: int = night.game_of(night.club_of(me))
	var words: String = ""
	if night.results.has(game):
		var score: Vector3i = night.results[game]
		var ours: int = score.x if season.games[game].clubs.x == season.club else score.y
		words = "You %s %d-%d. " % ["won" if ours == maxi(score.x, score.y) else "lost", maxi(score.x, score.y), mini(score.x, score.y)]
	if not busy.is_empty():
		return words + "Waiting for %s." % Link.list_names(busy)
	if not slow.is_empty():
		return words + "Next: %s." % Link.list_names(slow)
	return words + ("Skip ahead to see who wins." if hosting() else "Waiting for the host.")


## One word about somebody, for under his name.
func _words_of(who: Person) -> String:
	var man: Night.Man = night.man_at(who.place)
	if man == null or man.club == Night.NOBODY:
		return "Watching"
	if who.stage in [Link.Stage.PLAYING, Link.Stage.RESULTS] or man.away:
		return "Playing"
	var game: int = night.game_of(night.club_of(who.place))
	if game < 0:
		return "Champion!" if season.champion() == night.club_of(who.place) else "Out"
	if night.results.has(game):
		return "Done"
	if not night.is_online(game):
		return "To play"
	return "Ready" if who.stage == Link.Stage.READY or who.place == 0 else "Not ready"


## Over the bracket: who has which team.
func _draw_people() -> void:
	for i: int in _link.people.size():
		var who: Person = _link.people[i]
		var box := Rect2(Vector2(RIGHT + i * (PERSON.x + 5), PEOPLE_TOP), PERSON)
		var club: int = night.club_of(who.place)
		var words: String = _words_of(who)
		UiKit.plate(_sheet, box, Color(UiKit.ICE, 0.35) if who == _link.myself else Color(1, 1, 1, 0.08), 0.0)
		if club != Night.NOBODY:
			UiKit.picture(_sheet, League.club(club).crest, Rect2(box.position + Vector2(8, 8), Vector2(56, 56)))
		UiKit.shrink(_say(Menu.plain(who.title()), 34, Rect2(box.position + Vector2(74, 0), Vector2(184, 42)), Color.WHITE, UiKit.HEAVY), 180, 34)
		_say(words, 27, Rect2(box.position + Vector2(74, 36), Vector2(184, 34)), UiKit.GREEN if words in ["Ready", "Done", "Champion!"] else UiKit.SOFT)
