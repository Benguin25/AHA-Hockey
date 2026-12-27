extends Node
## One of two real copies of the game playing each other on this PC, with the
## computer at the keyboard. tools/online_check.ps1 starts both.
## Args after "--": role(host|friend) mode(versus|coop) ping leaver(host|friend|crash) folder
## A sixth arg "door" makes the host call the friend with a friend code.
## Leaver "crash" plays to the end, starts another game, and then the friend's dies without a goodbye.


## Plays from what is on its own screen, like a person would.
class Bot:
	extends LocalInput
	var main: Main
	var used := SkaterInput.new()

	func read(_aim: Vector3, _attack_dir: float) -> SkaterInput:
		var s: MatchSim = main.sim
		if s.phase == MatchSim.Phase.OVER:
			return SkaterInput.new()
		s.plans[main.seat.team].update(s)
		used = s._brains[main.seat.skater].think(s, s.skaters[main.seat.skater])
		return used


var _main: Main
var _args: PackedStringArray
var _folder: String
var _frames: Array[float] = []


func _ready() -> void:
	GameSettings.keep_file = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_args = OS.get_cmdline_user_args()
	_folder = _args[4]
	Online.only_this_pc = true
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	AudioServer.set_bus_mute(0, true)
	var bot := Bot.new()
	bot.main = _main
	# Whatever is saved on this PC, start from Normal.
	_main.settings.refs = GameSettings.preset(GameSettings.NORMAL).refs
	_main.settings.picks = GameSettings.preset(GameSettings.NORMAL).picks.duplicate()
	_main.settings.custom.clear()
	# Each of them brings a player he made.
	var star := CreatedPlayer.new()
	star.name = "HOSTSTAR" if _args[0] == "host" else "BUDSTAR"
	star.number = 98 if _args[0] == "host" else 97
	star.left = _args[0] == "host"
	star.turn_skill(0, 20)
	_main.settings.made = [star] as Array[CreatedPlayer]
	_main.settings.starring = 0
	_main.online.star = star
	_main.add_child(bot)
	_main._input = bot
	_main._net_tuning.fake_ping = 0.0 if _args[0] == "host" else float(_args[2])
	_main._net_tuning.fake_jitter = 0.0 if _args[0] == "host" else float(_args[2]) / 8.0
	_main._net_tuning.fake_loss = 0.0 if _args[0] == "host" else 2.0
	_run()


func _process(delta: float) -> void:
	_frames.append(delta)


