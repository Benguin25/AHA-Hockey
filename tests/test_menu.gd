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
