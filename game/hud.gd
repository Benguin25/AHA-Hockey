class_name Hud
extends CanvasLayer
## What is on screen during play: score bug, your player's plate, short calls,
## the goal banner, the period break and the first-game hints.

const CALL_TIME: float = 0.8
## The words when a period ends stay this long.
const END_TIME: float = 1.9
const BANNER_TIME: float = 3.2
const FIGHT_WIDE: float = 480.0
const OFFER_WIDE: float = 640.0
const HOLD_WIDE: float = 660.0
## What to call a stop, if it is not just a whistle.
const WHISTLES: Dictionary[String, String] = {"offside": "OFFSIDE", "icing": "ICING", "glass": "BROKEN GLASS", "injury": "INJURY", "fight": "GLOVES OFF",
	"over_glass": "OVER THE GLASS", "over_bench": "INTO THE BENCH"}
## From one plate to the one above it.
const PLATE_STEP: float = 92.0
const POWER_WIDE: float = 320.0
## In the order of Powers.Kind.
const POWER_WORDS: Array[String] = ["", "MEGA SLAP SHOT", "SUPER SPEED", "INVINCIBLE", "GIANT", "TINY GOALIE"]
## How big the plates are with three or four people here.
const CROWD_PLATE: float = 0.75
const DRAW_WIDE: float = 760.0
const DRAW_RESULT: float = 1.1
const TUTORIAL: Array[Array] = [
	["{skate}", "to skate. {hold_sprint} to sprint"],
	["{pass_puck}", "on a teammate to pass"],
	["{shoot}", "to shoot. Point at a corner of the net, or past it"],
	["{shoot}", "near an opponent to hit him. {stick_move} pokes the puck away"],
	["{pause}", "to pause. Every control is listed there, and can be changed"],
]


## The arrow over your player, with a bar while a shot is charging.
class Marker:
	extends Control
	var at := Vector2.ZERO
	var charge: float = 0.0
	var tint := Color.WHITE
	## Who it is, when there are more of you.
	var words: String = ""
	var _font: Font = load(UiKit.HEAVY) as Font

	func _draw() -> void:
		var view: Rect2 = get_viewport_rect().grow(-46.0)
		var spot: Vector2 = at.clamp(view.position, view.end)
		# Off the screen it slides along the edge and points at him.
		var turn: float = 0.0 if spot.distance_to(at) < 1.0 else (at - spot).angle() - PI * 0.5
		draw_set_transform(spot, turn)
		draw_colored_polygon(PackedVector2Array([Vector2(-19, -28), Vector2(19, -28), Vector2(0, 0)]), Color(0.01, 0.02, 0.05, 0.75))
		draw_colored_polygon(PackedVector2Array([Vector2(-13, -25), Vector2(13, -25), Vector2(0, -6)]), tint)
		draw_set_transform(spot, 0.0)
		if words != "":
			draw_string_outline(_font, Vector2(-40, -52 if charge > 0.02 else -32), words, HORIZONTAL_ALIGNMENT_CENTER, 80, 30, 10, Color(0.01, 0.02, 0.05, 0.85))
			draw_string(_font, Vector2(-40, -52 if charge > 0.02 else -32), words, HORIZONTAL_ALIGNMENT_CENTER, 80, 30, tint)
		if charge > 0.02:
			draw_rect(Rect2(-42, -46, 84, 12), Color(0.01, 0.02, 0.05, 0.85))
			draw_rect(Rect2(-39, -43, 78 * charge, 6), UiKit.GOLD.lerp(Color(1.0, 0.25, 0.12), charge))


## A team's powerup: how full it is, or what it is.
class PowerBar:
	extends RefCounted
	var box: Control
	var fill: Panel
	var full: Panel
	var name: Label


## The name and stamina of somebody else at this PC, in a corner, and the mark over his head.
class Plate:
	extends RefCounted
	var marker: Marker
	var tint: Color
	## In the right corner, and how many are below it there.
	var right: bool = true
	var above: int = 0
	var box: Control
	var colour: Panel
	var name: Label
	var number: Label
	var stamina: Panel


## Online: who somebody else is, over his head.
class NameTag:
	extends RefCounted
	var words: String
	var colour: Color
	var at: Vector2

	func _init(p_words: String, p_colour: Color, p_at: Vector2) -> void:
		words = p_words
		colour = p_colour
		at = p_at


class NameTags:
	extends Control
	const LETTERS: int = 22
	var tags: Array[NameTag] = []
	var _font: Font = load(UiKit.HEAVY) as Font

	func _draw() -> void:
		for tag: NameTag in tags:
			var wide: float = _font.get_string_size(tag.words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x
			var box := Rect2(tag.at + Vector2(-wide * 0.5 - 9.0, -30.0), Vector2(wide + 18.0, 28.0))
			draw_rect(box, Color(tag.colour, 0.85))
			draw_string(_font, box.position + Vector2(9.0, 22.0), tag.words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, Color.WHITE)


var tutorial: bool = false
## Online: the ping, and anything your friend is doing that holds up the game.
var ping: float = -1.0
var waiting_for: String = ""
var line: LineQuality.Level = LineQuality.Level.GOOD
var _ping_box: Control
var _ping_text: Label
var _wait: Control
var _notice: String = ""
var _notice_low: bool = false
var _foul: Control
var _foul_named: bool = false
var _hold: Control
var _hold_is_glove: bool = true
var _hold_time: Panel
var _hold_text: Label
var _notice_left: float = 0.0
var _wait_text: Label

var _bug: Control
var _scores: Array[Label] = []
var _shot_counts: Array[Label] = []
var _clock: Label
var _period: Label
## Everybody at this PC when there are more of them, or nobody.
var _locals: Array[LocalPlayer] = []
## Everybody but the first.
var _plates: Array[Plate] = []
## Whose goalie the sign is about, and who picks a celly.
var _hold_team: int = 0
var _celly_who: int = 0
var _plate: Control
var _plate_name: Label
var _plate_number: Label
var _plate_colour: Panel
var _stamina: Panel
var _call: Control
var _call_text: Label
## Your own faceoff: what to do, and how it went.
var _draw_box: Control
var _draw_plate: Panel
var _draw_big: Label
var _draw_small: Label
var _draw_shown: String = ""
var _drew_early: bool = false
var _drawing: bool = false
var _draw_left: float = 0.0
var _call_left: float = 0.0
## The last seconds of a period, and then the words for the end of it.
var _count: Control
var _count_text: Label
var _end_left: float = 0.0
## The table with the numbers comes this much later, so you see it end first.
var _call_kept: bool = false
var _banner: Control
var _banner_left: float = 0.0
var _title: Control
var _practice_line: Label
var _practice: bool = false
var _marker := Marker.new()
var _names := NameTags.new()
var chirp := ChirpBubble.new()
var _hint: Control
var _hint_key: Label
var _hint_text: Label
var _hint_at: int = 0
var _lesson: Control
var _hint_time: float = 0.0
var _root: Control
## Under the clock: who is a man up and for how long, or that a call is coming.
var _advantage: Control
var _advantage_text: Label
var _advantage_plates: Array[Panel] = []
var _tries: Control
var _replay: Control
var _fight: Control
## Which keys celebrate, until he has picked one.
## Which four are on the keys, as Celly.Kind.
var cellies: Array[int] = [1, 2, 3, 4]
## The cards are shooters and not cellies.
var asks_shooter: bool = false
## A person is the referee: no player is yours, and your grade is where his plate would be.
var refs: bool = false
var asks_call: bool = false
var _call_title: String = ""
var _call_names: Array[String] = []
var _ref_box: Control
var _ref_letter: Label
var _ref_counts: Label
var _ref_note: Label
var _ref_note_left: float = 0.0
var _ref_note_plate: Panel
var _shooters: Array[String] = []
var _celly: Control
var _celly_left: Panel
var _celly_wide: float = 0.0
## Both men's health and breath, and what the fight sign was last built for.
var _fight_bars: Array[Panel] = []
var _fight_text: Label
var _fight_time: Panel
var _fight_shown: String = ""
var _powers: Array[PowerBar] = []
var _tries_shown: int = -1


func build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_names.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_names)
	_root.add_child(chirp)
	_root.add_child(_marker)


