extends "res://tools/pad_menus.gd"
## The way into an online game, on the host's screen and on a friend's: the name box, the lobby
## with one to four people in it, the rules and picking sides. The others are bare connections on this PC.
## Run: tools/draw.sh res://tools/lobby_look.tscn [friend]

const NAMES: PackedStringArray = ["BEN", "MIKE", "BIG TOMMY"]
var _main: Main
var _pals: Array[Online] = []
var _t: NetTuning
var _bad: int = 0


func _ready() -> void:
	GameSettings.keep_file = true
	Online.only_this_pc = true
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	AudioServer.set_bus_mute(0, true)
	# Drawing without a graphics card would starve the connections: only the pictures are drawn.
	RenderingServer.render_loop_enabled = false
	_menu = _main.menu
	_t = load("res://tuning/net.tres") as NetTuning
	# Three connections and the drawing share this PC. Without a graphics card the full size takes seconds a frame.
	for men: MenuMen in [_menu._men]:
		men._port.msaa_3d = Viewport.MSAA_DISABLED
		men._port.size = MenuMen.SIZE / 3
		men.stretch_shrink = 3
		men.stretch = true
	await _wait(0.5)
	if "friend" in OS.get_cmdline_user_args():
		await _as_friend()
	else:
		await _as_host()
	print("%d wrong" % _bad)
	get_tree().quit()


func _process(_delta: float) -> void:
	for pal: Online in _pals:
		pal.poll()


func _press(what: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = what
		event.pressed = down
		Input.parse_input_event(event)
		await _wait(0.1)


func _shot(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _wait(0.6)
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + title + ".png")
	RenderingServer.render_loop_enabled = false


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds * 2.0).timeout


func _is(ok: bool, words: String) -> void:
	_bad += int(not ok)
	print("ok    " if ok else "WRONG ", words)


func _pal(i: int, invite: String) -> Online:
	var made := Online.new(_t)
	made.player_name = NAMES[i]
	made.club = [1, 5, 9][i]
	made.looking = true
	made.open_join(invite)
	_pals.append(made)
	return made


func _as_host() -> void:
	_main.settings.player_name = GameSettings.NO_NAME
	await _shot("main_alone")
	_menu._boxes._point_at_spot(1)
	_menu._boxes.accept()
	_is(_menu._asker.visible, "the first time it asks for a name")
	await _shot("lobby_name")
	_menu._asker._field.text = "zach"
	_menu._asker.accept()
	_is(_main.settings.player_name == "ZACH" and not _menu._asker.visible, "it is kept")
	await _wait(0.3)
	_is(_menu._side.visible and _main.online.host != null, "+ Invite opens the friends")
	await _shot("lobby_alone")
	for i: int in 3:
		_pal(i, _main.online.phone.code)
		await _wait(0.4)
	await _wait(1.0)
	_is(_main.online.link().people.size() == 4, "all are in")
	await _shot("lobby_four")
	_is(_menu._side._code.disabled, "no more than four")
	_menu.go_back()
	_is(not _menu._side.visible and _menu._page == Menu.Page.MAIN and _main.online.link().people.size() == 4, "back on the main screen, and they are still in")
	_is(not _menu._boxes._can(MenuBoxes.Box.PRO) and _menu._boxes._can(MenuBoxes.Box.POND), "no career with friends, but a pond")
	_is(_pals[0].setup().step == LobbySetup.Step.LOBBY and "picking" in _pals[0].status, "Ben reads '%s'" % _pals[0].status)
	await _shot("main_four")
	_menu._boxes._point_at(MenuBoxes.Box.PRO)
	_menu._boxes.accept()
	_is(_menu._page == Menu.Page.MAIN, "and that button does nothing")
	await _wait(0.3)
	await _wait(0.5)
	_is(_pals[0].setup().box == MenuBoxes.Box.PRO, "Ben sees what the host points at")
	_menu._boxes._point_at(MenuBoxes.Box.PLAY)
	_menu._boxes.accept()
	await _wait(0.3)
	_is(_menu._page == Menu.Page.SHARED and _pals[0].setup().step == LobbySetup.Step.RULES, "on to the rules")
	_menu._shared_list.finished.emit()
	await _wait(0.4)
	_is(_menu._page == Menu.Page.TEAMS and _pals[0].link().half_of(_pals[0].link().myself) == Link.MIDDLE, "all in the middle")
	await _shot("sides_middle")
	var before: int = _menu.lineup.team
	await _press(JOY_BUTTON_X)
	_is(_menu.lineup.team == before, "no random team without a side")
	_menu._teams.steer(Vector2i.RIGHT)
	await _wait(0.4)
	await _press(JOY_BUTTON_X)
	_is(_menu.lineup.team != before and _pals[0].setup().team == _menu.lineup.team, "Square is a random team, and Ben sees it")
	var both := Vector2i(_menu.lineup.team, _menu.lineup.foe)
	await _press(JOY_BUTTON_Y)
	await _press(JOY_BUTTON_X)
	_is(_menu.lineup.team == both.x and _menu.lineup.foe != both.y, "Triangle turns to the computer's team, and Square rolls that one")
	await _shot("sides_alone")
	_pals[0].join.ask_side(0)
	_pals[1].join.ask_side(1)
	await _wait(0.4)
	_is(_menu.lineup.away and _main.online.link().half_of(_main.online.link().people[1]) == 0, "you are on the right, Ben on the left")
	await _shot("sides_some")
	_pals[2].join.ask_side(0)
	await _wait(0.3)
	for pal: Online in _pals:
		pal.join.set_stage(Link.Stage.READY)
	await _wait(0.4)
	_is(_main.online.can_start(), "ready to start")
	await _shot("sides_ready")
	var teams := Vector2i(_menu.lineup.team, _menu.lineup.foe)
	_menu._teams.accept()
	await _wait(0.5)
	_is(not _main._demo and _main._matchup.clubs == teams and _main._matchup.home == 1, "the game is on, and the left team is at home")


