extends Node
## One of two to four real copies of the game playing each other on this PC, with the
## computer at the keyboard. tools/online_check.ps1 starts both.
## Args after "--": role(host|friend|friend2|friend3) mode(versus|coop) ping leaver(host|friend|crash) folder way people
## The way "door" makes the host call the first friend with that friend's code. The others use the host's.
## Leaver "goals" scores once for each side and prints which camera each screen shows, while everybody mashes a button.
## Leaver "stars" plays to the end, and then one after the other presses skip.
## Leaver "drop" breaks the first friend's line without a word, and he has to find his way back by himself.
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


const NAMES: Dictionary[String, String] = {"alone": "ALONE", "host": "HOSTY", "friend": "BUDDY", "friend2": "PALTWO", "friend3": "PALTHREE"}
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
	if _people() > 2:
		# One graphics card draws them all.
		_main.settings.graphics = 0
		_main._use_settings()
	# Each of them brings a player he made.
	var star := CreatedPlayer.new()
	star.name = "HOSTSTAR" if _args[0] == "host" else NAMES[_args[0]].left(5) + "STAR"
	star.number = 98 if _args[0] == "host" else 97 - _args[0].hash() % 9
	star.left = _args[0] == "host"
	star.turn_skill(0, 20)
	_main.settings.made = [star] as Array[CreatedPlayer]
	_main.settings.starring = 0
	_main.online.star = star
	_main.add_child(bot)
	_main._keys = bot
	_main._net_tuning.fake_ping = 0.0 if _args[0] == "host" else float(_args[2])
	_main._net_tuning.fake_jitter = 0.0 if _args[0] == "host" else float(_args[2]) / 8.0
	_main._net_tuning.fake_loss = 0.0 if _args[0] == "host" else 2.0
	if OS.has_environment("FAIR"):
		# The host has to measure the ping himself, so the bad line is at his end.
		_main.settings.fair_online = true
		_main._net_tuning.fake_ping = float(_args[2]) if _args[0] == "host" else 0.0
	else:
		_main.settings.fair_online = false
	_run()


func _process(delta: float) -> void:
	_frames.append(delta)


