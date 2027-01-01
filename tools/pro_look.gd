extends Node
## Pictures of Be a Pro, its screens and a game, into screenshots/pro.
## Run: godot --path . --windowed --resolution 1920x1080 res://tools/pro_look.tscn
## With "pages" only the rosters and the controls, with "game" as an argument only the game, with "menus" only the screens, with "intro"
## the start of the game too, with "power" only the corner with a powerup. "new box" is only the penalty box and the letter.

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
	if "game" not in asked and "new" not in asked:
		await _menus()
	if "new" in asked:
		await _new_things()
		get_tree().quit()
		return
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
	menu._pro_creator.change(1)
	await _shot("1_style")
	menu._pro_creator.change(1)
	menu._pro_creator._turn(1)
	await _shot("1_career")
	menu._pro_creator._turn(-1)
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


## The parts of a career that came last: the start in three parts, the trainer, a trade, the box and the letter.
func _new_things() -> void:
	var menu: Menu = _main.menu
	var quick: bool = "box" in OS.get_cmdline_user_args()
	if not quick:
		menu._open_new_pro()
		await _shot("n1_player")
		menu._pro_creator.change(1)
		menu._pro_creator._turn(1)
		menu._pro_creator.steer(Vector2i.DOWN)
		menu._pro_creator._turn(1)
		await _shot("n2_style")
		menu._pro_creator.change(1)
		menu._pro_creator._turn(1)
		await _shot("n3_career")
	var him := CreatedPlayer.new()
	him.name = "TESTY"
	him.number = 34
	menu.career = ProCareer.begin(him, ProLines.Position.WING, 5, 20, 5)
	menu.career._draft(80.0)
	menu.career.cards.clear()
	var hurt := ProNight.new(menu.career.tuning, 0, 1, 1)
	hurt.hurt = true
	hurt.hurt_words = "Hit by Berg in the 2nd period"
	menu.career._see_trainer(hurt)
	menu.open_pro()
	if not quick:
		await _shot("n4_injury")
	menu.career.cards.clear()
	menu.career.out_games = 0
	menu.career.letter = ProCareer.Letter.CAPTAIN
	menu.career.sore_games = 2
	menu.open_pro()
	if not quick:
		await _shot("n5_page")
	menu._pro._trade_box.open(menu.career.club)
	if not quick:
		await _shot("n6_trade")
	menu.career.line = 0
	_main.start_pro_game()
	menu.hide()
	await _wait(1.0)
	_main.light.set_quality(0)
	for node: Node in _main.arena.find_children("*", "MultiMeshInstance3D", true, false):
		(node as Node3D).visible = false
	_main._skip_shot()
	await _wait(1.0)
	var sim: MatchSim = _main.sim
	while not (_main.seat as ProSeat).out:
		_main._skipping = true
		await get_tree().process_frame
	await _wait(4.0)
	var id: int = _main.seat.skater
	sim.ref.penalties.append(Penalty.new(id, 0, "roughing", 36.0, false))
	sim.emit(SimEvent.PENALTY, sim.on_ice(sim.skaters[id].pos), id, 36.0, "roughing", 0)
	sim.blow(0.5, Vector2.ZERO, "penalty")
	while sim.skaters[id].place != SkaterState.Place.BOX or sim.phase != MatchSim.Phase.PLAY:
		await get_tree().process_frame
	await _wait(1.0)
	await _shot("n7_box")
	print("before the skip: %.1f s left, can skip %s" % [(_main.seat as ProSeat).box_left(sim), _main._is_box_skip()])
	_main._skipping = true
	while _main._skipping:
		await get_tree().process_frame
	print("after the skip: %.1f s left, on the ice %s" % [(_main.seat as ProSeat).box_left(sim), sim.skaters[id].place == SkaterState.Place.ICE])
	await _shot("n8_back")
	# The letter, from close by.
	var view: SkaterView = _main._skater_views[id]
	var eye := Camera3D.new()
	_main.add_child(eye)
	var front: Vector3 = Vector3(sim.skaters[id].facing_dir().x, 0, sim.skaters[id].facing_dir().y)
	eye.global_position = view.global_position + front * 1.7 + Vector3(0, 1.7, 0)
	eye.look_at(view.global_position + Vector3(0, 1.25, 0))
	eye.fov = 45.0
	eye.current = true
	get_tree().paused = true
	RenderingServer.render_loop_enabled = true
	for i: int in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + "n9_letter.png")


func _game() -> void:
	var menu: Menu = _main.menu
	var him := CreatedPlayer.new()
	him.name = "TESTY"
	menu.career = ProCareer.begin(him, ProLines.Position.WING, 5, 20, 5)
	menu.career.sim_game()
	menu.career.cards.clear()
	var powers: bool = "power" in OS.get_cmdline_user_args()
	if powers:
		_main.settings.powerups = true
	if powers:
		# The bracket says how long a series is.
		var drafted: ProCareer = menu.career
		for seed_value: int in range(5, 40):
			menu.career = ProCareer.begin(him, ProLines.Position.WING, seed_value, 20, 5)
			while not menu.career.is_resting() and not (menu.career.drafted and menu.career.season.in_playoffs()):
				menu.career.sim_game()
				menu.career.cards.clear()
			if not menu.career.is_resting():
				break
		menu.open_pro()
		menu._pro.view = ProPage.View.TABLE
		menu._pro.refresh()
		await _shot("p_playoffs")
		menu.career = drafted
		# A controller on this PC would press things in here too.
		_main.set_process_input(false)
		_main.set_process_unhandled_input(false)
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
	Pad.on = true
	await _shot("b_bench_pad")
	Pad.on = false
	_main._skipping = true
	while _main._skipping:
		await get_tree().process_frame
	await _wait(1.0)
	await _shot("c_on_ice")
	if powers:
		_main.sim.powers.ready[0] = Powers.Kind.values()[1]
		await _shot("p_power")
		var e := SimEvent.new(SimEvent.PENALTY, 0, Vector3.ZERO, _main.seat.skater)
		e.power = 36.0
		e.detail = "roughing"
		_main.hud._show_penalty(e, _main.sim)
		await _shot("p_banner")
		return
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
