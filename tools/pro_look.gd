extends Node
## Pictures of Be a Pro, its screens and a game, into screenshots/pro.
## Run: godot --path . --windowed --resolution 1920x1080 res://tools/pro_look.tscn
## With "pages" only the rosters and the controls, with "game" as an argument only the game, with "menus" only the screens, with "intro"
## the start of the game too.

var _main: Main
var _out: String = ""


func _ready() -> void:
	GameSettings.keep_file = true
	# Drawing is only switched on for the pictures: it is very slow without a graphics card.
	# Run with --fixed-fps 60 there.
	RenderingServer.render_loop_enabled = false
	_out = ProjectSettings.globalize_path("res://screenshots/pro/")
	DirAccess.make_dir_recursive_absolute(_out)
	FileAccess.open(ProjectSettings.globalize_path("res://screenshots/.gdignore"), FileAccess.WRITE).close()
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	await _wait(1.0)
	var asked: PackedStringArray = OS.get_cmdline_user_args()
	if "game" not in asked:
		await _menus()
	if "menus" not in asked and "pages" not in asked:
		await _game()
	get_tree().quit()


func _menus() -> void:
	var menu: Menu = _main.menu
	await _shot("0_main")
	if "pages" in OS.get_cmdline_user_args():
		menu._show(Menu.Page.PLAYERS)
		menu._roster.open(menu._roster.which)
		await _shot("roster")
		menu._show(Menu.Page.CONTROLS)
		await _shot("controls")
		return
	menu._open_new_pro()
	await _shot("1_new")
	menu._pro_creator._go_to(ProCreator.Line.POSITION)
	menu._pro_creator.line = ProCreator.START
	menu._pro_creator.accept()
	await _shot("2_tryout")
	menu.career.sim_game()
	menu.open_pro()
	await _shot("3_draft")
	while not menu.career.cards.is_empty():
		menu.career.answer(0)
	menu.career.cards.append({"title": "The mascot challenges you", "text": "The team mascot says he can beat you in a dance-off at centre ice. He has been practising.",
		"answers": [["Dance your heart out", "You lose, badly.", {"coach": -2, "fans": 6}], ["Decline politely", "The mascot looks sad.", {"coach": 2, "fans": -2}], ["Check him into the boards", "The crowd gasps.", {"fans": 3}]]})
	menu.open_pro()
	await _shot("4_story")
	menu._pro.accept()
	await _shot("5_outcome")
	menu._pro.accept()
	menu.career.points = 9
	menu._pro.refresh()
	await _shot("6_skills")
	menu.career.sim_game()
	menu.career.cards.clear()
	menu._pro.view = ProPage.View.CAREER
	menu.open_pro()
	await _shot("7_career")
	menu._pro.view = ProPage.View.TABLE
	menu._pro.refresh()
	await _shot("8_table")
	while not menu.career.closed:
		menu.career.cards.clear()
		menu.career.sim_games(10)
	menu.career.cards.clear()
	menu._pro.view = ProPage.View.CAREER
	menu.open_pro()
	await _shot("9_over")


func _game() -> void:
	var menu: Menu = _main.menu
	var him := CreatedPlayer.new()
	him.name = "TESTY"
	menu.career = ProCareer.begin(him, ProLines.Position.WING, 5, 20, 5)
	menu.career.sim_game()
	menu.career.cards.clear()
	_main.start_pro_game()
	menu.hide()
	await _wait(1.0)
	if "intro" in OS.get_cmdline_user_args():
		await _shot("a_intro")
	# The stands are most of the drawing.
	_main.light.set_quality(0)
	for node: Node in _main.arena.find_children("*", "MultiMeshInstance3D", true, false):
		(node as Node3D).visible = false
	_main._skip_shot()
	await _wait(2.0)
	await _shot("b_bench")
	_main._skipping = true
	while _main._skipping:
		await get_tree().process_frame
	await _wait(1.0)
	await _shot("c_on_ice")
	await _wait(5.0)
	await _shot("d_playing")
	_main.sim.skaters[_main.seat.skater].energy = 0.2
	_main.sim.shifts.benches[0].unit_of(_main.seat.skater).clock = 60.0
	await _wait(3.0)
	await _shot("e_called")
	_main.sim.score.assign([4, 2])
	_main.sim.phase = MatchSim.Phase.OVER
	_main._end_game()
	_main._open_result()
	await _shot("f_result")


func _shot(title: String) -> void:
	await _wait(0.5)
	RenderingServer.render_loop_enabled = true
	for i: int in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + title + ".png")
	RenderingServer.render_loop_enabled = false


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
