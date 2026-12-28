extends Node
## Plays the real game with a made-up controller: the menus, a slap shot, a pass, pause.
## Says what went wrong, and saves pictures. Pictures: FIXED=1 tools/draw.sh res://tools/pad_look.tscn
## Only the checks, in seconds: godot --headless --fixed-fps 60 --path . res://tools/pad_look.tscn

const SIZE := Vector2i(1280, 720)

var _main: Main
var _failed: int = 0


func _ready() -> void:
	GameSettings.keep_file = true
	# Only the pictures are drawn, so run it with FIXED=1.
	RenderingServer.render_loop_enabled = false
	get_window().size = SIZE
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	_main.light.set_quality(0)
	_play.call_deferred()


func _check(ok: bool, words: String) -> void:
	print("%.1f s  " % (Time.get_ticks_msec() / 1000.0), "ok    " if ok else "FAIL  ", words)
	_failed += int(not ok)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _button(which: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = which
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)


func _hold(which: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = which
	e.pressed = down
	Input.parse_input_event(e)


func _axis(which: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = which
	e.axis_value = value
	Input.parse_input_event(e)


func _picture(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	await _frames(1)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://screenshots/pad_%s.png" % title)
	RenderingServer.render_loop_enabled = false


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


## With "-- menu" or "-- game" only that part.
func _play() -> void:
	await _frames(5)
	var only: PackedStringArray = OS.get_cmdline_user_args()
	if not "game" in only:
		await _play_menu()
	if not "menu" in only:
		await _play_game()
	print("%d wrong" % _failed)
	get_tree().quit()


func _play_menu() -> void:
	var menu: Menu = _main.menu
	await _button(JOY_BUTTON_DPAD_RIGHT)
	_check(Pad.on, "the D-pad alone changes the names on the screen")
	await _button(JOY_BUTTON_DPAD_LEFT)
	await _button(JOY_BUTTON_A)
	_check(Pad.on and menu._page == Menu.Page.TEAMS, "A opens the teams")
	_check(menu._teams.picking, "first he picks a side")
	await _button(JOY_BUTTON_DPAD_LEFT)
	await _button(JOY_BUTTON_A)
	_check(not menu._teams.picking and _main.settings.sharing == GameSettings.Sharing.OFF, "one alone, on the left")
	var who: int = menu._teams.who
	var wear: int = _main.settings.wear[who]
	await _button(JOY_BUTTON_RIGHT_SHOULDER)
	_check(_main.settings.wear[who] != wear, "RB changes the jersey")
	await _button(JOY_BUTTON_B)
	_check(menu._teams.picking, "B goes back to the sides")
	await _button(JOY_BUTTON_B)
	_check(menu._page == Menu.Page.MAIN, "and B again to the main menu")
	menu._show(Menu.Page.SETTINGS)
	var list: MenuList = menu._screens[Menu.Page.SETTINGS]
	list.open(0)
	_axis(JOY_AXIS_LEFT_Y, 1.0)
	await _frames(2)
	_check(list.line == 1, "one push is one line")
	await get_tree().create_timer(1.0).timeout
	_check(list.line != 1, "held down it goes on")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	Pad.make = Pad.Make.PLAYSTATION
	menu.name_keys()
	menu._show(Menu.Page.CONTROLS)
	await _picture("controls")
	Pad.on = false
	menu.name_keys()
	await _picture("controls_keys")
	Pad.on = true
	menu.name_keys()


func _play_game() -> void:
	var menu: Menu = _main.menu
	_main.start(false, false)
	_main.menu.visible = false
	await _ticks(20)
	# The crowd takes most of the time to draw.
	for node: Node in _main.arena.find_children("*", "MultiMeshInstance3D", true, false):
		(node as Node3D).visible = false
	var sim: MatchSim = _main.sim
	var way: float = MatchSim.attack_dir(0)
	sim._set_faceoff(Vector2.ZERO)
	sim.phase = MatchSim.Phase.PLAY
	sim.arrange(PackedVector2Array([Vector2(3, 14 * way), Vector2(-8, 12 * way), Vector2(9, 0), Vector2(0, -20 * way), Vector2(9, -20 * way), Vector2(-9, -20 * way)]), 0)
	_main._remember()
	_axis(JOY_AXIS_LEFT_X, 1.0)
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	await _ticks(25)
	_check(sim.skaters[0].windup > 0.2, "pulled back he winds up")
	await _picture("windup")
	_axis(JOY_AXIS_RIGHT_Y, -1.0)
	var shot: bool = false
	for i: int in 20:
		await _ticks(1)
		for e: SimEvent in sim.events:
			shot = shot or e.type == SimEvent.SHOT and e.skater == 0
	_check(shot, "pushed forward he shoots")
	for axis: JoyAxis in [JOY_AXIS_RIGHT_Y, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		_axis(axis, 0.0)
	# It may have gone in, so on with a new game.
	_main.start(false, false)
	sim = _main.sim
	await _ticks(20)
	sim._set_faceoff(Vector2.ZERO)
	sim.phase = MatchSim.Phase.PLAY
	sim.arrange(PackedVector2Array([Vector2(3, 0), Vector2(-8, 0), Vector2(9, 9), Vector2(0, -20 * way), Vector2(9, -20 * way), Vector2(-9, -20 * way)]), 0)
	_main.seat.skater = 0
	_main._remember()
	_axis(JOY_AXIS_LEFT_X, way)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	for i: int in 8:
		await _ticks(1)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	var to: int = -1
	for i: int in 10:
		await _ticks(1)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.PASS:
				to = e.other
	_check(to == 1, "the trigger passes to the man he points at, not %d" % to)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	for other: JoyButton in Pad.PULL:
		var before: bool = sim.goalies[0].by_hand
		_hold(other, true)
		await _ticks(4)
		_check(sim.goalies[0].by_hand == before, "%d alone leaves the goalie" % other)
		_hold(JOY_BUTTON_LEFT_SHOULDER, true)
		await _ticks(20)
		_check(sim.goalies[0].by_hand != before, "with the left bumper it calls him")
		_hold(other, false)
		_hold(JOY_BUTTON_LEFT_SHOULDER, false)
		await _ticks(4)
	_main.hud.ask_celly(true)
	_main.hud.notice(Hud.skip_words(), 0.5, true)
	await _frames(3)
	await _picture("celly")
	_main.hud.ask_celly(false)
	await _button(JOY_BUTTON_START)
	_check(menu.visible and menu._page == Menu.Page.PAUSE, "Options opens the pause")
	await _button(JOY_BUTTON_B)
	_check(not menu.visible, "Circle goes on with the game")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(2)
	_check(not Pad.on, "a key brings the keyboard back")
