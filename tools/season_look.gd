extends Node
## Pictures of the season screens, through real clicks on the real menu, into screenshots/season.
## Run: godot --path . --windowed --resolution 1920x1080 res://tools/season_look.tscn

var _menu: Menu
var _out: String = ""


func _ready() -> void:
	GameSettings.keep_file = true
	_out = ProjectSettings.globalize_path("res://screenshots/season/")
	DirAccess.make_dir_recursive_absolute(_out)
	FileAccess.open(ProjectSettings.globalize_path("res://screenshots/.gdignore"), FileAccess.WRITE).close()
	_menu = Menu.new()
	add_child(_menu)
	_menu.build(GameSettings.new())
	_menu.open_main()
	await _shot("0_main")
	_menu._open_new_season()
	await _shot("1_new")
	_menu._new_club = 3
	for length: int in [20, 82]:
		_menu.season = Season.begin(3, length, 4)
		_menu.open_season()
		await _shot("2_start_%d" % length)
	_menu.season = Season.begin(3, 20, 4)
	_menu.open_season()
	var page: SeasonPage = _menu._season
	for i: int in 6:
		page._more.pressed.emit()
	await _shot("3_count")
	_sim(page)
	await _shot("4_skipped")
	page._views[1].pressed.emit()
	await _shot("5_table")
	page._less.pressed.emit()
	_sim(page)
	await _shot("6_playoffs_out")
	_menu.season = Season.begin(12, 41, 4)
	_menu.season.sim_games(41)
	_menu.open_season()
	await _shot("7_playoffs_in")
	_sim(page)
	page._more.pressed.emit()
	await _shot("8_after_one")
	_sim(page)
	page._less.pressed.emit()
	_sim(page)
	await _shot("9_over")
	page._views[0].pressed.emit()
	await _shot("9b_calendar_after")
	get_tree().quit()


func _shot(title: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + title + ".png")


## Without the show: these are pictures of the season itself.
func _sim(page: SeasonPage) -> void:
	page._sim.pressed.emit()
	page._show.shut()
