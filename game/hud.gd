class_name Hud
extends CanvasLayer
## What is on screen during play: score bug, your player's plate, short calls,
## the goal banner, the period break and the first-game hints.

const CALL_TIME: float = 0.8
const BANNER_TIME: float = 3.2
const TUTORIAL: Array[Array] = [
	["W A S D", "to skate. Hold SHIFT to sprint"],
	["RIGHT CLICK", "on a teammate to pass"],
	["LEFT CLICK", "to shoot at the cursor. Hold it for a slap shot"],
	["LEFT CLICK", "near an opponent to hit him. SPACE pokes the puck away"],
	["ESC", "to pause. Every control is listed there"],
]


## The arrow over your player, with a bar while a shot is charging.
class Marker:
	extends Control
	var at := Vector2.ZERO
	var charge: float = 0.0
	var tint := Color.WHITE

	func _draw() -> void:
		var view: Rect2 = get_viewport_rect().grow(-46.0)
		var spot: Vector2 = at.clamp(view.position, view.end)
		# Off the screen it slides along the edge and points at him.
		var turn: float = 0.0 if spot.distance_to(at) < 1.0 else (at - spot).angle() - PI * 0.5
		draw_set_transform(spot, turn)
		draw_colored_polygon(PackedVector2Array([Vector2(-19, -28), Vector2(19, -28), Vector2(0, 0)]), Color(0.01, 0.02, 0.05, 0.75))
		draw_colored_polygon(PackedVector2Array([Vector2(-13, -25), Vector2(13, -25), Vector2(0, -6)]), tint)
		draw_set_transform(spot, 0.0)
		if charge > 0.02:
			draw_rect(Rect2(-42, -46, 84, 12), Color(0.01, 0.02, 0.05, 0.85))
			draw_rect(Rect2(-39, -43, 78 * charge, 6), UiKit.GOLD.lerp(Color(1.0, 0.25, 0.12), charge))


var tutorial: bool = false
## Online: the ping, and anything your friend is doing that holds up the game.
var ping: float = -1.0
var waiting_for: String = ""
var _ping_text: Label
var _wait: Control
var _notice: String = ""
var _notice_left: float = 0.0
var _wait_text: Label

var _bug: Control
var _scores: Array[Label] = []
var _shot_counts: Array[Label] = []
var _clock: Label
var _period: Label
var _plate: Control
var _plate_name: Label
var _plate_number: Label
var _plate_colour: Panel
var _stamina: Panel
var _call: Control
var _call_text: Label
var _call_left: float = 0.0
var _call_kept: bool = false
var _banner: Control
var _banner_left: float = 0.0
var _break: Control
var _title: Control
var _practice_line: Label
var _practice: bool = false
var _marker := Marker.new()
var _hint: Control
var _hint_key: Label
var _hint_text: Label
var _hint_at: int = 0
var _lesson: Control
var _hint_time: float = 0.0
var _root: Control


func build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_marker)