func _run() -> void:
	var hosting: bool = _args[0] == "host"
	var ticket: String = _folder + ("/invite_all.txt" if _args[0] in ["friend2", "friend3"] and _args[5] == "door" else "/invite.txt")
	if hosting:
		_main.menu.mode = Link.Mode.VERSUS if _args[1] == "versus" else Link.Mode.COOP
		_main.online.player_name = "HOSTY"
		_main.menu.host_now()
		await _shot("lobby")
		if _by_door():
			while not FileAccess.file_exists(ticket) or FileAccess.get_file_as_string(ticket) == "":
				await get_tree().process_frame
			_main.menu.code_pasted.emit(FileAccess.get_file_as_string(ticket))
		if not _by_door() or _people() > 2:
			FileAccess.open(_folder + "/invite_all.txt" if _by_door() else ticket, FileAccess.WRITE).store_string(_main.online.phone.code)
		while not _main.online.connected():
			await get_tree().process_frame
		await _until(_all_in)
		await get_tree().create_timer(0.3).timeout
		await _shot("lobby_friend")
		_main.menu.open_shared()
		await _shot("rules")
		await get_tree().create_timer(1.0).timeout
		# Two clicks on the back arrow beside Periods.
		_main.menu._shared_list._go_to(3)
		for i: int in 2:
			_main.menu._shared_list._lines[3].arrow_buttons[0].pressed.emit()
		# And from Normal to Arcade.
		_main.menu._shared_list._go_to(SettingsPage.PRESET)
		_main.menu._shared_list.steer(Vector2i.RIGHT)
		await get_tree().create_timer(1.5).timeout
		await _shot("rules_changed")
		if OS.has_environment("KIND"):
			# One of the other modes (GameSettings.Kind).
			_main.settings.kind = int(OS.get_environment("KIND")) as GameSettings.Kind
			_main.settings.lengths[_main.settings.kind] = GameSettings.LENGTHS[_main.settings.kind][0]
			_main.menu._changed()
			await get_tree().create_timer(0.5).timeout
		_main.menu.open_sides()
		# He goes to the left and changes his own team, and the friend changes his.
		_main.menu._teams.steer(Vector2i.LEFT)
		_main.menu._teams.cycle(0, -1)
		await _until(_main.online.can_start)
		print("host: plays %d in %d against %d in %d" % [_main.menu.lineup.team, _main.menu.lineup.wear.x, _main.menu.lineup.foe, _main.menu.lineup.wear.y])
		await _shot("lobby_ready")
		_main.menu.host_started.emit()
	else:
		_main.menu.open_main()
		await _shot("online")
		_main.online.player_name = NAMES[_args[0]]
		_main.online.looking = true
		await _until(func() -> bool: return _main.online.phone.code != "")
		if _by_door():
			await _shot("code")
			FileAccess.open(ticket, FileAccess.WRITE).store_string(_main.online.phone.code)
			await _until(func() -> bool: return _main.menu._ring.visible)
			await _shot("invited")
			_main.menu._answer_ring(true)
		while not _by_door() and not FileAccess.file_exists(ticket) or FileAccess.get_file_as_string(ticket) == "":
			await get_tree().process_frame
		if not _by_door():
			_main.menu.paste(FileAccess.get_file_as_string(ticket))
		await _shot("joining")
		await _until(func() -> bool: return _main.online.setup() != null and _main.online.friend_name().begins_with("HOSTY"))
		await get_tree().create_timer(0.4).timeout
		await _shot("rules")
		var first: int = _main.online.setup().minutes
		await _until(func() -> bool: return _main.online.setup().minutes != first)
		await get_tree().create_timer(0.8).timeout
		print("%s: watches the rules %s, on line %d" % [_args[0], _main.menu._page == Menu.Page.RULES, _main.menu._rules_list.line])
		await _shot("rules_changed")
		await _until(func() -> bool: return _main.menu._page == Menu.Page.TEAMS)
		await get_tree().create_timer(0.5).timeout
		await _shot("lobby")
		# Two on two, or all against the computer, or one against the other.
		var half: int = 0 if _args[1] == "coop" or _people() == 4 and _args[0] == "friend2" else 1
		_main.menu._take_half(half)
		await _until(func() -> bool: return _main.online.link().half_of(_main.online.link().myself) == half)
		if _args[1] == "versus" and half == 1:
			for i: int in 3:
				_main.menu._teams.cycle(0, 1)
				_main.menu._teams.change(1)
			await get_tree().create_timer(1.0).timeout
			await _shot("lobby_picked")
		print("%s: plays %d in %d against %d in %d" % [_args[0], _main.menu.lineup.team, _main.menu.lineup.wear.x, _main.menu.lineup.foe, _main.menu.lineup.wear.y])
		await get_tree().create_timer(2.5).timeout
		_main.menu.ready_pressed.emit()
		await get_tree().create_timer(0.3).timeout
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
	if _args[3] == "stars":
		await _stars(hosting)
		return
	if _args[3] == "goals":
		await _goals(hosting)
		return
	if _args[3] == "drop":
		await _drop(hosting)
		return
	if hosting:
		_say_fair()
	# The same moments of the match on both screens.
	for tick: int in [420, 600, 780, 960, 1140]:
		while _main.sim.tick_count < tick:
			await get_tree().physics_frame
		await _shot("play_%d" % tick)
	if _args[0] == "friend":
		_main.menu.open_pause(Menu.Role.FRIEND, _main.sim)
		_main.online.link().set_paused(true)
	await get_tree().create_timer(0.7).timeout
	await _shot("paused")
	if _args[0] == "friend":
		_main._resume()
	_frames.clear()
	await get_tree().create_timer(4.0).timeout
	_frames.sort()
	if _args[3] == _args[0]:
		# The other one is a moment behind.
		await get_tree().create_timer(1.5).timeout
	print("%s: score %s, ping %.0f ms, slowest 1%% of frames %.1f ms, playing %s" % [_args[0], _main.sim.score,
		_main.online.link().ping(), _frames[int(_frames.size() * 0.99)] * 1000.0, _main.online.link().playing()])
	if hosting:
		_say_fair()
	if _args[3] == _args[0]:
		_main.online.close()
		get_tree().quit()
		return
	if _args[3] == "host":
		await _until(func() -> bool: return _main._demo)
		await get_tree().create_timer(1.0).timeout
		await _shot("host_gone")
		print("%s: the host left: in the menu %s, it says '%s'" % [_args[0], _main.menu.visible, _main.online.status])
		get_tree().quit()
		return
	await _until(func() -> bool: return _main.online.link().people.size() < _people())
	await get_tree().create_timer(1.0).timeout
	await _shot("one_left")
	var before: int = _main.sim.tick_count
	await get_tree().create_timer(2.0).timeout
	print("%s: after one left: connected %s, ticks went on by %d" % [_args[0], _main.online.connected(), _main.sim.tick_count - before])
	# Everybody else is done here too.
	await get_tree().create_timer(4.0 if hosting else 0.5).timeout
	_main.online.close()
	get_tree().quit()


