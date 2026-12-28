extends TestCase
## Changing the controls: every key and button, saving them, and quick presses.


func press(code: int, down: bool) -> InputEvent:
	if code < 0:
		var click := InputEventMouseButton.new()
		click.button_index = -code as MouseButton
		click.pressed = down
		return click
	var key := InputEventKey.new()
	key.physical_keycode = code as Key
	key.pressed = down
	return key


func saved() -> ConfigFile:
	var file := ConfigFile.new()
	Keys.write(file)
	var back := ConfigFile.new()
	back.parse(file.encode_to_text())
	return back


## Down and up again before the next tick, on the usual keys and on others.
func test_quick_presses_count_on_any_key() -> void:
	var fields: Dictionary[StringName, StringName] = {&"shoot": &"shoot", &"pass_puck": &"pass_puck", &"stick_move": &"deke", &"stick_lift": &"saucer",
		&"toe_drag": &"toe_drag", &"spin": &"spin", &"one_hand": &"one_hand", &"protect": &"protect", &"sprint": &"sprint", &"backwards": &"backward", &"call_puck": &"call_puck"}
	for action: StringName in fields:
		for code: int in [0, KEY_J, KEY_KP_5, KEY_ALT, -MOUSE_BUTTON_MIDDLE, -MOUSE_BUTTON_XBUTTON1]:
			Keys.reset()
			if code != 0:
				Keys.put(action, code)
			code = Keys.now[action][0]
			var hands := LocalInput.new()
			for down: bool in [true, false]:
				var event: InputEvent = press(code, down)
				hands._input(event)
				hands._unhandled_input(event)
			check(hands.take_switch() == (action == &"pass_puck"), "%s: wrong about switching" % action)
			var first: SkaterInput = hands.read(Vector3.ZERO, -1.0)
			check(first.get(fields[action]) == true, "a quick press of %s for %s was lost" % [Keys.name_of(code), action])
			for other: StringName in fields:
				check(other == action or first.get(fields[other]) == false, "%s did %s too" % [action, other])
			check(hands.read(Vector3.ZERO, -1.0).get(fields[action]) == false, "%s stayed down" % action)
			hands.free()
	Keys.reset()


func test_holding_works_on_a_key() -> void:
	Keys.reset()
	Keys.put(&"shoot", KEY_J)
	var hands := LocalInput.new()
	hands._unhandled_input(press(KEY_J, true))
	for i: int in 5:
		check(hands.read(Vector3.ZERO, -1.0).shoot, "let go by itself")
	hands._input(press(KEY_J, false))
	check(not hands.read(Vector3.ZERO, -1.0).shoot, "never let go")
	hands._unhandled_input(press(-MOUSE_BUTTON_LEFT, true))
	check(not hands.read(Vector3.ZERO, -1.0).shoot, "the old button still shoots")
	hands.free()
	Keys.reset()


func test_used_keys_swap() -> void:
	Keys.reset()
	check(Keys.owner_of(&"shoot", KEY_E) == &"stick_lift", "E is on nothing")
	Keys.put(&"shoot", KEY_E)
	check(Keys.now[&"shoot"] == [KEY_E] and Keys.now[&"stick_lift"] == [-MOUSE_BUTTON_LEFT], "not swapped: %s" % Keys.now)
	# An arrow key belongs to skating until somebody takes it.
	Keys.put(&"spin", KEY_UP)
	check(Keys.now[&"skate_up"] == [KEY_W, KEY_C] and Keys.now[&"spin"] == [KEY_UP], "the arrow went wrong: %s" % Keys.now)
	Keys.put(&"skate_down", KEY_DOWN)
	check(Keys.now[&"skate_down"] == [KEY_DOWN, KEY_S], "his own arrow: %s" % [Keys.now[&"skate_down"]])
	# A song only plays in the menus.
	check(Keys.owner_of(&"spin", KEY_N) == &"", "N is not free in the game")
	var seen: Dictionary[int, bool] = {}
	for action: StringName in Keys.now:
		for code: int in Keys.now[action]:
			check(not seen.has(code), "%s is there twice" % Keys.name_of(code))
			seen[code] = true
	Keys.reset()
	check(Keys.is_usual(), "reset left something")


func test_escape_can_not_be_taken() -> void:
	Keys.reset()
	for action: StringName in Keys.USUAL:
		for code: int in [KEY_ESCAPE, KEY_F1, KEY_F11, -MOUSE_BUTTON_WHEEL_UP, 0]:
			check(Keys.refusal(action, code) != "", "%s can be %s" % [action, code])
	check(Keys.refusal(&"next_song", KEY_SPACE) != "" and Keys.refusal(&"shoot", KEY_SPACE) == "", "wrong about the menus' keys")
	check(InputMap.event_is_action(press(KEY_ESCAPE, true), &"pause"), "Escape does not pause")


