extends TestCase
## The made-up teams and who meets whom.


func test_every_team_is_whole() -> void:
	var names: Dictionary[String, bool] = {}
	for which: int in League.size():
		var kit: TeamData = League.club(which)
		var file: String = League.CLUBS[which].get_file().get_basename()
		check(kit != null and kit.crest != null, "%s has no crest" % file)
		for word: String in [kit.city, kit.nickname, kit.short_name]:
			check(word != "" and not names.has(word), "%s is used twice or empty" % word)
			names[word] = true
		check(kit.short_name.length() == 3, "%s is not three letters" % kit.short_name)
		check(kit.player_names.size() == 10 and kit.player_numbers.size() == 10, "%s does not have 10 men" % file)
		var numbers: Dictionary[int, bool] = {}
		for number: int in kit.player_numbers:
			numbers[number] = true
		check(numbers.size() == 10, "%s has a number twice" % file)
		for path: String in ["res://assets/textures/ribbon_%s.png", "res://assets/menu/%s.jpg", "res://assets/menu/%s_white.jpg"]:
			check(ResourceLoader.exists(path % file), "missing " + path % file)


func test_two_teams_never_look_the_same() -> void:
	for a: int in League.size():
		for b: int in League.size():
			for home: int in 2:
				if a == b:
					continue
				var meet := League.Matchup.new(a, b, home)
				check(League.kit(meet, home) == League.club([a, b][home]), "the home team changed its jerseys")
				var ours: Color = League.kit(meet, 0).main_colour
				var theirs: Color = League.kit(meet, 1).main_colour
				check(League._seen(ours).distance_to(League._seen(theirs)) > 0.45, "%s and %s look alike" % [League.club(a).nickname, League.club(b).nickname])


func test_cycling_goes_round_and_skips_the_other_team() -> void:
	for way: int in [-1, 1]:
		var seen: Dictionary[int, bool] = {}
		var at: int = 0
		for i: int in League.size() - 1:
			at = League.next(at, way, 3)
			check(at != 3, "landed on the other team")
			seen[at] = true
		check(seen.size() == League.size() - 1 and at == 0, "a full turn saw %d teams" % seen.size())


func test_both_ends_of_an_online_game_agree_on_the_teams() -> void:
	var setup := LobbySetup.new()
	setup.team = 6
	setup.foe = 2
	var p := Packet.new()
	setup.write(p)
	var heard: LobbySetup = LobbySetup.read(Packet.from(p.bytes))
	check(heard != null and heard.team == 6 and heard.foe == 2, "the teams did not arrive")
	setup.foe = 6
	p = Packet.new()
	setup.write(p)
	check(LobbySetup.read(Packet.from(p.bytes)) == null, "a team may not play itself")
	# The host's view and the versus friend's: the same two jerseys, the other way round.
	var host := League.Matchup.new(0, 5, 0)
	var friend := League.Matchup.new(5, 0, 1)
	for side: int in 2:
		check(League.kit(host, side) == League.kit(friend, 1 - side), "they see different jerseys")
