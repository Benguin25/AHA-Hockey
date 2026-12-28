extends "res://tools/capture.gd"
## Changes keys in the real game with fake key presses, plays with them, and looks
## whether they are still there after a restart. It saves real settings, so only run it
## through tools/keys_check.ps1, which gives it a folder of its own.
## Arg after "--": change, or again for the second start.


func _ready() -> void:
	await super._ready()


func _play() -> void:
	var again: bool = "again" in OS.get_cmdline_user_args()
	GameSettings.keep_file = false
	if again:
		# The check tools do not read keys, so read them like a normal start does.
		_main.settings.read()
		_main.menu.refresh()
	await _wait(0.5)
	await _press("Settings", _main.menu)
	_main.menu._open_controls()
	await _wait(0.3)
	if again:
		_say("still there", Keys.now[&"shoot"] == [KEY_J] and Keys.now[&"stick_move"] == [-MOUSE_BUTTON_MIDDLE] and Keys.now[&"spin"] == [KEY_E])
		await _shot("40_keys_again")
		get_tree().quit()
		return
	await _shot("40_keys_usual")
	var page: ControlsPage = _main.menu._controls
	page._choose(&"shoot")
	await _wait(0.1)
	await _shot("40_keys_ask")
	_tap(KEY_ESCAPE)
	await _wait(0.1)
	_say("Escape only cancels", page.asking == ControlsPage.Asking.NOTHING and page.is_visible_in_tree())
	page._choose(&"shoot")
	_tap(KEY_J)
	await _wait(0.1)
	page._choose(&"stick_move")
	await _tap_mouse(MOUSE_BUTTON_MIDDLE)
	await _wait(0.1)
	page._choose(&"spin")
	_tap(KEY_E)
	await _wait(0.1)
	await _shot("40_keys_swap")
	_tap(KEY_ENTER)
	await _wait(0.2)
	await _shot("40_keys_changed")
	_say("changed", Keys.now[&"shoot"] == [KEY_J] and Keys.now[&"stick_move"] == [-MOUSE_BUTTON_MIDDLE] and Keys.now[&"stick_lift"] == [KEY_C])
	_tap(KEY_ESCAPE)
	await _wait(0.1)
	_tap(KEY_ESCAPE)
	await _wait(0.1)
	await _press("PRACTICE", _main.menu)
	await _wait(0.5)
	_tap(KEY_R)
	await _wait(0.5)
	_point(Vector2(960, 200))
	# Down and up in the same frame, so it is over before the next tick.
	var shots: Array[int] = [0]
	for i: int in 3:
		_tap(KEY_R)
		await _wait(0.6)
		_key(KEY_J, true)
		_key(KEY_J, false)
		for tick: int in 40:
			await get_tree().physics_frame
			for e: SimEvent in _main.sim.events:
				shots[0] += int(e.type == SimEvent.SHOT)
	_say("quick taps that shot: %d of 3" % shots[0], shots[0] == 3)
	_tap(KEY_ESCAPE)
	await _wait(0.2)
	_say("Escape pauses", _main.menu.visible)
	_main.menu._open_controls()
	await _wait(0.2)
	await _shot("40_keys_in_pause")
	_tap(KEY_ESCAPE)
	await _wait(0.1)
	_main._open_main_menu()
	_main.start_tutorial()
	await _wait(0.4)
	_main.lessons._open(4)
	await _wait(0.3)
	await _shot("40_keys_lesson")
	_main.lessons._open(8)
	await _wait(0.3)
	await _shot("40_keys_lesson_deke")
	get_tree().quit()


func _tap_mouse(button: MouseButton) -> void:
	_click(true, button)
	await _wait(0.06)
	_click(false, button)


func _say(what: String, good: bool) -> void:
	print("keys: %s  %s" % ["ok  " if good else "FAIL", what])