func test_keys_are_kept() -> void:
	Keys.reset()
	Keys.put(&"shoot", KEY_E)
	Keys.put(&"spin", KEY_UP)
	Keys.put(&"sprint", -MOUSE_BUTTON_XBUTTON2)
	var mine: Dictionary[StringName, Array] = Keys.now.duplicate(true)
	var file: ConfigFile = saved()
	Keys.reset()
	Keys.read(file)
	check(Keys.now == mine, "came back as %s" % Keys.now)
	check(InputMap.event_is_action(press(KEY_E, true), &"shoot"), "Godot was not told")
	Keys.read(ConfigFile.new())
	check(Keys.is_usual(), "an old file without keys is not the usual ones")


func test_damaged_keys_go_back_to_the_usual() -> void:
	for bad: Variant in ["junk", [], [KEY_ESCAPE], [KEY_E], [-99], [1.5], [[KEY_J]], [KEY_J, KEY_K], null, {"a": 1}, [987654321]]:
		Keys.reset()
		Keys.put(&"spin", KEY_G)
		var file: ConfigFile = saved()
		file.set_value(Keys.SECTION, "shoot", bad)
		if bad == null:
			file.set_value(Keys.SECTION, "shoot", "")
		Keys.read(file)
		check(Keys.is_usual(), "%s was taken: %s" % [bad, Keys.now[&"shoot"]])
	Keys.reset()


func test_damaged_settings_keep_what_they_can() -> void:
	var file := ConfigFile.new()
	file.set_value("game", "level", [3])
	file.set_value("sound", "music", "loud")
	check(GameSettings._whole(file, "game", "level", 1) == 1, "a list as a level")
	check(GameSettings._whole(file, "sound", "music", 7) == 7, "a word as a volume")


func test_words_show_the_new_keys() -> void:
	Keys.reset()
	check(Keys.fill("Hold {shoot}. {pass_puck} to pass") == "Hold left click. Right click to pass", Keys.fill("Hold {shoot}. {pass_puck} to pass"))
	check(Keys.fill("{skate}") == "W A S D", Keys.fill("{skate}"))
	Keys.put(&"shoot", KEY_J)
	Keys.put(&"skate_up", KEY_I)
	check(Keys.fill("Hold {shoot}, {skate}, {pause}") == "Hold J, I A S D, Esc", Keys.fill("Hold {shoot}, {skate}, {pause}"))
	Keys.reset()
	# Every mark that is used anywhere is one Keys knows.
	var plan: LessonPlan = load("res://data/tutorial.tres") as LessonPlan
	var lines: PackedStringArray = [ControlsPage.NOTES]
	for l: Lesson in plan.lessons:
		lines.append_array(l.keys)
		lines.append_array(l.words)
	for pair: Array in Hud.TUTORIAL:
		lines.append_array(PackedStringArray(pair))
	for line: String in lines:
		check(not "{" in Keys.fill(line), "nothing for: %s" % line)


func test_the_page_changes_a_key() -> void:
	Keys.reset()
	var page := ControlsPage.new()
	page.build()
	var told: Array[int] = [0]
	page.changed.connect(func() -> void: told[0] += 1)
	page._choose(&"toe_drag")
	page.take(KEY_ESCAPE)
	check(page.asking == ControlsPage.Asking.NOTHING and Keys.is_usual(), "Escape did not cancel")
	page._choose(&"toe_drag")
	page.take(KEY_F11)
	check(page.asking == ControlsPage.Asking.KEY, "F11 was taken")
	page.take(-MOUSE_BUTTON_MIDDLE)
	check(Keys.now[&"toe_drag"] == [-MOUSE_BUTTON_MIDDLE] and told[0] == 1, "not changed")
	page._choose(&"shoot")
	page.take(KEY_SPACE)
	check(page.asking == ControlsPage.Asking.SWAP and "Deke" in page._words.text, "did not say what it is on: %s" % page._words.text)
	check(page.cancel() and Keys.now[&"shoot"] == [-MOUSE_BUTTON_LEFT], "cancel changed it")
	page._choose(&"shoot")
	page.take(KEY_SPACE)
	page.accept()
	check(Keys.now[&"shoot"] == [KEY_SPACE] and Keys.now[&"stick_move"] == [-MOUSE_BUTTON_LEFT], "not swapped")
	page._choose(ControlsPage.RESET)
	page.accept()
	check(Keys.is_usual() and page.asking == ControlsPage.Asking.NOTHING, "not reset")
	page.free()


## Every key on the page can be reached with the arrow keys.
func test_arrow_keys_reach_everything() -> void:
	var page := ControlsPage.new()
	page.build()
	var seen: Dictionary[int, bool] = {0: true}
	var open: Array[int] = [0]
	while not open.is_empty():
		var from: int = open.pop_back()
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			page._at = from
			page.steer(way)
			if not seen.has(page._at):
				seen[page._at] = true
				open.append(page._at)
	for i: int in page._spots.size():
		check(seen.has(i), "no way to %s" % page._spots[i].action)
	page.free()
