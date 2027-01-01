class_name ProHud
extends CanvasLayer
## Be a Pro on top of the normal score bug: how fresh you are, when the coach wants you
## off and where the bench is, and what he thinks of you while you sit.

const PANEL_WIDE: float = 620.0
const SIDE_WIDE: float = 470.0
## The energy is above his name, and above the powerup if there are any.
const ENERGY_UP: float = 162.0
const POWER_ROOM: float = 62.0


## Points at the bench, along the edge of the screen when it is out of the picture.
class Pointer:
	extends Control
	var at := Vector2.ZERO
	var tint := UiKit.GOLD

	func _draw() -> void:
		var view: Rect2 = get_viewport_rect().grow_individual(-70.0, -150.0, -70.0, -150.0)
		var spot: Vector2 = at.clamp(view.position, view.end)
		var turn: float = 0.0 if spot.distance_to(at) < 1.0 else (at - spot).angle() - PI * 0.5
		draw_set_transform(spot, turn)
		draw_colored_polygon(PackedVector2Array([Vector2(-34, -44), Vector2(34, -44), Vector2(0, 0)]), Color(0.01, 0.02, 0.05, 0.75))
		draw_colored_polygon(PackedVector2Array([Vector2(-25, -39), Vector2(25, -39), Vector2(0, -8)]), tint)
		draw_set_transform(spot, 0.0)
		draw_string(load(UiKit.HEAVY) as Font, Vector2(-60, -56 if turn == 0.0 else 74), "BENCH", HORIZONTAL_ALIGNMENT_CENTER, 120, 34, tint)


## Over the man with the puck: he heard you.
class Heard:
	extends Control
	const TIME: float = 1.0
	var at := Vector2.ZERO
	var left: float = 0.0

	func _draw() -> void:
		var pop: float = 1.0 + 0.5 * smoothstep(TIME - 0.12, TIME, left)
		draw_set_transform(at - Vector2(0.0, 46.0), 0.0, Vector2.ONE * pop)
		draw_colored_polygon(PackedVector2Array([Vector2(-12, 24), Vector2(12, 24), Vector2(0, 42)]), UiKit.GOLD)
		draw_circle(Vector2.ZERO, 28.0, UiKit.GOLD)
		draw_string(load(UiKit.HEAVY) as Font, Vector2(-30, 16), "!", HORIZONTAL_ALIGNMENT_CENTER, 60, 46, UiKit.DARK)


var _heard := Heard.new()
var _heard_by: int = -1
var _root: Control
var _ice: Control
var _energy: Panel
var _energy_words: Label
var _side: Control
var _called: Control
var _called_words: Label
var _bench: Control
var _skip: Control
var _skip_words: Label
var _skip_note: Label
## How long he still sits in the box, and how to skip it.
var _box: Control
var _box_words: Label
var _box_key: Label
var _pointer := Pointer.new()
var _shown: String = ""
var _clock: float = 0.0
var _visits: int = 0
## Goals scored while you skipped ahead.
var _news: PackedStringArray = []