func _drop(hosting: bool) -> void:
	await get_tree().create_timer(4.0).timeout
	var link: Link = _main.online.link()
	var since: int = Time.get_ticks_msec()
	if _args[0] == "friend":
		# As if somebody pulled the cable: nothing goes out any more, not even a goodbye.
		var shots_before: int = _main.stats.passes[0] + _main.stats.passes[1]
		var phone: Phone = _main.online.phone
		var host: Friend = _main.online.target
		var where: PackedStringArray = host.addresses
		if host.line is EnetTransport:
			(host.line as EnetTransport)._nets.clear()
			(host.line as EnetTransport)._mine.state = Transport.State.CLOSED
		else:
			(host.line as EnetTransport.Line)._peer.reset()
		host.line.state = Transport.State.CLOSED
		# Nobody answers for a while, neither here nor there.
		host.addresses = ["127.0.0.9"]
		var key: int = phone.book.key
		phone.book.key = 1
		await _until(func() -> bool: return _main._demo)
		await get_tree().create_timer(0.3).timeout
		await _shot("on_the_way")
		print("friend: %s | %s" % [_main.menu._join._title.text, _main.online.status.replace("\n", " ")])
		await get_tree().create_timer(11.0).timeout
		phone.book.key = key
		host.addresses = where
		await _until(func() -> bool: return not _main._demo)
		print("friend: back after %.1f s, passes counted %d and now %d" % [(Time.get_ticks_msec() - since) / 1000.0, shots_before, _main.stats.passes[0] + _main.stats.passes[1]])
	else:
		await _until(func() -> bool: return link.people.size() < _people())
		var at: int = _main.sim.tick_count
		print("%s: noticed after %.1f s: %s" % [_args[0], (Time.get_ticks_msec() - since) / 1000.0, _main.hud._notice])
		await _until(func() -> bool: return link.people.size() == _people())
		print("%s: he is back after %d ticks of play: %s" % [_args[0], _main.sim.tick_count - at, _main.hud._notice])
	await get_tree().create_timer(5.0).timeout
	await _shot("together_again")
	link = _main.online.link()
	print("%s: playing %s, score %s, clock %.0f, seats %s, menu %s" % [_args[0], link.playing(), _main.sim.score, _main.sim.clock,
		(_main._seats if hosting else _main.online.join.forecast.seats).map(func(one: HumanSeat) -> bool: return not one.gone), _main.menu.visible])
	await get_tree().create_timer(3.0 if hosting else 0.5).timeout
	_main.online.close()
	get_tree().quit()


## Everybody is still shooting when it goes in, and later everybody wants to go on.
func _goals(hosting: bool) -> void:
	for side: int in 2:
		await _until(func() -> bool: return _main.sim.phase == MatchSim.Phase.PLAY)
		await get_tree().create_timer(1.0).timeout
		if hosting:
			var way: int = int(MatchSim.attack_dir(side))
			_main.sim.puck.last_touch = _main.sim.skaters.filter(func(s: SkaterState) -> bool: return s.team == side)[0].id
			_main.sim.puck.carrier = PuckState.NOBODY
			_main.sim.puck.pos = Vector3(0.3, 0.3, way * (_main.sim.rink.goal_line_z() - 0.05))
			_main.sim.puck.vel = Vector3(0, 0, way * 25.0)
		await _until(func() -> bool: return _main.sim.phase == MatchSim.Phase.DEAD)
		var since: int = Time.get_ticks_msec()
		var before: String = ""
		var pressed: int = 0
		while _main.sim.phase == MatchSim.Phase.DEAD or _main._replay.showing:
			var now: int = Time.get_ticks_msec() - since
			var says: String = "%s, picks %s, star %d, skip button %s" % [CameraShots.Show.keys()[_main.shots.showing], _main.hud.asks_celly(), _main.sim.star, _main._skip_card.visible]
			if says != before:
				before = says
				print("%s: goal %d, %.2f s: %s" % [_args[0], side, now / 1000.0, says])
			# Mashing for the first second, and once more at 4 seconds in the second goal.
			if now < 1000 and now / 120 >= pressed or side == 1 and now > 4000 and pressed < 100:
				pressed = pressed + 1 if now < 1000 else 100
				for down: bool in [true, false]:
					var key := InputEventJoypadButton.new()
					key.button_index = JOY_BUTTON_A
					key.pressed = down
					Input.parse_input_event(key)
			await get_tree().process_frame
		print("%s: goal %d, %.2f s: play goes on" % [_args[0], side, (Time.get_ticks_msec() - since) / 1000.0])
	await get_tree().create_timer(3.0 if hosting else 0.5).timeout
	_main.online.close()
	get_tree().quit()