## Everything with team colours on it is drawn again for each match.
func new_match(practice: bool) -> void:
	_practice = practice
	for child: Node in _root.get_children():
		if child != _marker:
			child.queue_free()
	_scores.clear()
	_shot_counts.clear()
	_build_bug()
	_build_plate()
	_ping_text = UiKit.placed(_root, "", 28, Rect2(0, 24, 160, 40), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_wait = _group(Vector2.ZERO)
	UiKit.plate(_wait, Rect2(-420, 0, 840, 74), UiKit.DARK)
	_wait_text = UiKit.placed(_wait, "", 44, Rect2(-420, 0, 840, 74), Color.WHITE, UiKit.HEAVY)
	_call = _group(Vector2(0, 0))
	UiKit.plate(_call, Rect2(-170, 0, 340, 58), UiKit.DARK)
	UiKit.plate(_call, Rect2(-176, 0, 12, 58), UiKit.ICE)
	_call_text = UiKit.placed(_call, "", 42, Rect2(-170, 0, 340, 58), Color.WHITE, UiKit.HEAVY)
	_hint = _group(Vector2.ZERO)
	UiKit.plate(_hint, Rect2(-470, 0, 940, 62), UiKit.DARK)
	_hint_key = UiKit.placed(_hint, "", 36, Rect2(-450, 0, 230, 62), UiKit.GOLD, UiKit.HEAVY)
	_hint_text = UiKit.placed(_hint, "", 32, Rect2(-210, 0, 650, 62), Color.WHITE, UiKit.LIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	_lesson = _group(Vector2.ZERO)
	_banner = _group(Vector2.ZERO)
	_break = _group(Vector2.ZERO)
	_title = _group(Vector2.ZERO)
	_banner_left = 0.0
	_call_left = 0.0
	_hint_at = 0
	_hint_time = 0.0
	for part: Control in [_call, _hint, _banner, _break, _title]:
		part.visible = false
	_bug.visible = not practice
	_practice_line.visible = practice


## Only the score bug and banners stay up while another camera is showing.
func set_playing(on: bool) -> void:
	_plate.visible = on
	_marker.visible = on
	_bug.visible = on and not _practice


## Who is playing who, along the bottom of the intro.
func show_title(on: bool, level: String = "") -> void:
	_title.visible = on
	if not on:
		return
	_clear(_title)
	var middle: float = _middle()
	var y: float = _bottom() - 250.0
	for i: int in 2:
		var kit: TeamData = SkaterView.team_data(i)
		var x: float = middle + (-650.0 if i == 0 else 60.0)
		UiKit.plate(_title, Rect2(x, y, 590, 130), kit.brand_colour)
		UiKit.picture(_title, kit.crest, Rect2(x + (24 if i == 0 else 440), y + 5, 120, 120))
		var side: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		var from: float = x + (165 if i == 0 else 25)
		UiKit.placed(_title, kit.city.to_upper(), 32, Rect2(from, y + 14, 400, 36), UiKit.SOFT, UiKit.BOLD, side)
		UiKit.placed(_title, kit.nickname.to_upper(), 74, Rect2(from, y + 42, 400, 78), Color.WHITE, UiKit.HEAVY, side)
	UiKit.placed(_title, "VS", 60, Rect2(middle - 60, y, 120, 130), UiKit.GOLD, UiKit.HEAVY)
	UiKit.plate(_title, Rect2(middle - 650, y + 138, 1300, 44), UiKit.DARK)
	UiKit.placed(_title, "%s   |   CLICK TO SKIP" % level.to_upper(), 28, Rect2(middle - 650, y + 138, 1300, 44), UiKit.SOFT)


func on_event(e: SimEvent, sim: MatchSim, stats: MatchStats) -> void:
	match e.type:
		SimEvent.GOAL:
			if _practice:
				_say("GOAL", 1.2, true)
			else:
				_show_goal(e, sim)
		SimEvent.SAVE:
			_say("SAVE", CALL_TIME)
		SimEvent.POST:
			_say("POST", CALL_TIME)
		SimEvent.HIT:
			if e.detail == "down":
				_say("BIG HIT", CALL_TIME)
		SimEvent.FREEZE, SimEvent.WHISTLE:
			_say("WHISTLE", sim.tuning.freeze_pause)
		SimEvent.FACEOFF_SET:
			_break.visible = false
			_banner_left = 0.0
			_say("FACEOFF", sim.tuning.faceoff_wait_max, true)
		SimEvent.FACEOFF_DROP:
			_say("CLICK!", sim.tuning.faceoff_patience, true)
		SimEvent.FACEOFF_WON:
			_say("DRAW WON" if e.team == 0 else "DRAW LOST", CALL_TIME, true)
		SimEvent.PERIOD_END:
			if not sim.is_overtime():
				_show_break(sim, stats)
		SimEvent.GAME_END:
			_break.visible = false


static func clock_text(sim: MatchSim) -> String:
	var seconds: int = ceili(sim.clock)
	return "%d:%02d" % [seconds / 60, seconds % 60]


static func period_name(sim: MatchSim) -> String:
	return "OT" if sim.is_overtime() else ["1ST", "2ND", "3RD"][sim.period - 1] if sim.period <= 3 else "%dTH" % sim.period


## The man the picture should follow after a goal.
static func scorer_of(e: SimEvent, sim: MatchSim) -> int:
	if e.skater >= 0 and sim.skaters[e.skater].team == e.team:
		return e.skater
	var best: int = -1
	for s: SkaterState in sim.skaters:
		if s.team == e.team and (best < 0 or s.pos.distance_to(Vector2(e.pos.x, e.pos.z)) < sim.skaters[best].pos.distance_to(Vector2(e.pos.x, e.pos.z))):
			best = s.id
	return best


## over_head is where your player's head is on the screen.
func show_state(s: SkaterState, sim: MatchSim, stats: MatchStats, over_head: Vector2, dt: float) -> void:
	if _practice:
		_practice_line.text = "PRACTICE     GOALS %d     SHOTS ON GOAL %d     R  GET A PUCK" % [sim.score[0], stats.on_goal[0]]
	else:
		for team: int in 2:
			_scores[team].text = str(sim.score[team])
			_shot_counts[team].text = str(stats.on_goal[team])
		_clock.text = clock_text(sim)
		_period.text = period_name(sim)
	var kit: TeamData = SkaterView.team_data(s.team)
	var who: int = s.id % 3
	_plate_name.text = kit.player_names[who]
	_plate_number.text = str(kit.player_numbers[who])
	_plate.position.y = _bottom() - 112.0
	_plate.modulate.a = 0.0 if _banner.visible else 1.0
	_stamina.size.x = maxf(290.0 * s.stamina, 1.0)
	(_stamina.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(0.95, 0.24, 0.16) if s.winded else UiKit.ICE
	_marker.at = over_head
	_marker.charge = Shooting.slap_charge(s, sim.tuning)
	_marker.tint = UiKit.ICE if s.stamina > 0.0 else UiKit.SOFT
	_marker.queue_redraw()
	_teach(sim, s, dt)


## Runs on every frame, whichever camera is showing.
func tick(dt: float) -> void:
	_ping_text.visible = ping >= 0.0
	_ping_text.text = "%d MS" % roundi(ping)
	_ping_text.position.x = _middle() * 2.0 - 200.0
	_notice_left -= dt
	_wait.visible = waiting_for != "" or _notice_left > 0.0
	_wait_text.text = waiting_for if waiting_for != "" else _notice
	_wait.position = Vector2(_middle(), _bottom() * 0.42)
	_call_left -= dt
	_call.visible = _call_left > 0.0 and not _banner.visible and not _break.visible
	_call.position = Vector2(_middle(), 24.0)
	_banner_left -= dt
	_banner.visible = _banner_left > 0.0
	if _banner.visible:
		# Slides in from the left and leaves the same way.
		var shown: float = minf(BANNER_TIME - _banner_left, _banner_left)
		_banner.position.x = -1500.0 * pow(1.0 - clampf(shown / 0.28, 0.0, 1.0), 2.0)


## A longer message across the middle.
func notice(words: String, seconds: float) -> void:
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
	var kit: TeamData = SkaterView.team_data(e.team)
	var who: int = scorer_of(e, sim) % 3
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


func _show_break(sim: MatchSim, stats: MatchStats) -> void:
	_clear(_break)
	Menu.stats_table(_break, Vector2(_middle() - 430.0, _bottom() * 0.5 - 300.0), sim, stats, "END OF " + period_name(sim))
	_break.visible = true


## One hint at a time, each until you have done it or had long enough to read it.
func _teach(sim: MatchSim, s: SkaterState, dt: float) -> void:
	_hint.visible = tutorial and _hint_at < TUTORIAL.size() and sim.phase == MatchSim.Phase.PLAY
	if not _hint.visible:
		return
	_hint.position = Vector2(_middle(), _bottom() - 104.0)
	_hint_key.text = TUTORIAL[_hint_at][0]
	_hint_text.text = TUTORIAL[_hint_at][1]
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
		UiKit.placed(_lesson, l.keys[i] if l != null else "PRACTICE", 34, Rect2(36, y, 220, 44), UiKit.GOLD, UiKit.HEAVY,
			HORIZONTAL_ALIGNMENT_LEFT)
		UiKit.placed(_lesson, l.words[i] if l != null else "is in the menu to try them all together", 34, Rect2(256, y, 720, 44),
			Color.WHITE, UiKit.LIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(_lesson, "TAB  SKIP          R  START AGAIN          ESC  QUIT" if l != null else "TAB  MAIN MENU", 26,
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
		var kit: TeamData = SkaterView.team_data(i)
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
	_practice_line = UiKit.placed(_root, "", 34, Rect2(36, 28, 900, 50), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	_practice_line.add_theme_color_override("font_outline_color", UiKit.DARK)
	_practice_line.add_theme_constant_override("outline_size", 10)


## Bottom left: who you are and how much sprint he has left.
func _build_plate() -> void:
	var kit: TeamData = SkaterView.team_data(0)
	_plate = _group(Vector2(40, 0))
	UiKit.plate(_plate, Rect2(0, 0, 320, 56), UiKit.DARK)
	_plate_colour = UiKit.plate(_plate, Rect2(0, 0, 78, 56), kit.brand_colour)
	_plate_number = UiKit.placed(_plate, "", 42, Rect2(0, 0, 78, 56), Color.WHITE, UiKit.NUMBERS)
	_plate_name = UiKit.placed(_plate, "", 40, Rect2(94, 0, 220, 56), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.plate(_plate, Rect2(-12, 60, 300, 16), UiKit.DARK)
	_stamina = UiKit.plate(_plate, Rect2(-7, 64, 290, 8), UiKit.ICE)


func _group(at: Vector2) -> Control:
	var node := Control.new()
	node.position = at
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(node)
	return node


static func _clear(node: Control) -> void:
	for child: Node in node.get_children():
		child.queue_free()


func _middle() -> float:
	return get_viewport().get_visible_rect().size.x * 0.5


func _bottom() -> float:
	return get_viewport().get_visible_rect().size.y