func _run() -> void:
	var hosting: bool = _args[0] == "host"
	var ticket: String = _folder + "/invite.txt"
	if hosting:
		_main.menu.mode = Link.Mode.VERSUS if _args[1] == "versus" else Link.Mode.COOP
		_main.menu.open_host()
		_main.online.player_name = "HOSTY"
		_main.menu.host_opened.emit()
		_main.menu.invite_copied.emit()
		await _shot("lobby")
		if _by_door():
			while not FileAccess.file_exists(ticket) or FileAccess.get_file_as_string(ticket) == "":
				await get_tree().process_frame
			_main.menu.friend_code_pasted.emit(FileAccess.get_file_as_string(ticket))
		else:
			FileAccess.open(ticket, FileAccess.WRITE).store_string(_main.online.invite)
		while not _main.online.connected():
			await get_tree().process_frame
		await _until(func() -> bool: return _main.online.status_there() == "NOT READY")
		await _shot("lobby_friend")
		_main.menu.open_shared()
		await _shot("rules")
		await get_tree().create_timer(1.0).timeout
		# Two clicks on the back arrow beside Periods.
		_main.menu._shared_list._go_to(2)
		for i: int in 2:
			_main.menu._shared_list._arrow_buttons[0].pressed.emit()
		# And from Normal to Arcade.
		_main.menu._shared_list._go_to(3)
		_main.menu._shared_list.steer(Vector2i.RIGHT)
		await get_tree().create_timer(1.5).timeout
		await _shot("rules_changed")
		_main.menu.open_lobby()
		# He changes his own team, and the friend changes his.
		_main.menu._teams.cycle(0, -1)
		await _until(_main.online.can_start)
		print("host: plays %d in %d against %d in %d" % [_main.menu.lineup.team, _main.menu.lineup.wear.x, _main.menu.lineup.foe, _main.menu.lineup.wear.y])
		await _shot("lobby_ready")
		_main.menu.host_started.emit()
	else:
		_main.menu._show(Menu.Page.ONLINE)
		await _shot("online")
		_main.menu.open_join()
		if _by_door():
			await _shot("before_code")
			_main.menu.friend_code_wanted.emit()
			await _shot("code")
			FileAccess.open(ticket, FileAccess.WRITE).store_string(_main.online.invite)
		while not _by_door() and not FileAccess.file_exists(ticket) or FileAccess.get_file_as_string(ticket) == "":
			await get_tree().process_frame
		_main.online.player_name = "BUDDY"
		if not _by_door():
			_main.menu.invite_pasted.emit(FileAccess.get_file_as_string(ticket))
		await _shot("joining")
		await _until(func() -> bool: return _main.online.setup() != null and _main.online.friend_name() == "HOSTY")
		await get_tree().create_timer(0.4).timeout
		await _shot("rules")
		var first: int = _main.online.setup().minutes
		await _until(func() -> bool: return _main.online.setup().minutes != first)
		await get_tree().create_timer(0.8).timeout
		print("friend: watches the rules %s, on line %d" % [_main.menu._page == Menu.Page.RULES, _main.menu._rules_list.line])
		await _shot("rules_changed")
		await _until(func() -> bool: return _main.menu._page == Menu.Page.TEAMS)
		await get_tree().create_timer(0.5).timeout
		await _shot("lobby")
		if _args[1] == "versus":
			for i: int in 3:
				_main.menu._teams.cycle(0, 1)
				_main.menu._teams.change(1)
			await get_tree().create_timer(1.0).timeout
			await _shot("lobby_picked")
		print("friend: plays %d in %d against %d in %d" % [_main.menu.lineup.team, _main.menu.lineup.wear.x, _main.menu.lineup.foe, _main.menu.lineup.wear.y])
		_main.menu.ready_pressed.emit()
		await get_tree().process_frame
		await _shot("lobby_ready")
	while _main._demo:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	await _shot("intro")
	_main._skip_shot()
	AudioServer.set_bus_mute(0, true)
	while not _main.online.link().playing():
		await get_tree().process_frame
	print("%s: %s style, huge hits from %.2f, %d ticks a second" % [_args[0], GameSettings.style_name(_main.online.setup().rules),
		_main.sim.tuning.smash_force, Engine.physics_ticks_per_second])
	for side: int in 2:
		var kit: TeamData = League.team(side)
		print("%s: side %d starts with %s #%d and %s, speed %s" % [_args[0], side, kit.player_names[0], kit.player_numbers[0], kit.player_names[1], _main.sim.skills_of(side, 0)[0]])
	_frames.clear()
	if _args[3] in ["crash", "none", "both", "one"]:
		await _to_the_end(hosting)
		return
	# The same moments of the match on both screens.
	for tick: int in [420, 600, 780, 960, 1140]:
		while _main.sim.tick_count < tick:
			await get_tree().physics_frame
		await _shot("play_%d" % tick)
	if not hosting:
		_main.menu.open_pause(Menu.Role.FRIEND, _main.sim)
		_main.online.link().set_paused(true)
	await get_tree().create_timer(0.7).timeout
	await _shot("paused")
	if not hosting:
		_main._resume()
	_frames.clear()
	await get_tree().create_timer(4.0).timeout
	_frames.sort()
	if _args[3] == _args[0]:
		# The other one is a moment behind.
		await get_tree().create_timer(1.5).timeout
	print("%s: score %s, ping %.0f ms, slowest 1%% of frames %.1f ms, playing %s" % [_args[0], _main.sim.score,
		_main.online.link().ping(), _frames[int(_frames.size() * 0.99)] * 1000.0, _main.online.link().playing()])
	if _args[3] == _args[0]:
		_main.online.close()
		get_tree().quit()
		return
	while _main.online.link() != null:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	await _shot("alone")
	var before: int = _main.sim.tick_count
	await get_tree().create_timer(2.0).timeout
	print("%s: after the other left: connected %s, ticks went on by %d" % [_args[0], _main.online.connected(), _main.sim.tick_count - before])
	_main.online.close()
	get_tree().quit()


func _to_the_end(hosting: bool) -> void:
	await get_tree().create_timer(2.0).timeout
	if hosting:
		_main.sim.period = 3
		_main.sim.clock = 0.5
		_main.sim.score[0] = 2
		_main.sim.phase = MatchSim.Phase.PLAY
	while _main.sim.phase != MatchSim.Phase.OVER:
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	await _shot("winners")
	await _until(func() -> bool: return _main.menu.visible)
	await get_tree().create_timer(0.5).timeout
	await _shot("result")
	print("%s: finished %s, shots %s" % [_args[0], _main.sim.score, _main.stats.shots])
	# Through the lobby into a second game, on the big rink this time.
	_main.menu.lobby_opened.emit()
	if hosting:
		_main.settings.players = 1
		_main._propose()
		await _until(_main.online.can_start)
		await _shot("lobby_again")
		_main.menu.host_started.emit()
		_main.settings.players = 0
	else:
		await _until(func() -> bool: return _main.online.setup().rules[0] == 1)
		_main.menu.ready_pressed.emit()
		await get_tree().process_frame
		await _shot("lobby_again")
	await _until(func() -> bool: return not _main._demo)
	await get_tree().create_timer(0.5).timeout
	_main._skip_shot()
	while _main.sim.tick_count < 400:
		await get_tree().physics_frame
	await _shot("second_game")
	print("%s: second game runs, score %s" % [_args[0], _main.sim.score])
	if not hosting:
		OS.kill(OS.get_process_id())
	var since: int = Time.get_ticks_msec()
	while _main.online.link() != null:
		await get_tree().process_frame
	var before: int = _main.sim.tick_count
	await get_tree().create_timer(1.0).timeout
	print("host: noticed the crash after %.1f s, game went on by %d ticks" % [(Time.get_ticks_msec() - since) / 1000.0 - 1.0, _main.sim.tick_count - before])
	get_tree().quit()


func _by_door() -> bool:
	return _args.size() > 5 and _args[5] == "door"


func _until(done: Callable) -> void:
	while not done.call():
		await get_tree().process_frame


func _shot(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [_folder, _args[0], title], 0.9)
