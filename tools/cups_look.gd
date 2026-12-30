extends Node
## Pictures of the Play screen, the leagues, tournaments and short seasons, into screenshots/cups.
## Run: SIZE=1280x720 tools/draw.sh res://tools/cups_look.tscn [the first letters of the ones you want]

var _menu: Menu
var _out: String = ""
var _only: PackedStringArray


func _ready() -> void:
	GameSettings.keep_file = true
	_only = OS.get_cmdline_user_args()
	_out = ProjectSettings.globalize_path("res://screenshots/cups/")
	DirAccess.make_dir_recursive_absolute(_out)
	FileAccess.open(ProjectSettings.globalize_path("res://screenshots/.gdignore"), FileAccess.WRITE).close()
	_menu = Menu.new()
	add_child(_menu)
	_menu.build(GameSettings.new())
	_menu._show(Menu.Page.KINDS)
	for mode: PlayPage.Mode in [PlayPage.Mode.CUP, PlayPage.Mode.REF, PlayPage.Mode.SHOOTOUT] as Array[PlayPage.Mode]:
		_menu._kinds.open(mode)
		await _shot("a_play_%d" % mode)
	_menu.at_cup = true
	_menu._new_club = 33
	_menu._open_new_season()
	await _shot("b_new_cup")
	_menu.cup = Season.begin_cup(33, League.teams_of(League.Group.INTERNATIONAL), 2, 5)
	_menu.open_cup()
	await _shot("c_cup")
	_menu.cup.sim_round()
	_menu.cup.sim_day()
	_menu.open_cup()
	await _shot("d_cup_later")
	_menu.cup = Season.begin_cup(2, Season.draw_field([2] as Array[int], League.teams_of(League.Group.AHA), 16, 5), 1, 5)
	_menu.cup.sim_all()
	_menu.open_cup()
	await _shot("e_cup_16")
	_menu.at_cup = false
	_menu._new_plan.league = League.Group.INTERNATIONAL
	_menu._open_new_season()
	await _shot("f_new_season")
	_menu.season = Season.begin(33, 20, 5, null, _menu._new_plan)
	_menu.season.sim_games(12)
	_menu.open_season()
	_menu._season._show_view(SeasonPage.View.TABLE)
	await _shot("g_table_8")
	_menu.season = Season.begin(3, 20, 5)
	_menu.season.sim_games(12)
	_menu.open_season()
	_menu._season._show_view(SeasonPage.View.TABLE)
	await _shot("h_table_32")
	_menu._roster.which = 32
	_menu._open_players()
	await _shot("i_roster")
	_menu.settings.team = 34
	_menu.settings.foe = 37
	_menu._open_teams()
	_menu._teams.gather()
	_menu._teams._go_to(-1)
	await _shot("j_teams")
	await _friends()
	get_tree().quit()


## The online screens, with friends who are not really there.
func _friends() -> void:
	var tuning: NetTuning = load("res://tuning/net.tres") as NetTuning
	var hall: LoopTransport = LoopTransport.hall()
	var online := Online.new(tuning)
	online.host = HostLink.new(hall, tuning)
	online.host.name_here = "HOSTY"
	_menu._online = online
	var setup := LobbySetup.new()
	setup.step = LobbySetup.Step.NIGHT
	online.host.propose(setup)
	var friends: Array[JoinLink] = []
	for name: String in ["BUDDY", "PALTWO", "BIGPAL"]:
		friends.append(JoinLink.new(hall.let_in(), tuning))
		friends.back().name_here = name
		_talk(online.host, friends)
	_menu._new_club = 32
	var night: Night = _menu._new_night(true)
	night.own = true
	online.host.open_night(night)
	_talk(online.host, friends)
	friends[1].set_stage(Link.Stage.READY)
	_talk(online.host, friends)
	_menu.open_night()
	await _shot("k_pick")
	night.draw(5)
	online.host.open_night(night)
	_talk(online.host, friends)
	friends[2].go_away(true)
	friends[0].set_stage(Link.Stage.READY)
	_talk(online.host, friends)
	_menu.open_night()
	await _shot("l_night_host")
	online.host = null
	online.join = friends[0]
	_menu.open_night()
	await _shot("m_night_friend")


func _talk(host: HostLink, friends: Array[JoinLink]) -> void:
	for i: int in 6:
		var now: float = Time.get_ticks_msec() + i * 20.0
		host.poll(now)
		for friend: JoinLink in friends:
			friend.poll(now)


func _shot(title: String) -> void:
	if not _only.is_empty() and title.left(1) not in _only:
		return
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + title + ".png")