func _as_friend() -> void:
	_main.settings.player_name = "ZACH"
	_main._use_settings()
	var host := Online.new(_t)
	host.player_name = "BEN"
	host.club = 1
	host.open_host()
	_pals.append(host)
	# As the host's menu does it.
	host.host.friend_picked.connect(func(team: int, jersey: int) -> void:
		var next: LobbySetup = host.host.setup.copy()
		next.foe = team
		next.wear.y = jersey
		host.host.propose(next))
	var setup := LobbySetup.new()
	setup.step = LobbySetup.Step.LOBBY
	setup.box = MenuBoxes.Box.SEASON
	host.host.propose(setup)
	_menu.paste(host.phone.code)
	await _wait(1.5)
	_is(_menu._page == Menu.Page.LOBBY, "he waits, and sees the host on %s" % MenuBoxes.Box.keys()[_menu._wait._boxes.pointed_at()])
	await _shot("lobby_friend")
	for step: LobbySetup.Step in [LobbySetup.Step.RULES, LobbySetup.Step.SIDES]:
		var next: LobbySetup = host.host.setup.copy()
		next.step = step
		host.host.propose(next)
		await _wait(0.4)
		_is(_menu._page == [Menu.Page.LOBBY, Menu.Page.RULES, Menu.Page.TEAMS][step], "he follows the host to step %d" % step)
	_menu._teams.accept()
	await _wait(0.2)
	_is(_main.online.link().myself.stage != Link.Stage.READY, "no ready without a side")
	host.host.choose_side(host.host.myself, 0)
	_menu._teams.steer(Vector2i.RIGHT)
	await _wait(0.4)
	_is(host.host.half_of(host.host.people[1]) == 1, "he went to the right")
	var before := Vector2i(host.host.setup.team, host.host.setup.foe)
	await _press(JOY_BUTTON_X)
	await _wait(0.3)
	_is(_menu.lineup.team != before.y and _menu.lineup.foe == before.x, "Square is a random team for the friend alone")
	_menu._teams.accept()
	await _wait(0.3)
	_is(host.host.can_start(), "he is ready")
	await _shot("sides_friend")
	_menu._teams.steer(Vector2i.LEFT)
	await _wait(0.3)
	_is(host.host.half_of(host.host.people[1]) == Link.MIDDLE and not host.host.can_start(), "back to the middle")
	host.close("")
	await _wait(0.5)
	_is(_menu._page == Menu.Page.JOIN, "the host is gone, so back to the invite")
	await _shot("lobby_gone")