## Several people share this screen: each one's name over his head, and a plate for each. Nobody: it is yours alone.
func share(who: Array[LocalPlayer]) -> void:
	_locals = who
	_marker.words = "P1" if _is_shared() else ""
	for plate: Plate in _plates:
		plate.box.queue_free()
		plate.marker.queue_free()
	_plates.clear()
	if not _is_shared():
		return
	_put_number(_plate, 0, 320.0)
	for i: int in range(1, _locals.size()):
		_plates.append(_build_other(i))


## The colour of the first one here: his controller's, or blue if he is alone.
func _first_colour() -> Color:
	return LocalPlayer.COLOURS[_locals[0].colour] if _is_shared() else UiKit.ICE


func _is_shared() -> bool:
	return _locals.size() > 1


func _is_versus() -> bool:
	return _is_shared() and _first_of(1) >= 0


## The first one here who plays for this team, or -1.
func _first_of(team: int) -> int:
	for i: int in _locals.size():
		if _locals[i].seat.team == team:
			return i
	return -1


func _all_of(team: int) -> Array[int]:
	return Array(range(_locals.size()).filter(func(i: int) -> bool: return _locals[i].seat.team == team), TYPE_INT, "", null)


## Whoever plays this man in a fight, or else the first of his team, who can say yes for him.
func _fighter(man: Fight.Man, team: int) -> int:
	for i: int in _locals.size():
		if _locals[i].seat.skater == man.id:
			return i
	return maxi(_first_of(team), 0)


## A line with keys in it, for one of the people here.
func _for(who: int, words: String) -> String:
	if not _is_shared():
		return Keys.fill(words)
	var before: Array = [Pad.on, Pad.make]
	Pad.on = _locals[who].keys.on_pad()
	if _locals[who].keys.only >= 0:
		Pad.make = Pad.make_of(_locals[who].keys.only)
	var filled: String = Keys.fill(words)
	Pad.on = before[0]
	Pad.make = before[1]
	return filled


## The same for several at once: said once if they press the same thing.
func _for_each(who: Array[int], words: String) -> String:
	if not _is_shared():
		return _for(0, words)
	var press: Dictionary[String, String] = {}
	for i: int in who:
		var said: String = _for(i, words)
		press[said] = press.get(said, "") + "P%d " % (i + 1)
	if press.size() == 1:
		return press.keys()[0]
	var parts: Array[String] = []
	for said: String in press:
		parts.append("%s: %s" % [press[said].strip_edges(), said])
	return "     ".join(parts)


func _is_bare(s: SkaterState) -> bool:
	return s.stickless and s.stun_left == 0.0 and s.place == SkaterState.Place.ICE


## Our goalie has the puck: what to press, and how long until he covers it.
func _show_hold(sim: MatchSim, me: SkaterState) -> void:
	var team: int = sim.held_by if _is_versus() and sim.held_by >= 0 else 0
	if team != _hold_team:
		_hold_team = team
		show_keys()
	var glove: bool = sim.held_by == team and sim.shifts == null
	_hold.visible = (glove or _is_bare(me) or _locals.any(func(one: LocalPlayer) -> bool: return _is_bare(one.me()))) and sim.phase == MatchSim.Phase.PLAY
	_hold_time.visible = glove
	if _hold.visible and glove != _hold_is_glove:
		_hold_is_glove = glove
		show_keys()
	if _hold.visible:
		_hold.position = Vector2(_middle(), _bottom() - 200.0)
		_hold_time.size.x = maxf(HOLD_WIDE * clampf(1.0 - sim.goalies[team].hold_clock / sim.tuning.goalie_hold_time, 0.0, 1.0), 1.0)


