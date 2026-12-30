extends "res://tools/lobby_look.gd"
## Pictures of everything about friends: the Online page, the ways into a game, the invites in
## the lobby and the card that comes up when somebody invites you.
## Run: tools/draw.sh res://tools/friends_look.tscn


func _friend(i: int, name: String, club: int) -> Friend:
	var who := Friend.new(500 + i)
	who.name = name
	who.club = club
	who.kept = true
	who.addresses = ["127.0.0.1"]
	who.port = 9
	who.next_call = INF
	_main.online.phone.book.friends.append(who)
	return who


func _on(who: Friend, doing: Friend.Doing, people: int = 0) -> void:
	who.line = LoopTransport.pair()[0]
	who.doing = doing
	who.people = people


func _as_host() -> void:
	_main.settings.player_name = "BEN"
	_main._use_settings()
	var online: Online = _main.online
	_menu.open_friends()
	await _wait(0.4)
	await _shot("lobby_nobody")
	online.close()
	var all: Array[Friend] = [_friend(0, "ZACH", 19), _friend(1, "MIKE", 26), _friend(2, "BIG TOMMY", 13), _friend(3, "DANNY", 15), _friend(4, "STEVE", 27),
		_friend(5, "LUCAS", 2), _friend(6, "THE GOALIE", 8), _friend(7, "OWEN", 11)]
	_menu.open_friends()
	await _wait(0.2)
	_on(all[0], Friend.Doing.LOBBY, 2)
	_on(all[1], Friend.Doing.MENU)
	_on(all[2], Friend.Doing.PLAYING)
	_menu.show_online(online)
	await _shot("online_page")
	_menu._lobby._go_to(1)
	_menu._lobby.press_square()
	online._read_code("not a code")
	await _shot("online_wrong")
	var code: String = online.phone.code
	online.phone.code = ""
	online.phone._opener = PortOpener.new()
	online.phone._asking = true
	online.phone.is_open = false
	online._tell("")
	_menu.show_online(online)
	await _shot("online_making")
	online.phone._asking = false
	online.phone.code = code
	online.target = all[3]
	for way: Online.Way in [Online.Way.CALLING, Online.Way.OTHER_WAY, Online.Way.ASKING]:
		online.way = way
		online.phone.is_open = way != Online.Way.ASKING
		online._tell("DANNY has to accept." if way == Online.Way.ASKING else "")
		_menu.open_join()
		await _shot("way_%d" % way)
	online.close()
	_menu.open_friends()
	_pal(0, online.phone.code)
	await _wait(0.6)
	all[1].invited = true
	_on(all[4], Friend.Doing.MENU)
	online._fetching.append(all[4])
	online._say_where_we_are()
	await _shot("lobby_invites")
	_menu.go_back()
	await _shot("main_invites")
	_menu.open_friends()
	online.phone.is_open = false
	online.phone._opener = PortOpener.new()
	online.phone._asking = true
	online.phone.code = ""
	online._fetching.clear()
	all[1].invited = false
	_pals[0].close()
	await _wait(0.4)
	_menu.show_online(online)
	await _shot("lobby_making")
	online.phone._asking = false
	online.close()
	online.always_on = true
	_menu.open_pro()
	online._on_rang(all[0], false)
	await _shot("ring_invite")
	online._on_rang(all[1], true)
	_menu._open_settings()
	_menu._settings_list.go_to_section(4)
	await _shot("ring_asks")
	online.refuse_ring()
	online.refuse_ring()
	_menu._settings_list.go_to_section(3)
	await _shot("chirps")
	_menu._ask_chirp(1)
	await _shot("chirp_typed")
