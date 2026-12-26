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
		for path: String in ["res://assets/textures/ribbon_%s.png", "res://assets/menu/%s.jpg", "res://assets/menu/%s_away.jpg", "res://assets/menu/%s_special.jpg"]:
			check(ResourceLoader.exists(path % file), "missing " + path % file)


func test_every_team_has_three_jerseys() -> void:
	var designs: Dictionary[int, bool] = {}
	for which: int in League.size():
		var kit: TeamData = League.club(which)
		check(kit.special != null and kit.special.title != "", "%s has no special jersey" % kit.nickname)
		check(kit.design == Jersey.Design.PLAIN, "%s's home jersey should be plain" % kit.nickname)
		var made: TeamData = League.dressed(which, League.Wear.SPECIAL)
		check(made.design != Jersey.Design.PLAIN and made.main_colour == kit.special.main_colour, "the special jersey is not on")
		check(made.nickname == kit.nickname and made.lefties == kit.lefties, "the team changed with its jersey")
		check(not designs.has(made.design), "%s shares its design" % kit.nickname)
		designs[made.design] = true


func test_two_teams_never_look_the_same() -> void:
	for a: int in League.size():
		for b: int in League.size():
			if a == b:
				continue
			for wear: int in League.Wear.size():
				for start: int in League.Wear.size():
					var s := GameSettings.new()
					s.team = a
					s.foe = b
					s.wear = Vector2i(0, start)
					s.put_on(0, wear)
					check(s.wear[0] == wear, "the jersey that was picked did not stay on")
					check(not League.alike(s.dressed(0), s.dressed(1)), "%s %d and %s %d look alike" % [s.dressed(0).nickname, s.wear[0], s.dressed(1).nickname, s.wear[1]])
					for step: int in 3:
						s.cycle_team(1, 1)
						check(not League.alike(s.dressed(0), s.dressed(1)), "alike after a change of team")
					s.swap_sides()
					check(not League.alike(s.dressed(0), s.dressed(1)), "alike after swapping sides")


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
	setup.wear = Vector2i(2, 0)
	var p := Packet.new()
	setup.write(p)
	var heard: LobbySetup = LobbySetup.read(Packet.from(p.bytes))
	check(heard != null and heard.team == 6 and heard.foe == 2 and heard.wear == setup.wear, "the teams did not arrive")
	setup.foe = 6
	p = Packet.new()
	setup.write(p)
	check(LobbySetup.read(Packet.from(p.bytes)) == null, "a team may not play itself")