## Everything with team colours on it is drawn again for each match.
func new_match(practice: bool) -> void:
	_practice = practice
	for child: Node in _root.get_children():
		if child != _marker and child != _names and child != chirp:
			child.queue_free()
	_plates.clear()
	_notice_left = 0.0
	_scores.clear()
	_shot_counts.clear()
	_build_bug()
	_build_plate()
	_ping_box = _group(Vector2.ZERO)
	UiKit.plate(_ping_box, Rect2(0, 24, 280, 44), UiKit.DARK)
	_ping_text = UiKit.placed(_ping_box, "", 28, Rect2(0, 24, 280, 44), Color.WHITE, UiKit.BOLD)
	_wait = _group(Vector2.ZERO)
	UiKit.plate(_wait, Rect2(-420, 0, 840, 74), UiKit.DARK)
	_wait_text = UiKit.placed(_wait, "", 44, Rect2(-420, 0, 840, 74), Color.WHITE, UiKit.HEAVY)
	_call = _group(Vector2(0, 0))
	UiKit.plate(_call, Rect2(-170, 0, 340, 58), UiKit.DARK)
	UiKit.plate(_call, Rect2(-176, 0, 12, 58), UiKit.ICE)
	_call_text = UiKit.placed(_call, "", 42, Rect2(-170, 0, 340, 58), Color.WHITE, UiKit.HEAVY)
	_draw_box = _group(Vector2.ZERO)
	_draw_plate = UiKit.plate(_draw_box, Rect2(-DRAW_WIDE * 0.5, 0, DRAW_WIDE, 150), UiKit.DARK)
	_draw_big = UiKit.placed(_draw_box, "", 84, Rect2(-DRAW_WIDE * 0.5, 4, DRAW_WIDE, 96), Color.WHITE, UiKit.HEAVY)
	_draw_small = UiKit.placed(_draw_box, "", 38, Rect2(-DRAW_WIDE * 0.5, 94, DRAW_WIDE, 48), Color.WHITE, UiKit.BOLD)
	_draw_box.visible = false
	_draw_shown = ""
	_drawing = false
	_draw_left = 0.0
	_hint = _group(Vector2.ZERO)
	UiKit.plate(_hint, Rect2(-470, 0, 940, 62), UiKit.DARK)
	_hint_key = UiKit.placed(_hint, "", 36, Rect2(-450, 0, 230, 62), UiKit.GOLD, UiKit.HEAVY)
	_hint_text = UiKit.placed(_hint, "", 32, Rect2(-210, 0, 650, 62), Color.WHITE, UiKit.LIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	_lesson = _group(Vector2.ZERO)
	_banner = _group(Vector2.ZERO)
	_count = _group(Vector2.ZERO)
	_count_text = UiKit.placed(_count, "", 200, Rect2(-600, -130, 1200, 260), Color.WHITE, UiKit.HEAVY)
	_count_text.pivot_offset = Vector2(600, 130)
	# White on ice needs an edge.
	_count_text.add_theme_color_override(&"font_outline_color", UiKit.INK)
	_count_text.add_theme_constant_override(&"outline_size", 26)
	_count.visible = false
	_end_left = 0.0
	_title = _group(Vector2.ZERO)
	_banner_left = 0.0
	_call_left = 0.0
	_hint_at = 0
	_hint_time = 0.0
	_tries = _group(Vector2.ZERO)
	_tries_shown = -1
	_fight = _group(Vector2.ZERO)
	_celly = _group(Vector2.ZERO)
	_fight_shown = ""
	_foul = _group(Vector2.ZERO)
	_foul_named = false
	_hold = _group(Vector2.ZERO)
	UiKit.plate(_hold, Rect2(-HOLD_WIDE * 0.5 - 16, 0, HOLD_WIDE + 32, 76), UiKit.DARK)
	_hold_text = UiKit.placed(_hold, "", 36, Rect2(-HOLD_WIDE * 0.5, 0, HOLD_WIDE, 54), UiKit.GOLD, UiKit.HEAVY)
	_hold_time = UiKit.plate(_hold, Rect2(-HOLD_WIDE * 0.5, 56, HOLD_WIDE, 10), UiKit.GOLD)
	_hold.visible = false
	show_keys()
	_replay = _group(Vector2(60, 44))
	UiKit.plate(_replay, Rect2(0, 0, 230, 64), UiKit.DARK)
	UiKit.plate(_replay, Rect2(-8, 0, 14, 64), UiKit.GOLD)
	UiKit.placed(_replay, "REPLAY", 46, Rect2(0, 0, 230, 64), Color.WHITE, UiKit.HEAVY)
	_build_ref_box()
	for part: Control in [_call, _hint, _banner, _title, _replay, _foul]:
		part.visible = false
	_bug.visible = not practice
	_practice_line.visible = practice


## The names of the keys, for whatever is not written anew every time. Call when they change.
func show_keys() -> void:
	if _hold == null:
		return
	if asks_call:
		ask_call(_call_title, _call_names)
		return
	var whose: Array[int] = _all_of(_hold_team if _is_versus() else 0)
	_hold_text.text = (("Your" if not _is_versus() else "P%d's" % (whose[0] + 1) if whose.size() == 1 else League.team(_hold_team).nickname) + " goalie has it.  " \
		+ _for_each(whose, "{pass_puck} to pass")).to_upper() if _hold_is_glove else "No stick!  Get it off the ice or at your bench"
	_fit(_hold_text, HOLD_WIDE, 36)
	_fight_shown = ""
	if _celly.get_child_count() > 0:
		if asks_shooter:
			ask_shooter(_shooters, _celly_who)
		else:
			ask_celly(true, _celly_who)


func show_names(tags: Array[NameTag]) -> void:
	if tags.is_empty() and _names.tags.is_empty():
		return
	_names.tags = tags
	_names.queue_redraw()


## Only the score bug and banners stay up while another camera is showing.
func set_playing(on: bool, keep_bug: bool = false) -> void:
	_plate.visible = on and not refs
	_marker.visible = on and not refs
	_ref_box.visible = on and refs
	for plate: Plate in _plates:
		plate.marker.visible = on
		plate.box.visible = on
	_bug.visible = (on or keep_bug) and not _practice
	_tries.visible = on


## The corner sign during a replay.
## A foul has its name on it, and who did it.
func show_replay(on: bool) -> void:
	_replay.visible = on
	_foul.visible = on and _foul_named
	if on:
		_end_left = 0.0
		_banner_left = 0.0
		_call_left = 0.0


## Time jumps ahead: nothing from before is news any more.
func forget_news() -> void:
	_end_left = 0.0
	_banner_left = 0.0
	_call_left = 0.0


func name_foul(foul: String, id: int, sim: MatchSim) -> void:
	name_clip(foul.replace("_", " ").to_upper(), id, sim)


## What this replay shows, and who did it. No words, no sign.
func name_clip(words: String, id: int, sim: MatchSim) -> void:
	_clear(_foul)
	_foul_named = words != ""
	if not _foul_named:
		return
	var kit: TeamData = League.team(sim.skaters[id].team)
	var who: int = sim.roster_spot(id)
	var y: float = _bottom() - 210.0
	UiKit.plate(_foul, Rect2(90, y, 700, 96), kit.brand_colour)
	UiKit.plate(_foul, Rect2(764, y, 22, 96), UiKit.GOLD)
	UiKit.placed(_foul, words, 66, Rect2(120, y, 640, 96), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.plate(_foul, Rect2(74, y + 104, 520, 56), UiKit.DARK)
	UiKit.placed(_foul, "#%d  %s" % [kit.player_numbers[who], kit.player_names[who]], 42, Rect2(104, y + 104, 480, 56), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)


## Who is playing who, along the bottom of the intro.
func show_title(on: bool, level: String = "") -> void:
	_title.visible = on
	if not on:
		return
	_clear(_title)
	var middle: float = _middle()
	var y: float = _bottom() - 250.0
	for i: int in 2:
		var kit: TeamData = League.team(i)
		var x: float = middle + (-650.0 if i == 0 else 60.0)
		UiKit.plate(_title, Rect2(x, y, 590, 130), kit.brand_colour)
		UiKit.picture(_title, kit.crest, Rect2(x + (24 if i == 0 else 440), y + 5, 120, 120))
		var side: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		var from: float = x + (165 if i == 0 else 25)
		UiKit.placed(_title, kit.city.to_upper(), 32, Rect2(from, y + 14, 400, 36), UiKit.SOFT, UiKit.BOLD, side)
		UiKit.placed(_title, kit.nickname.to_upper(), 74, Rect2(from, y + 42, 400, 78), Color.WHITE, UiKit.HEAVY, side)
	UiKit.placed(_title, "VS", 60, Rect2(middle - 60, y, 120, 130), UiKit.GOLD, UiKit.HEAVY)
	UiKit.plate(_title, Rect2(middle - 650, y + 138, 1300, 44), UiKit.DARK)
	UiKit.placed(_title, level.to_upper(), 28, Rect2(middle - 650, y + 138, 1300, 44), UiKit.SOFT)


func on_event(e: SimEvent, sim: MatchSim, stats: MatchStats) -> void:
	if refs:
		_on_ref_event(e)
		if e.type == SimEvent.FACEOFF_WON:
			return
	match e.type:
		SimEvent.GOAL:
			if _practice or e.detail == "shootout":
				_say("GOAL", 1.2, true)
			else:
				_show_goal(e, sim)
		SimEvent.SAVE:
			_say("SAVE", CALL_TIME)
		SimEvent.POST:
			_say("POST", CALL_TIME)
		SimEvent.HIT:
			if e.flattened():
				_say("HUGE HIT" if e.detail == "smash" else "CROSS-CHECK" if e.detail == "cross" else "BIG HIT", CALL_TIME)
		SimEvent.GLASS_BREAK:
			_say("THROUGH THE GLASS" if e.skater >= 0 else "BROKEN GLASS", 1.6)
		SimEvent.OVER_BOARDS:
			_say("INTO THE BENCH" if e.detail == "bench" else "OVER THE BOARDS", 1.6)
		SimEvent.GOALIE_DOWN:
			_say("GOALIE DOWN", 1.4)
		SimEvent.INJURY, SimEvent.SUBSTITUTE:
			_show_hurt(e, sim)
		SimEvent.FIGHT_OFFER:
			if e.detail == "no":
				_say("HE SKATES AWAY", 1.5, true)
		SimEvent.FIGHT_START:
			_say("FIGHT!", 1.2, true)
		SimEvent.FIGHT_OVER:
			_show_winner(e, sim)
		SimEvent.FREEZE, SimEvent.WHISTLE:
			_say(WHISTLES.get(e.detail, "WHISTLE"), minf(sim.tuning.freeze_pause, 1.6), e.detail != "")
		SimEvent.PENALTY:
			_show_penalty(e, sim)
		SimEvent.SOLO_SET:
			_banner_left = 0.0
			_say("SHOOTOUT" if e.detail == "shootout" else "PENALTY SHOT", sim.tuning.solo_wait, true)
		SimEvent.SOLO_DONE:
			if e.detail == "missed":
				_say("NO GOAL", 1.2, true)
		SimEvent.TURN_SET:
			_banner_left = 0.0
			_say(League.team(e.team).short_name + " ATTACKS" if _is_versus() else "YOUR PUCK. SCORE!" if e.team == 0 else "STOP HIM!", sim.tuning.solo_wait + 0.4, true)
		SimEvent.TURN_DONE:
			if e.detail != "scored":
				_say(TURN_WORDS[e.detail], sim.tuning.solo_pause, true)
		SimEvent.FACEOFF_SET:
			_end_left = 0.0
			_banner_left = 0.0
			_say("FACEOFF", sim.tuning.faceoff_wait_max + 1.2, true)
		SimEvent.FACEOFF_WON:
			if _drawing:
				_draw_left = DRAW_RESULT
				if _is_versus():
					_show_draw("%s WON IT" % _locals[_first_of(e.team)].title(), "First to press after the drop", UiKit.GREEN)
				elif e.team == 0:
					_show_draw("YOU WON IT", "Good timing", UiKit.GREEN)
				else:
					_show_draw("YOU LOST IT", "You pressed before the drop" if _drew_early else _press_draw() + " sooner", UiKit.RED)
			else:
				_say("DRAW WON" if e.team == 0 else "DRAW LOST", CALL_TIME, true)
		SimEvent.GOALIE_CALL:
			var whose: String = "GOALIE" if e.team == 0 and not _is_versus() and not refs else League.team(e.team).short_name + " GOALIE"
			_say(whose + (" PULLED" if e.power > 0.0 else " BACK IN"), CALL_TIME, true)
		SimEvent.PERIOD_END:
			_count_text.text = "END OF " + period_name(sim)
			_count_text.modulate = Color.WHITE
			_end_left = END_TIME
		SimEvent.GAME_END:
			_end_left = 0.0


## Why a turn in a duel is over.
const TURN_WORDS: Dictionary[String, String] = {"saved": "SAVED", "cleared": "CLEARED", "time": "TIME IS UP", "out": "OUT OF PLAY"}


static func clock_text(sim: MatchSim) -> String:
	if sim.config.mode == MatchConfig.Mode.SHOOTOUT:
		return ""
	var seconds: int = ceili(sim.clock)
	return "%d:%02d" % [seconds / 60, seconds % 60]


## The last ten seconds: tenths on the clock. The last five: big numbers low in the picture as well.
func _show_count(sim: MatchSim) -> void:
	var close: bool = sim.clock > 0.0 and sim.clock <= MatchSim.COUNTED and sim.solo == null and sim.config.first_to == 0
	_clock.text = "%.1f" % (ceilf(sim.clock * 10.0) / 10.0) if close else clock_text(sim)
	_clock.modulate = UiKit.RED.lightened(0.2) if close else Color.WHITE
	if _end_left > 0.0:
		return
	var second: int = sim.last_second()
	_count.visible = second > 0
	if second == 0:
		return
	var gone: float = second - sim.clock
	_count.position = Vector2(_middle(), _bottom() - 250.0)
	_count_text.text = str(second)
	_count_text.modulate = Color(UiKit.RED.lightened(0.15) if second <= 3 else Color.WHITE, 0.85 * (1.0 - smoothstep(0.55, 1.0, gone)))
	_count_text.scale = Vector2.ONE * ((1.0 if second <= 3 else 0.72) + 0.35 * smoothstep(0.18, 0.0, gone))


static func period_name(sim: MatchSim) -> String:
	if sim.config.first_to > 0:
		return "TO %d" % sim.config.first_to
	if sim.config.mode == MatchConfig.Mode.DUEL:
		return "1V1"
	if sim.shootout != null:
		return "SO"
	return "OT" if sim.is_overtime() else ["1ST", "2ND", "3RD"][sim.period - 1] if sim.period <= 3 else "%dTH" % sim.period


## The man the picture should follow after a goal.
static func scorer_of(e: SimEvent, sim: MatchSim) -> int:
	return Celly.scorer_of(sim, e.skater, e.team, e.pos)


## over_head is where your player's head is on the screen.
func show_state(s: SkaterState, sim: MatchSim, stats: MatchStats, over_head: Vector2, dt: float) -> void:
	if _practice:
		_practice_line.text = "PRACTICE     GOALS %d     SHOTS ON GOAL %d     R  GET A PUCK" % [sim.score[0], stats.on_goal[0]]
	else:
		for team: int in 2:
			_scores[team].text = str(sim.score[team])
			_shot_counts[team].text = str(stats.on_goal[team])
		_show_count(sim)
		_period.text = period_name(sim)
		_show_advantage(sim)
		_show_tries(sim)
	var kit: TeamData = League.team(s.team)
	var who: int = sim.roster_spot(s.id)
	_plate_name.text = kit.player_names[who]
	_plate_number.text = str(kit.player_numbers[who])
	_place_plate(_plate, false, 0)
	_plate.modulate.a = 0.0 if _banner.visible else 1.0
	_marker.visible = _plate.visible and s.place == SkaterState.Place.ICE
	_stamina.size.x = maxf(290.0 * s.stamina, 1.0)
	(_stamina.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(0.95, 0.24, 0.16) if s.winded else _first_colour()
	_marker.at = over_head
	_marker.charge = Shooting.slap_charge(s, sim.tuning)
	_marker.tint = _first_colour() if s.stamina > 0.0 else UiKit.SOFT
	_marker.queue_redraw()
	if not refs:
		_show_hold(sim, s)
		_show_power(sim)
	if refs:
		show_ref(sim.whistle, dt)
		return
	_teach(sim, s, dt)


## Runs on every frame, whichever camera is showing.
func tick(dt: float) -> void:
	_ping_box.visible = ping >= 0.0
	_ping_text.text = "%d MS   %s" % [roundi(ping), LineQuality.WORDS[line]]
	_ping_text.modulate = [UiKit.GREEN, UiKit.GOLD, UiKit.RED][line]
	_ping_box.position.x = _middle() * 2.0 - 310.0
	_notice_left -= dt
	_wait.visible = waiting_for != "" or _notice_left > 0.0 and not (_notice_low and (asks_celly() or refs and _banner.visible))
	var words: String = waiting_for if waiting_for != "" else _notice
	if words != _wait_text.text:
		_wait_text.text = words
		_fit(_wait_text, 800.0, 44)
	_wait.position = Vector2(_middle(), _bottom() - 110.0 if _notice_low and waiting_for == "" else _bottom() * 0.42)
	_call_left -= dt
	_call.visible = _call_left > 0.0 and not _banner.visible
	_call.position = Vector2(_middle(), 24.0)
	_end_left -= dt
	if _end_left > 0.0:
		_count.visible = true
		_count.position = Vector2(_middle(), _bottom() * 0.42)
		_count_text.scale = Vector2.ONE * (0.8 + 0.5 * smoothstep(0.25, 0.0, END_TIME - _end_left))
		_count_text.modulate.a = minf(_end_left / 0.3, 1.0)
	elif _count_text.text.length() > 2:
		_count.visible = false
	# The goal banner waits until he has picked his celebration.
	if not asks_celly():
		_banner_left -= dt
	_banner.visible = _banner_left > 0.0 and not asks_celly()
	if _banner.visible:
		# Slides in from the left and leaves the same way.
		var shown: float = minf(BANNER_TIME - _banner_left, _banner_left)
		_banner.position.x = -1500.0 * pow(1.0 - clampf(shown / 0.28, 0.0, 1.0), 2.0)


## Once a frame. On is when you are the one taking it.
func follow_faceoff(sim: MatchSim, you: SkaterState, on: bool, dt: float) -> void:
	_draw_left -= dt
	if on:
		if not _drawing:
			_drew_early = false
		_draw_left = 0.0
		var waiting: bool = sim.faceoff_timer > 0.0
		# Pressing early shuts him out until a moment after the drop.
		if waiting and you.pickup_wait > sim.faceoff_timer + 0.01:
			_drew_early = true
		if _drew_early and not _is_versus():
			_show_draw("TOO EARLY", "Wait until the ring turns green", UiKit.RED)
		elif waiting:
			_show_draw("WAIT", "When it turns green:  " + _press_draw(), UiKit.DARK)
		else:
			_show_draw("NOW!", _press_draw(), UiKit.GREEN)
	_drawing = on or _drawing and sim.phase == MatchSim.Phase.FACEOFF
	_draw_box.visible = on or _draw_left > 0.0
	_draw_box.position = Vector2(_middle(), _bottom() * 0.70)


## What wins it, for whoever takes it.
func _press_draw() -> String:
	return _for_each([_first_of(0), _first_of(1)] as Array[int], "{press_draw}") if _is_versus() else _for(0, "{press_draw}")


func drew_early() -> bool:
	return _drew_early and not _is_versus()


func _show_draw(big: String, small: String, colour: Color) -> void:
	if big + small == _draw_shown:
		return
	_draw_shown = big + small
	var dark: bool = colour == UiKit.GREEN
	(_draw_plate.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = colour
	for label: Label in [_draw_big, _draw_small]:
		label.add_theme_color_override("font_color", UiKit.INK if dark else Color.WHITE)
	_draw_big.text = big
	_draw_small.text = small


## A longer message across the middle, or along the bottom.
func notice(words: String, seconds: float, low: bool = false) -> void:
	_notice_low = low
	_notice = words
	_notice_left = seconds


func _say(words: String, seconds: float, important: bool = false) -> void:
	if _call_left > 0.0 and _call_kept and not important:
		return
	_call_text.text = words
	_call_left = seconds
	_call_kept = important


func _show_goal(e: SimEvent, sim: MatchSim) -> void:
	_clear(_banner)
	var kit: TeamData = League.team(e.team)
	var who: int = sim.roster_spot(scorer_of(e, sim))
	var y: float = _bottom() - 330.0
	UiKit.plate(_banner, Rect2(90, y, 900, 170), kit.brand_colour)
	UiKit.plate(_banner, Rect2(960, y, 26, 170), UiKit.GOLD)
	UiKit.picture(_banner, kit.crest, Rect2(120, y + 5, 160, 160))
	UiKit.placed(_banner, "GOAL", 150, Rect2(300, y - 8, 390, 180), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(_banner, kit.short_name, 60, Rect2(690, y + 14, 250, 66), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT)
	UiKit.placed(_banner, "%d - %d" % [sim.score[0], sim.score[1]], 76, Rect2(690, y + 78, 250, 80), Color.WHITE, UiKit.NUMBERS, HORIZONTAL_ALIGNMENT_RIGHT)
	UiKit.plate(_banner, Rect2(64, y + 178, 700, 62), UiKit.DARK)
	UiKit.placed(_banner, "#%d  %s" % [kit.player_numbers[who], kit.player_names[who]], 46, Rect2(100, y + 178, 420, 62),
		Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(_banner, "%s  %s" % [period_name(sim), clock_text(sim)], 34, Rect2(520, y + 178, 220, 62), UiKit.SOFT,
		UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_banner_left = BANNER_TIME


func _show_penalty(e: SimEvent, sim: MatchSim) -> void:
	_clear(_banner)
	var kit: TeamData = League.team(e.team)
	var who: int = sim.roster_spot(e.skater)
	var y: float = _bottom() - 290.0
	UiKit.plate(_banner, Rect2(90, y, 760, 120), kit.brand_colour)
	UiKit.plate(_banner, Rect2(824, y, 22, 120), UiKit.GOLD)
	UiKit.picture(_banner, kit.crest, Rect2(116, y + 5, 110, 110))
	UiKit.placed(_banner, e.detail.replace("_", " ").to_upper(), 78 if e.detail.length() < 13 else 66, Rect2(240, y, 560, 120), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.plate(_banner, Rect2(70, y + 128, 700, 58), UiKit.DARK)
	UiKit.placed(_banner, "#%d  %s" % [kit.player_numbers[who], kit.player_names[who]], 42, Rect2(100, y + 128, 360, 58),
		Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(_banner, "PENALTY SHOT" if e.power <= 0.0 else "PENALTY  %s" % _short_time(e.power), 34, Rect2(460, y + 128, 290, 58), UiKit.GOLD,
		UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_banner_left = BANNER_TIME


## He is hurt, and later who comes on for him.
func _show_hurt(e: SimEvent, sim: MatchSim) -> void:
	_clear(_banner)
	var kit: TeamData = League.team(e.team)
	var who: int = sim.roster_spot(e.skater)
	var y: float = _bottom() - 250.0
	UiKit.plate(_banner, Rect2(90, y, 700, 84), kit.brand_colour)
	UiKit.picture(_banner, kit.crest, Rect2(112, y + 4, 76, 76))
	UiKit.placed(_banner, "%s  #%d %s" % ["INJURED" if e.type == SimEvent.INJURY else "COMING ON", kit.player_numbers[who], kit.player_names[who]],
		46, Rect2(210, y, 560, 84), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_banner_left = 2.4


## Who won, and what it costs both.
func _show_winner(e: SimEvent, sim: MatchSim) -> void:
	_clear(_banner)
	var kit: TeamData = League.team(e.team)
	var who: int = sim.roster_spot(e.skater)
	var y: float = _bottom() - 290.0
	UiKit.plate(_banner, Rect2(90, y, 760, 120), kit.brand_colour)
	UiKit.plate(_banner, Rect2(824, y, 22, 120), UiKit.GOLD)
	UiKit.picture(_banner, kit.crest, Rect2(116, y + 5, 110, 110))
	UiKit.placed(_banner, "KNOCKOUT" if e.detail == "knockout" else "WINS THE FIGHT", 72, Rect2(240, y, 560, 120), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.plate(_banner, Rect2(70, y + 128, 760, 58), UiKit.DARK)
	UiKit.placed(_banner, "#%d  %s" % [kit.player_numbers[who], kit.player_names[who]], 42, Rect2(100, y + 128, 330, 58),
		Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(_banner, "%s FIRED UP   |   BOTH SIT 5" % kit.short_name, 32, Rect2(400, y + 128, 410, 58), UiKit.GOLD,
		UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_banner_left = 2.4


## The question before a fight, with the time to answer running out, and both
## men's bars in one. Team 0 is always yours, so you answer for its man.
func show_fight(me: int, sim: MatchSim, second_right: bool) -> void:
	var f: Fight = sim.fight
	var mine: int = f.side_of(me) if f != null else -1
	var wanted: String = ""
	if f != null and f.stage == Fight.Stage.FIGHT:
		wanted = "fight %d" % mine
	elif f != null and f.stage == Fight.Stage.OFFER and (sim.shifts == null or mine >= 0):
		mine = 0 if sim.skaters[f.men[0].id].team == 0 else 1
		wanted = "offer"
	if wanted != _fight_shown:
		_fight_shown = wanted
		_clear(_fight)
		_fight_bars.clear()
		if wanted == "offer":
			_build_offer(sim, f.men[mine].id, f.men[1 - mine].id)
		elif wanted != "":
			_build_fight(sim, f, mine, second_right)
	if wanted == "offer":
		var his: bool = f.men[1 - mine].yes
		if _is_versus():
			_fight_text.text = _offer_words(f, mine)
			_fit(_fight_text, OFFER_WIDE, 36)
		else:
			_fight_text.text = "WAITING FOR HIM" if f.men[mine].yes else _caps("He wants to go.  Press {protect} to fight" if his else "Press {protect} to drop the gloves")
		_fight_time.size.x = maxf(OFFER_WIDE * clampf(f.clock / sim.tuning.fight_offer_time, 0.0, 1.0), 1.0)
	elif wanted != "":
		for i: int in 2:
			var m: Fight.Man = f.men[i]
			var at: int = i * 2
			_fight_bars[at].size.x = maxf(FIGHT_WIDE * m.health, 1.0)
			_fight_bars[at + 1].size.x = maxf(FIGHT_WIDE * m.breath, 1.0)


## Mine is the first one's man. Each has to say yes with his own button.
func _offer_words(f: Fight, mine: int) -> String:
	var ours: int = _fighter(f.men[mine], 0)
	var theirs: int = _fighter(f.men[1 - mine], 1)
	if f.men[0].yes == f.men[1].yes:
		return "TO FIGHT:   " + _for_each([ours, theirs] as Array[int], "press {protect}").to_upper()
	var left: int = ours if f.men[1 - mine].yes else theirs
	return ("%s wants to go.  %s: press %s" % [_locals[theirs if left == ours else ours].title(), _locals[left].title(), _for(left, "{protect}")]).to_upper()


func _build_offer(sim: MatchSim, you: int, him: int) -> void:
	var kit: TeamData = League.team(sim.skaters[him].team)
	var who: int = sim.roster_spot(him)
	var own: TeamData = League.team(sim.skaters[you].team)
	var x: float = _middle() - OFFER_WIDE * 0.5
	var y: float = _bottom() - 290.0
	UiKit.plate(_fight, Rect2(x - 16, y, OFFER_WIDE + 32, 50), kit.brand_colour)
	UiKit.placed(_fight, "#%d %s  VS  #%d %s" % [own.player_numbers[sim.roster_spot(you)], own.player_names[sim.roster_spot(you)], kit.player_numbers[who], kit.player_names[who]],
		36, Rect2(x, y, OFFER_WIDE, 50), Color.WHITE, UiKit.HEAVY)
	UiKit.plate(_fight, Rect2(x - 16, y + 54, OFFER_WIDE + 32, 76), UiKit.DARK)
	_fight_text = UiKit.placed(_fight, "", 36, Rect2(x, y + 54, OFFER_WIDE, 52), UiKit.GOLD, UiKit.HEAVY)
	_fight_time = UiKit.plate(_fight, Rect2(x, y + 108, OFFER_WIDE, 12), UiKit.GOLD)


## With several of you, for whoever is in it.
func _fight_words(f: Fight) -> String:
	const WORDS: String = "{shoot}  punch          hold {pass_puck}  block          {stick_move}  grab"
	var who: Array[int] = []
	for i: int in _locals.size():
		if f.side_of(_locals[i].seat.skater) >= 0:
			who.append(i)
	return (_for_each(who, WORDS) if who.size() == 1 else _for(who[0] if not who.is_empty() else 0, WORDS)).to_upper()


## Each man's bars are on the side of the picture where he stands.
func _build_fight(sim: MatchSim, f: Fight, mine: int, second_right: bool) -> void:
	var y: float = _bottom() - 190.0
	for i: int in 2:
		var id: int = f.men[i].id
		var left: bool = (i == 0) == second_right
		var kit: TeamData = League.team(sim.skaters[id].team)
		var who: int = sim.roster_spot(id)
		var x: float = _middle() + (-FIGHT_WIDE - 60.0 if left else 60.0)
		UiKit.plate(_fight, Rect2(x - 14, y, FIGHT_WIDE + 28, 56), kit.brand_colour)
		UiKit.placed(_fight, "#%d %s" % [kit.player_numbers[who], kit.player_names[who]], 40, Rect2(x + 10, y, FIGHT_WIDE - 20, 56), Color.WHITE, UiKit.HEAVY,
			HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT)
		UiKit.plate(_fight, Rect2(x - 14, y + 60, FIGHT_WIDE + 28, 48), UiKit.DARK)
		_fight_bars.append(UiKit.plate(_fight, Rect2(x, y + 67, FIGHT_WIDE, 18), Color(0.95, 0.24, 0.16)))
		_fight_bars.append(UiKit.plate(_fight, Rect2(x, y + 91, FIGHT_WIDE, 9), UiKit.ICE))
	if mine >= 0:
		UiKit.plate(_fight, Rect2(_middle() - 560, y + 120, 1120, 50), UiKit.DARK)
		UiKit.placed(_fight, _fight_words(f), 32,
			Rect2(_middle() - 560, y + 120, 1120, 50), UiKit.GOLD, UiKit.BOLD)


## Your man scored: four big cards to pick from, and how long is left.
func ask_celly(on: bool, who: int = 0) -> void:
	asks_shooter = false
	asks_call = false
	var names: Array[String] = []
	if on:
		for kind: int in cellies:
			names.append(Celly.NAMES[kind - 1])
	_ask("PICK YOUR CELLY", names, who)


## The same cards with men on them, best first.
func ask_shooter(names: Array[String], who: int = 0) -> void:
	_ask("PICK YOUR SHOOTER", names, who)
	_shooters = names
	asks_shooter = true


## And with what the referee can say it was. Without names the cards go away.
func ask_call(title: String, names: Array[String]) -> void:
	_ask(title, names, 0)
	_call_title = title
	_call_names = names
	asks_call = not names.is_empty()


func _ask(title: String, names: Array[String], who: int) -> void:
	_celly_who = who
	_clear(_celly)
	_celly_left = null
	if names.is_empty():
		return
	const CARD := Vector2(330, 210)
	const GAP: float = 24.0
	var wide: float = CARD.x * 4 + GAP * 3
	var x: float = _middle() - wide * 0.5
	var y: float = _bottom() - CARD.y - 76.0
	UiKit.plate(_celly, Rect2(x - 26, y - 92, wide + 52, CARD.y + 146), Color(UiKit.DARK, 0.80), 0.0)
	var pad: bool = _locals[who].keys.on_pad() if _is_shared() else Pad.on
	UiKit.shrink(UiKit.placed(_celly, ("%s, " % _locals[who].title() if _is_shared() else "") + title + (" WITH THE D-PAD" if pad and title.begins_with("PICK") else ""), 66, Rect2(x, y - 86, wide, 76), Color.WHITE, UiKit.HEAVY), wide, 66)
	for i: int in names.size():
		var at := Vector2(x + (i + (4 - names.size()) * 0.5) * (CARD.x + GAP), y)
		UiKit.plate(_celly, Rect2(at, CARD), UiKit.RAISED, 0.0)
		UiKit.plate(_celly, Rect2(at, Vector2(CARD.x, 8)), UiKit.GOLD, 0.0)
		_fit(UiKit.placed(_celly, _for(who, "{celly_%d}" % (i + 1)).to_upper(), 118, Rect2(at + Vector2(0, 14), Vector2(CARD.x, 116)), UiKit.GOLD, UiKit.HEAVY), CARD.x - 30.0)
		_fit(UiKit.placed(_celly, names[i].to_upper(), 54, Rect2(at + Vector2(0, 132), Vector2(CARD.x, 62)), Color.WHITE, UiKit.HEAVY), CARD.x - 30.0)
	UiKit.plate(_celly, Rect2(x, y + CARD.y + 20, wide, 14), Color(1, 1, 1, 0.15), 0.0)
	_celly_left = UiKit.plate(_celly, Rect2(x, y + CARD.y + 20, wide, 14), UiKit.GOLD, 0.0)
	_celly_wide = wide


func asks_celly() -> bool:
	return _celly_left != null


## How much of the time to pick is left, 0 to 1.
func count_celly(left: float) -> void:
	if _celly_left != null:
		_celly_left.size.x = _celly_wide * clampf(left, 0.0, 1.0)
		_celly_left.modulate = UiKit.RED if left < 0.3 else Color.WHITE


static func _short_time(seconds: float) -> String:
	return "%d:%02d" % [ceili(seconds) / 60, ceili(seconds) % 60]


func _show_advantage(sim: MatchSim) -> void:
	var men: Array[int] = [sim.count_of(0), sim.count_of(1)]
	var left: float = INF
	for team: int in 2:
		if men[team] < men[1 - team] or (men[0] == men[1] and men[team] < sim.roster_of(team)):
			for p: Penalty in sim.ref.running(sim, team):
				left = minf(left, p.left)
	var coming: bool = not sim.ref.delayed.is_empty()
	_advantage.visible = sim.solo == null and sim.shootout == null and (coming or left < INF)
	if not _advantage.visible:
		return
	if coming:
		_advantage_text.text = "DELAYED PENALTY"
	else:
		_advantage_text.text = "%s  %s" % ["POWER PLAY" if men[0] != men[1] else "%d ON %d" % men, _short_time(left)]
	for team: int in 2:
		_advantage_plates[team].visible = men[team] > men[1 - team] if not coming else sim.ref.delayed[0].team != team


## A row of tries for each team in a shootout.
func _show_tries(sim: MatchSim) -> void:
	var taken: int = -1 if sim.shootout == null else sim.shootout.tries[0].size() + sim.shootout.tries[1].size()
	if taken == _tries_shown:
		return
	_tries_shown = taken
	_clear(_tries)
	if taken < 0:
		return
	var many: int = maxi(sim.shootout.rounds, ceili((taken + 1) / 2.0))
	_tries.position = Vector2(36, 126)
	for team: int in 2:
		var y: float = team * 50.0
		UiKit.plate(_tries, Rect2(0, y, 110 + many * 42, 46), UiKit.DARK, 0.0)
		UiKit.plate(_tries, Rect2(0, y, 84, 46), League.team(team).brand_colour, 0.0)
		UiKit.placed(_tries, League.team(team).short_name, 32, Rect2(0, y, 84, 46), Color.WHITE, UiKit.HEAVY)
		for i: int in many:
			var tint := Color(1, 1, 1, 0.12)
			if i < sim.shootout.tries[team].size():
				tint = Color(0.25, 0.85, 0.35) if sim.shootout.tries[team][i] == 1 else Color(0.9, 0.22, 0.18)
			UiKit.plate(_tries, Rect2(98 + i * 42, y + 9, 30, 28), tint, 0.0)




## One hint at a time, each until you have done it or had long enough to read it.
func _teach(sim: MatchSim, s: SkaterState, dt: float) -> void:
	_hint.visible = tutorial and _hint_at < TUTORIAL.size() and sim.phase == MatchSim.Phase.PLAY
	if not _hint.visible:
		return
	_hint.position = Vector2(_middle(), _bottom() - 104.0)
	_hint_key.text = _caps(TUTORIAL[_hint_at][0])
	_hint_text.text = Keys.fill(TUTORIAL[_hint_at][1])
	_fit(_hint_key, 230.0, 36)
	_fit(_hint_text, 660.0, 32)
	_hint_time += dt
	var done: bool = false
	match _hint_at:
		0: done = s.vel.length() > 4.0
		1: done = s.pass_was_down
		2: done = s.shoot_was_down and sim.puck.carrier != s.id and sim.puck.last_touch == s.id
		3: done = s.shoot_was_down and s.defending
		4: done = _hint_time > 5.0
	if (done and _hint_time > 2.5) or _hint_time > 14.0:
		_hint_at += 1
		_hint_time = 0.0
		if _hint_at == TUTORIAL.size():
			tutorial = false


## The tutorial's card: which lesson, what to press, and how it is going.
func show_lesson(t: Tutorial) -> void:
	const WIDE: float = 1000.0
	_practice_line.visible = false
	_clear(_lesson)
	var l: Lesson = t.lesson()
	var rows: int = l.keys.size() if l != null else 1
	var tall: float = 64.0 + rows * 46.0 + 46.0
	_lesson.position = Vector2(_middle() - WIDE * 0.5, _bottom() - tall - 24.0)
	UiKit.plate(_lesson, Rect2(0, 0, WIDE, tall), UiKit.DARK, 0.0)
	UiKit.plate(_lesson, Rect2(0, 0, 10, tall), UiKit.ICE, 0.0)
	UiKit.placed(_lesson, l.title if l != null else "THAT'S EVERY MOVE", 46, Rect2(36, 6, 640, 58), Color.WHITE, UiKit.HEAVY,
		HORIZONTAL_ALIGNMENT_LEFT)
	if l != null:
		UiKit.placed(_lesson, "%d OF %d" % [t.at + 1, t.plan.lessons.size()], 32, Rect2(WIDE - 230, 6, 200, 58), UiKit.SOFT,
			UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	for i: int in rows:
		var y: float = 64.0 + i * 46.0
		_fit(UiKit.placed(_lesson, _caps(l.keys[i]) if l != null else "PRACTICE", 34, Rect2(36, y, 220, 44), UiKit.GOLD, UiKit.HEAVY,
			HORIZONTAL_ALIGNMENT_LEFT), 212.0)
		UiKit.placed(_lesson, Keys.fill(l.pad_words[i] if Pad.on and i < l.pad_words.size() else l.words[i]) if l != null else "is in the menu to try them all together", 34, Rect2(256, y, 720, 44),
			Color.WHITE, UiKit.LIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(_lesson, _caps("{skip_lesson}  skip          {call_puck}  start again          {pause}  quit" if l != null else "{skip_lesson}  main menu"), 26,
		Rect2(36, tall - 42.0, 900, 34), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	if t.note != "":
		UiKit.plate(_lesson, Rect2(0, -66, WIDE, 56), UiKit.GOLD if t.praise else UiKit.DARK, 0.0)
		UiKit.placed(_lesson, t.note, 38, Rect2(0, -66, WIDE, 56), UiKit.DARK if t.praise else Color.WHITE, UiKit.HEAVY)


func taught() -> bool:
	return _hint_at >= TUTORIAL.size()


# ---- pieces ----

## Score bug, top left: two teams, then the period and clock.
func _build_bug() -> void:
	_bug = _group(Vector2(36, 28))
	for i: int in 2:
		var kit: TeamData = League.team(i)
		var x: float = i * 212.0
		UiKit.plate(_bug, Rect2(x, 0, 212, 64), kit.brand_colour)
		UiKit.picture(_bug, kit.crest, Rect2(x + 14, 6, 52, 52))
		UiKit.placed(_bug, kit.short_name, 42, Rect2(x + 68, 0, 76, 64), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
		_scores.append(UiKit.placed(_bug, "0", 52, Rect2(x + 140, 0, 60, 64), Color.WHITE, UiKit.NUMBERS))
		UiKit.placed(_bug, "SHOTS", 22, Rect2(x + 40, 66, 60, 28), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		_shot_counts.append(UiKit.placed(_bug, "0", 26, Rect2(x + 108, 66, 50, 28), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT))
	UiKit.plate(_bug, Rect2(424, 0, 210, 64), UiKit.DARK)
	_period = UiKit.placed(_bug, "", 32, Rect2(436, 0, 66, 64), UiKit.GOLD, UiKit.HEAVY)
	_clock = UiKit.placed(_bug, "", 44, Rect2(500, 0, 124, 64), Color.WHITE, UiKit.NUMBERS)
	# Behind the shot counts, so they read over the crowd.
	_bug.move_child(UiKit.plate(_bug, Rect2(-8, 66, 424, 28), UiKit.DARK), 0)
	_advantage = _group(Vector2.ZERO)
	_root.remove_child(_advantage)
	_bug.add_child(_advantage)
	_advantage_plates.clear()
	for i: int in 2:
		_advantage_plates.append(UiKit.plate(_advantage, Rect2(424, 66, 280, 40), League.team(i).brand_colour))
	_advantage_text = UiKit.placed(_advantage, "", 30, Rect2(430, 66, 268, 40), Color.WHITE, UiKit.HEAVY)
	_advantage.visible = false
	_practice_line = UiKit.placed(_root, "", 34, Rect2(36, 28, 900, 50), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_practice_line.add_theme_color_override("font_outline_color", UiKit.DARK)
	_practice_line.add_theme_constant_override("outline_size", 10)


## Bottom left: who you are and how much sprint he has left.
func _build_ref_box() -> void:
	_ref_box = _group(Vector2.ZERO)
	UiKit.plate(_ref_box, Rect2(0, 0, 420, 120), UiKit.DARK)
	UiKit.plate(_ref_box, Rect2(-8, 0, 14, 120), UiKit.GOLD)
	_ref_letter = UiKit.placed(_ref_box, "", 96, Rect2(14, 2, 110, 116), Color.WHITE, UiKit.HEAVY)
	UiKit.placed(_ref_box, "YOUR GRADE", 28, Rect2(136, 12, 270, 40), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_ref_counts = UiKit.placed(_ref_box, "", 32, Rect2(136, 54, 276, 48), Color.WHITE, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_ref_note_plate = UiKit.plate(_ref_box, Rect2(0, -92, 700, 76), UiKit.DARK)
	_ref_note = UiKit.placed(_ref_box, "", 48, Rect2(20, -92, 660, 76), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_ref_note_left = 0.0


## His grade so far, and what he hears about the last call.
func show_ref(whistle: Whistle, dt: float) -> void:
	_ref_box.position = Vector2(60.0, _bottom() - 180.0)
	_ref_box.modulate.a = 0.0 if asks_celly() or _banner.visible else 1.0
	_ref_letter.text = whistle.letter()
	_ref_counts.text = "%d right   %d wrong   %d missed" % [whistle.right, whistle.wrong, whistle.missed]
	UiKit.shrink(_ref_counts, 276.0, 32)
	if _ref_box.modulate.a > 0.0:
		_ref_note_left -= dt
	_ref_note.visible = _ref_note_left > 0.0
	_ref_note_plate.visible = _ref_note.visible


func _tell_ref(words: String, colour: Color) -> void:
	_ref_note.text = words
	_ref_note.modulate = colour
	UiKit.shrink(_ref_note, 660.0, 48)
	_ref_note_left = 3.5


func _on_ref_event(e: SimEvent) -> void:
	var what: String = e.detail.replace("_", " ").to_upper()
	match e.type:
		SimEvent.REF_RIGHT:
			_tell_ref("GOOD CALL", UiKit.GREEN)
		SimEvent.REF_WRONG:
			_tell_ref("WRONG. IT WAS NOTHING", UiKit.RED)
		SimEvent.REF_MISSED:
			_tell_ref("YOU MISSED %s" % what, UiKit.GOLD)
		SimEvent.REF_DOWN:
			_say("FLATTENED", CALL_TIME, true)
		SimEvent.REF_CALL:
			_say(what, 1.6, true)


func _build_plate() -> void:
	var kit: TeamData = League.team(0)
	_plate = _group(Vector2(40, 0))
	UiKit.plate(_plate, Rect2(0, 0, 320, 56), UiKit.DARK)
	_plate_colour = UiKit.plate(_plate, Rect2(0, 0, 78, 56), kit.brand_colour)
	_plate_number = UiKit.placed(_plate, "", 42, Rect2(0, 0, 78, 56), Color.WHITE, UiKit.NUMBERS)
	_plate_name = UiKit.placed(_plate, "", 40, Rect2(94, 0, 220, 56), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.plate(_plate, Rect2(-12, 60, 300, 16), UiKit.DARK)
	_stamina = UiKit.plate(_plate, Rect2(-7, 64, 290, 8), UiKit.ICE)
	_powers = [_build_power(), _build_power()]


## How far a team's powerup is, and which one it is once it is there.
func _build_power() -> PowerBar:
	var bar := PowerBar.new()
	bar.box = _group(Vector2.ZERO)
	UiKit.plate(bar.box, Rect2(0, 0, POWER_WIDE, 18), UiKit.DARK)
	bar.fill = UiKit.plate(bar.box, Rect2(4, 4, POWER_WIDE - 8, 10), UiKit.GOLD)
	bar.full = UiKit.plate(bar.box, Rect2(0, -40, POWER_WIDE, 58), UiKit.GOLD)
	bar.name = UiKit.placed(bar.box, "", 38, Rect2(10, -40, POWER_WIDE - 20, 58), UiKit.INK, UiKit.HEAVY)
	bar.box.visible = false
	return bar


## A goal, a penalty or so, over the corner on the left.
func has_banner() -> bool:
	return _banner.visible


## Yours above your name. Against somebody on this screen, his in the other corner.
func _show_power(sim: MatchSim) -> void:
	for team: int in 2:
		var bar: PowerBar = _powers[team]
		bar.box.visible = sim.powers != null and (team == 0 or _is_versus()) and _plate.visible and not _banner.visible
		if not bar.box.visible:
			continue
		var above: float = 26.0 + (_all_of(team).size() - 1) / (1 if _is_versus() else 2) * PLATE_STEP * (CROWD_PLATE if _locals.size() > 2 else 1.0) if _is_shared() else 26.0
		bar.box.position = Vector2(40.0 if team == 0 else _middle() * 2.0 - 40.0 - POWER_WIDE, _plate.position.y - above)
		var kind: int = sim.powers.ready[team]
		bar.full.visible = kind != Powers.Kind.NONE
		bar.name.visible = bar.full.visible
		bar.fill.size.x = maxf((POWER_WIDE - 8.0) * sim.powers.meter[team], 1.0)
		if kind == Powers.Kind.NONE:
			continue
		(bar.full.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = PowerGlow.COLOURS[kind].lerp(Color.WHITE, 0.25 + 0.2 * sin(Time.get_ticks_msec() * 0.008))
		var words: String = _for(maxi(_first_of(team), 0), "{power}  " + POWER_WORDS[kind])
		if words != bar.name.text:
			bar.name.text = words
			_fit(bar.name, POWER_WIDE - 20.0, 38)


## A small number in his colour at the inner end of a plate, so everybody finds his own.
func _put_number(box: Control, who: int, x: float) -> void:
	UiKit.plate(box, Rect2(x, 0, 46, 56), LocalPlayer.COLOURS[_locals[who].colour])
	UiKit.placed(box, "P%d" % (who + 1), 30, Rect2(x, 0, 46, 56), UiKit.INK, UiKit.HEAVY)


## Against each other the teams have a corner each. On one team they fill the corners in turn.
func _build_other(who: int) -> Plate:
	var plate := Plate.new()
	var team: int = _locals[who].seat.team
	plate.right = team == 1 if _is_versus() else who % 2 == 1
	plate.above = _all_of(team).find(who) if _is_versus() else who / 2
	plate.tint = LocalPlayer.COLOURS[_locals[who].colour]
	plate.box = _group(Vector2.ZERO)
	var right: bool = plate.right
	UiKit.plate(plate.box, Rect2(0, 0, 320, 56), UiKit.DARK)
	plate.colour = UiKit.plate(plate.box, Rect2(242 if right else 0, 0, 78, 56), League.team(team).brand_colour)
	plate.number = UiKit.placed(plate.box, "", 42, Rect2(242 if right else 0, 0, 78, 56), Color.WHITE, UiKit.NUMBERS)
	plate.name = UiKit.placed(plate.box, "", 40, Rect2(32 if right else 94, 0, 200, 56), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT)
	_put_number(plate.box, who, -46.0 if right else 320.0)
	UiKit.plate(plate.box, Rect2(32 if right else -12, 60, 300, 16), UiKit.DARK)
	plate.stamina = UiKit.plate(plate.box, Rect2(37 if right else -7, 64, 290, 8), plate.tint)
	plate.marker = Marker.new()
	plate.marker.words = "P%d" % (who + 1)
	plate.marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(plate.marker)
	_root.move_child(plate.marker, _marker.get_index())
	return plate


func _place_plate(box: Control, right: bool, above: int) -> void:
	var size: float = CROWD_PLATE if _locals.size() > 2 else 1.0
	box.scale = Vector2.ONE * size
	box.position = Vector2(_middle() * 2.0 - 40.0 - 320.0 * size if right else 40.0, _bottom() - 36.0 - (76.0 + above * PLATE_STEP) * size)


func show_other(which: int, s: SkaterState, sim: MatchSim, over_head: Vector2) -> void:
	var plate: Plate = _plates[which - 1]
	var kit: TeamData = League.team(s.team)
	var who: int = sim.roster_spot(s.id)
	if plate.name.text != kit.player_names[who]:
		plate.name.text = kit.player_names[who]
		_fit(plate.name, 200.0, 40)
	plate.number.text = str(kit.player_numbers[who])
	_place_plate(plate.box, plate.right, plate.above)
	plate.box.modulate.a = 0.0 if _banner.visible else 1.0
	plate.stamina.size.x = maxf(290.0 * s.stamina, 1.0)
	(plate.stamina.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(0.95, 0.24, 0.16) if s.winded else plate.tint
	plate.marker.visible = plate.box.visible and s.place == SkaterState.Place.ICE
	plate.marker.at = over_head
	plate.marker.charge = Shooting.slap_charge(s, sim.tuning)
	plate.marker.tint = plate.tint if s.stamina > 0.0 else UiKit.SOFT
	plate.marker.queue_redraw()


func _group(at: Vector2) -> Control:
	var node := Control.new()
	node.position = at
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(node)
	return node


## A line in capitals, with the keys he uses in it.
static func _caps(words: String) -> String:
	return Keys.fill(words).to_upper()


## Some keys have long names. The letters shrink until the line fits.
static func _fit(label: Control, wide: float, letters: int = 0) -> void:
	var size: int = letters if letters > 0 else label.get_theme_font_size("font_size")
	var needs: float = label.get_theme_font("font").get_string_size(label.get("text"), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	label.add_theme_font_size_override("font_size", size if needs <= wide else maxi(int(size * wide / needs), 14))


static func _clear(node: Control) -> void:
	for child: Node in node.get_children():
		child.queue_free()


func _middle() -> float:
	return get_viewport().get_visible_rect().size.x * 0.5


func _bottom() -> float:
	return get_viewport().get_visible_rect().size.y