## The friends press as soon as the stars are on, and the host three seconds later.
func _stars(hosting: bool) -> void:
	await get_tree().create_timer(6.0).timeout
	if hosting:
		_main.sim.period = 3
		_main.sim.clock = 0.5
		_main.sim.score[0] = 2
		_main.sim.phase = MatchSim.Phase.PLAY
	# Nobody did anything worth a star in so short a game.
	for man: int in 3:
		_main.stats.men[Vector2i(0, man)] = {"goal": 3 - man}
	await _until(func() -> bool: return _main._are_stars_out())
	var since: int = Time.get_ticks_msec()
	await get_tree().create_timer(4.0 if hosting else 1.0).timeout
	for down: bool in [true, false]:
		var key := InputEventJoypadButton.new()
		key.button_index = JOY_BUTTON_A
		key.pressed = down
		Input.parse_input_event(key)
	await get_tree().create_timer(0.5).timeout
	var card: SkipCard = _main._skip_card
	print("%s: pressed, stars on %s, card %s, mine %s, others %s %s" % [_args[0], _main._are_stars_out(), card.visible, card._mine, card._names, card._done])
	await _until(func() -> bool: return _main.menu.visible)
	print("%s: result after %.1f s, page %d" % [_args[0], (Time.get_ticks_msec() - since) / 1000.0, _main.menu._page])
	await get_tree().create_timer(3.0).timeout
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
		await _until(_main.online.host.all_ready)
		_main.menu.open_sides()
		_main.menu._take_half(0)
		await _until(_main.online.can_start)
		await _shot("lobby_again")
		_main.menu.host_started.emit()
		_main.settings.players = 0
	else:
		await _until(func() -> bool: return _main.online.setup().rules[0] == 1)
		await _until(func() -> bool: return _main.online.setup().step == LobbySetup.Step.LOBBY)
		_main.menu.ready_pressed.emit()
		await _until(func() -> bool: return _main.menu._page == Menu.Page.TEAMS)
		_main.menu._take_half(1)
		await _until(func() -> bool: return _main.online.link().myself.seated)
		_main.menu.ready_pressed.emit()
		await _shot("lobby_again")
	await _until(func() -> bool: return not _main._demo)
	await get_tree().create_timer(0.5).timeout
	_main._skip_shot()
	while _main.sim.tick_count < 400:
		await get_tree().physics_frame
	await _shot("second_game")
	print("%s: second game runs, score %s" % [_args[0], _main.sim.score])
	if _args[0] == "friend":
		OS.kill(OS.get_process_id())
	var since: int = Time.get_ticks_msec()
	await _until(func() -> bool: return _main.online.link().people.size() < _people())
	var before: int = _main.sim.tick_count
	await get_tree().create_timer(1.0).timeout
	await _shot("after_crash")
	print("%s: noticed the crash after %.1f s, game went on by %d ticks" % [_args[0], (Time.get_ticks_msec() - since) / 1000.0 - 1.0, _main.sim.tick_count - before])
	await get_tree().create_timer(4.0 if hosting else 0.5).timeout
	get_tree().quit()


func _people() -> int:
	return int(_args[6])


## Everybody is in and has said who he is.
func _all_in() -> bool:
	var others: Array[Person] = _main.online.link().others()
	return others.size() == _people() - 1 and others.all(func(who: Person) -> bool: return who.status() == "NOT READY")


func _by_door() -> bool:
	return _args[5] == "door" and _args[0] in ["host", "friend"]


func _until(done: Callable) -> void:
	while not done.call():
		await get_tree().process_frame


func _shot(title: String) -> void:
	# Without a screen only the way through it is checked.
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [_folder, _args[0], title], 0.9)


func _say_fair() -> void:
	var host: HostLink = _main.online.host
	var sides: Array = host.guests.map(func(g: Guest) -> String: return "team %d playing %s" % [g.person.team, g.is_playing()])
	print("host: at tick %d fair is %s, %s, his keys wait %d ticks" % [_main.sim.tick_count, host.setup.fair, sides, host._fair.wait])
