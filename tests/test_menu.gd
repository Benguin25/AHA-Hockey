extends TestCase
## The lists of settings.


## Each arrow beside a setting goes its own way, however often it is clicked.
func test_list_arrows_go_both_ways() -> void:
	var at: Array[int] = [3]
	var words: Array[String] = ["Low", "Medium", "High", "Fullscreen"]
	var row := MenuList.Row.new("Test", "sound", "",
		func() -> String: return words[at[0]], func(way: int) -> void: at[0] = posmod(at[0] + way, words.size()))
	var list := MenuList.new()
	list.build("Test", [row, row] as Array[MenuList.Row], "Back")
	list.line = 1
	list.refresh()
	var place: Vector2 = list._arrow_buttons[0].position
	for want: int in [2, 1, 0]:
		list._arrow_buttons[0].pressed.emit()
		list.refresh()
		check(at[0] == want, "back went to %d instead of %d" % [at[0], want])
		check(list._arrow_buttons[0].position == place, "the back arrow moved")
	list._arrow_buttons[1].pressed.emit()
	check(at[0] == 1, "forward went to %d" % at[0])
	list.line = 2
	list.refresh()
	check(not list._arrow_buttons[0].visible, "an arrow is left over on the last line")
	list.free()


func test_a_row_that_does_not_count_is_greyed_out_and_skipped() -> void:
	var on: Array[bool] = [false]
	var turned: Array[int] = [0]
	var rows: Array[MenuList.Row] = []
	for i: int in 3:
		rows.append(MenuList.Row.new("Test", "sound", "", func() -> String: return "Yes", func(way: int) -> void: turned[0] += way))
	rows[1].usable = func() -> bool: return on[0]
	var list := MenuList.new()
	list.build("Test", rows, "Back")
	list.refresh()
	check(list._names[1].modulate == MenuList.OFF and list._names[2].modulate != MenuList.OFF, "the wrong row is grey")
	list.steer(Vector2i.DOWN)
	check(list.line == 2, "went to %d" % list.line)
	list.steer(Vector2i.UP)
	check(list.line == 0, "back at %d" % list.line)
	on[0] = true
	list.steer(Vector2i.DOWN)
	check(list.line == 1, "still skipped")
	list.free()


func test_a_slider_goes_from_0_to_100_and_stops_there() -> void:
	var settings := GameSettings.new()
	var page := SliderPage.new()
	page.build_for(settings)
	page.line = 1
	for i: int in 30:
		page.steer(Vector2i.RIGHT)
	check(settings.picks[0] == 100, "went to %d" % settings.picks[0])
	for i: int in 30:
		page.steer(Vector2i.LEFT)
	page.refresh()
	check(settings.picks[0] == 0 and page._values[1].text == "0", "went to %d" % settings.picks[0])
	page.line = page._sliders.size()
	page.steer(Vector2i.RIGHT)
	check(settings.refs == 55, "penalties went to %d" % settings.refs)
	page.free()
