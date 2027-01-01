extends TestCase
## The lists of settings.


static func _page(rows: Array[SettingsPage.Row], next: String = "") -> SettingsPage:
	var page := SettingsPage.new()
	page.build("Test", [SettingsPage.Section.new("One", rows), SettingsPage.Section.new("Two", [rows[0]])], next)
	return page


## Each arrow beside a setting goes its own way, however often it is clicked.
func test_list_arrows_go_both_ways() -> void:
	var at: Array[int] = [3]
	var row: SettingsPage.Row = SettingsPage.Row.choice("Test", "sound", "", func() -> int: return at[0], func(to: int) -> void: at[0] = to, 0,
		["Low", "Medium", "High", "Fullscreen"])
	var page: SettingsPage = _page([row, row], "Start")
	page.line = 1
	page.refresh()
	var arrows: Array[Button] = page._lines[1].arrow_buttons
	var place: Vector2 = arrows[0].position
	for want: int in [2, 1, 0, 3]:
		arrows[0].pressed.emit()
		check(at[0] == want, "back went to %d instead of %d" % [at[0], want])
		check(arrows[0].position == place, "the back arrow moved")
	arrows[1].pressed.emit()
	check(at[0] == 0, "forward went to %d" % at[0])
	page.steer(Vector2i.DOWN)
	check(page.line == 2, "the button that goes on is out of reach")
	page.change(1)
	check(page.section == 1 and page.line == 0, "the other section")
	page.free()


func test_a_row_that_does_not_count_is_greyed_out_and_skipped() -> void:
	var on: Array[bool] = [false]
	var rows: Array[SettingsPage.Row] = []
	for i: int in 3:
		rows.append(SettingsPage.Row.choice("Test", "sound", "", func() -> int: return 0, func(_to: int) -> void: pass, 0, ["Yes", "No"]))
	rows[1].usable = func() -> bool: return on[0]
	var page: SettingsPage = _page(rows)
	page.refresh()
	check(page._lines[1].words.get_theme_color("font_color") == SettingsPage.OFF, "the wrong row is grey")
	page.steer(Vector2i.DOWN)
	check(page.line == 2, "went to %d" % page.line)
	page.steer(Vector2i.UP)
	check(page.line == 0, "back at %d" % page.line)
	on[0] = true
	page.steer(Vector2i.DOWN)
	check(page.line == 1, "still skipped")
	page.free()


func test_a_slider_stops_at_both_ends_and_goes_back_to_normal() -> void:
	var settings := GameSettings.new()
	var page: SettingsPage = _page([SettingsPage.Row.slider("Test", "sound", "", func() -> int: return settings.picks[0], func(to: int) -> void: settings.set_slider(0, to), 50)])
	for i: int in 30:
		page.steer(Vector2i.RIGHT)
	check(settings.picks[0] == 100, "went to %d" % settings.picks[0])
	for i: int in 30:
		page.steer(Vector2i.LEFT)
	check(settings.picks[0] == 0 and page._lines[0].value.text == "0", "went to %d" % settings.picks[0])
	page.reset()
	check(settings.picks[0] == 50, "reset to %d" % settings.picks[0])
	page.free()


## Up from the first line are the presets, and one can be saved with a name.
func test_saving_a_preset_on_the_screen() -> void:
	var settings := GameSettings.new()
	var page: SettingsPage = _page([SettingsPage.Row.slider("Test", "sound", "", func() -> int: return settings.picks[0], func(to: int) -> void: settings.set_slider(0, to), 50)], "Start")
	page.add_presets(settings, func() -> void: pass)
	page.steer(Vector2i.RIGHT)
	page.steer(Vector2i.UP)
	check(page.line == SettingsPage.PRESET and page._preset.text == "Custom", "not on the presets: %d" % page.line)
	page.accept()
	check(page._box.visible, "nobody asked for a name")
	page._box._field.text = "Arcade"
	page._box._save()
	check(page._box.visible and settings.saved.is_empty(), "Arcade was written over")
	page._box._field.text = "Goon Hockey"
	page._box._save()
	check(not page._box.visible and page._preset.text == "Goon Hockey", "it is called " + page._preset.text)
	page.accept()
	page._box.removed.emit()
	check(settings.saved.is_empty() and page._preset.text == "Custom", "it is still there")
	page.free()


func test_the_stick_goes_to_what_is_beside_and_not_below() -> void:
	var from := Rect2(100, 100, 400, 100)
	var below := Rect2(300, 220, 200, 80)
	var beside := Rect2(900, 130, 200, 60)
	var far_down := Rect2(900, 700, 200, 60)
	check(ButtonRing.next_to(from, [below, beside], Vector2i.RIGHT, true) == 1, "right does not go to what is beside it")
	check(ButtonRing.next_to(from, [below], Vector2i.RIGHT, true) < 0 and ButtonRing.next_to(from, [below], Vector2i.RIGHT, false) < 0, "right goes to what is below")
	check(ButtonRing.next_to(from, [far_down], Vector2i.RIGHT, false) < 0, "right goes far down")
	check(ButtonRing.next_to(from, [beside, below], Vector2i.DOWN, true) == 1, "down does not go to what is below it")