func build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_pointer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_pointer)
	_heard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_heard)
	_ice = _group()
	UiKit.plate(_ice, Rect2(-12, 0, 300, 40), UiKit.DARK)
	_energy_words = UiKit.placed(_ice, "", 24, Rect2(0, 0, 280, 26), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_energy = UiKit.plate(_ice, Rect2(-7, 28, 290, 8), UiKit.GREEN)
	_side = _group()
	_called = _group()
	UiKit.plate(_called, Rect2(-330, 0, 660, 60), UiKit.DARK)
	UiKit.plate(_called, Rect2(-338, 0, 14, 60), UiKit.GOLD)
	_called_words = UiKit.placed(_called, "", 38, Rect2(-320, 0, 640, 60), UiKit.GOLD, UiKit.HEAVY)
	_bench = _group()
	_skip = _group()
	UiKit.plate(_skip, Rect2(-420, 0, 840, 130), UiKit.DARK)
	_skip_words = UiKit.placed(_skip, "", 56, Rect2(-420, 6, 840, 70), Color.WHITE, UiKit.HEAVY)
	_skip_note = UiKit.placed(_skip, "ON TO YOUR NEXT SHIFT", 30, Rect2(-420, 78, 840, 40), UiKit.SOFT, UiKit.BOLD)
	_box = _group()
	UiKit.plate(_box, Rect2(-330, 0, 660, 104), UiKit.DARK)
	_box_words = UiKit.placed(_box, "", 44, Rect2(-320, 4, 640, 54), Color.WHITE, UiKit.HEAVY)
	_box_key = UiKit.placed(_box, "", 32, Rect2(-320, 58, 640, 40), UiKit.GOLD, UiKit.HEAVY)
	visible = false


func _group() -> Control:
	var node := Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(node)
	return node


func begin() -> void:
	visible = true
	_shown = ""
	_visits = 0
	_news.clear()


func on_event(e: SimEvent, seat: ProSeat, sim: MatchSim) -> void:
	if e.type == SimEvent.CALL and e.skater == seat.skater and seat.out and sim.team_with_puck() == seat.team and sim.puck.carrier >= 0:
		_heard_by = sim.puck.carrier
		_heard.left = Heard.TIME


## Where to draw it: whose head, on the screen.
func heard_by() -> int:
	return _heard_by if _heard.left > 0.0 else -1


func show_heard(at: Vector2, dt: float) -> void:
	_heard.left = maxf(_heard.left - dt, 0.0)
	_heard.visible = _heard.left > 0.0
	_heard.modulate.a = minf(_heard.left * 4.0, 1.0)
	_heard.at = at
	_heard.queue_redraw()


func tell(news: String) -> void:
	_news.append(news)
	_shown = ""


## showing says which camera is on, and gate is where the bench is on the screen. A banner takes
## the corner with the energy.
func show_state(night: ProNight, seat: ProSeat, sim: MatchSim, showing: CameraShots.Show, gate: Vector2, skipping: bool, banner: bool, dt: float) -> void:
	_clock += dt
	var size: Vector2 = get_viewport().get_visible_rect().size
	var me: SkaterState = sim.skaters[seat.skater]
	var playing: bool = showing == CameraShots.Show.NONE and seat.out
	_ice.visible = playing and not banner
	_ice.position = Vector2(40, size.y - ENERGY_UP - (POWER_ROOM if sim.powers != null else 0.0))
	_side.visible = playing
	_side.position = Vector2(size.x - SIDE_WIDE - 30.0, 28.0)
	var off: bool = playing and me.place == SkaterState.Place.ICE and sim.phase == MatchSim.Phase.PLAY and (me.called or me.wants_off)
	_called.visible = off
	_pointer.visible = off
	if playing:
		_energy_words.text = Hud._caps("Energy          {call_puck}  go off")
		_energy.size.x = maxf(290.0 * me.energy, 1.0)
		(_energy.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = UiKit.GREEN if me.energy > 0.5 else UiKit.GOLD if me.energy > 0.25 else UiKit.RED
	if off:
		var late: bool = me.called_for > night.tuning.late_after
		_called_words.text = "GET OFF THE ICE! HE'S FURIOUS" if late else "COACH WANTS YOU OFF" if me.called else Hud._caps("Off to the bench    ({call_puck}  stay on)")
		_called_words.add_theme_color_override("font_color", UiKit.RED if late else UiKit.GOLD)
		_called.position = Vector2(size.x * 0.5, 92.0)
		_pointer.at = gate
		_pointer.tint = UiKit.RED if late else UiKit.GOLD
		_pointer.modulate.a = 0.7 + 0.3 * sin(_clock * 7.0)
		_pointer.queue_redraw()
	_bench.visible = showing == CameraShots.Show.BENCH and not skipping
	var sits: float = seat.box_left(sim)
	_box.visible = playing and not skipping and sits > 0.0
	_box.position = Vector2(size.x * 0.5, size.y - 250.0)
	if _box.visible:
		_box_words.text = "IN THE BOX   %d:%02d" % [ceili(sits) / 60, ceili(sits) % 60]
		_box_key.text = Hud._caps(_skip_key() + "   skip your penalty") if seat.can_skip_box(sim) else "GET READY"
	_skip.visible = skipping
	_skip_note.text = "TO THE END OF YOUR PENALTY" if seat.out else "ON TO YOUR NEXT SHIFT"
	_skip.position = Vector2(size.x * 0.5, size.y * 0.42)
	_skip_words.text = "%s   %s" % [Hud.period_name(sim), Hud.clock_text(sim)]
	var wanted: String = "bench %d %d %s %s" % [night.count("shifts"), _news.size(), sim.score, Pad.on] if _bench.visible else "ice %s" % [night.counts]
	if wanted == _shown:
		return
	if _bench.visible:
		_build_bench(night, seat, sim, size)
	elif playing:
		_build_side(night)
	else:
		return
	_shown = wanted


## X on a controller, as everywhere else that something is skipped.
static func _skip_key() -> String:
	return "{skip}" if Pad.on else "{stick_move}"


## The coach's goals, top right.
func _build_side(night: ProNight) -> void:
	_news.clear()
	Hud._clear(_side)
	UiKit.plate(_side, Rect2(0, 0, SIDE_WIDE, 44 + night.tasks.size() * 36), UiKit.DARK, 0.0)
	UiKit.placed(_side, "COACH'S GOALS", 24, Rect2(16, 4, 300, 34), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_tasks(_side, night, 16.0, 38.0, SIDE_WIDE - 32.0, 36.0, 28)


static func _tasks(parent: Control, night: ProNight, x: float, y: float, wide: float, tall: float, letters: int) -> void:
	for i: int in night.tasks.size():
		var task: Dictionary = night.tasks[i]
		var failed: bool = night.has_failed(task)
		var tint: Color = UiKit.RED if failed else UiKit.GREEN if night.has_done(task) and not task.get("most", false) else Color.WHITE
		UiKit.placed(parent, task["words"], letters, Rect2(x, y + i * tall, wide, tall), tint, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
		UiKit.placed(parent, "MISSED" if failed else "DONE" if tint == UiKit.GREEN else night.progress(task), letters, Rect2(x, y + i * tall, wide, tall), tint, UiKit.HEAVY,
			HORIZONTAL_ALIGNMENT_RIGHT)


func _build_bench(night: ProNight, seat: ProSeat, sim: MatchSim, size: Vector2) -> void:
	Hud._clear(_bench)
	_visits += 1
	var t: ProTuning = night.tuning
	var tall: float = 636.0
	_bench.position = Vector2(size.x - PANEL_WIDE - 40.0, size.y * 0.5 - tall * 0.5)
	UiKit.plate(_bench, Rect2(0, 0, PANEL_WIDE, tall), Color(UiKit.DARK, 0.92), 0.0)
	UiKit.plate(_bench, Rect2(0, 0, 10, tall), League.team(seat.team).brand_colour, 0.0)
	var hurt: bool = Shifts.is_out(sim, seat.team, seat.man)
	UiKit.placed(_bench, "IN THE TRAINER'S ROOM" if hurt else "ON THE BENCH", 50, Rect2(36, 12, 420, 60), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(_bench, ProNight.letter(night.grade(), t), 88, Rect2(PANEL_WIDE - 150, 4, 130, 90), UiKit.GOLD, UiKit.HEAVY)
	var words: String = "\"Go sit down. You're done for tonight.\"" if hurt else "\"%s\"" % night.coach_words(_visits)
	var said: Label = UiKit.paragraph(_bench, words, 32, Rect2(36, 84, PANEL_WIDE - 190, 84), UiKit.SOFT, UiKit.LIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in ProNight.PARTS.size():
		var y: float = 180.0 + i * 50.0
		var value: float = night.grade_of(i as ProNight.Part)
		UiKit.placed(_bench, ProNight.PARTS[i], 34, Rect2(36, y, 200, 46), Color.WHITE, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
		UiKit.plate(_bench, Rect2(230, y + 16, 270, 14), Color(1, 1, 1, 0.12), 0.0)
		UiKit.plate(_bench, Rect2(230, y + 16, maxf(270.0 * value / 100.0, 1.0), 14), UiKit.GREEN if value >= 66 else UiKit.GOLD if value >= 50 else UiKit.RED, 0.0)
		UiKit.placed(_bench, ProNight.letter(value, t), 40, Rect2(510, y, 90, 46), Color.WHITE, UiKit.HEAVY)
	var line: String = "%d G    %d A    %d SHOTS    %d HITS    %d:%02d ON ICE" % [night.count("goal"), night.count("assist"), night.count("shot"), night.count("hit"), int(night.ice) / 60, int(night.ice) % 60]
	UiKit.placed(_bench, line, 28, Rect2(36, 338, PANEL_WIDE - 60, 40), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(_bench, "COACH'S GOALS", 26, Rect2(36, 392, 300, 36), UiKit.GOLD, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_tasks(_bench, night, 36.0, 430.0, PANEL_WIDE - 72.0, 40.0, 30)
	UiKit.placed(_bench, Hud._caps(_skip_key() + "   " + ("skip to the end" if hurt else "skip to your next shift")), 34, Rect2(36, 572, PANEL_WIDE - 60, 50), UiKit.GOLD, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
