extends TestCase
## The made-up teams and who meets whom.


func test_every_team_is_whole() -> void:
	check(League.size() == 32, "there are %d teams" % League.size())
	var people: Dictionary[String, bool] = {}
	var names: Dictionary[String, bool] = {}
	for which: int in League.size():
		var kit: TeamData = League.club(which)
		var file: String = League.CLUBS[which].get_file().get_basename()
		check(kit != null and kit.crest != null, "%s has no crest" % file)
		for word: String in [kit.city, kit.nickname, kit.short_name]:
			check(word != "" and not names.has(word), "%s is used twice or empty" % word)
			names[word] = true
		check(kit.short_name.length() == 3, "%s is not three letters" % kit.short_name)
		check(kit.player_names.size() == 20 and kit.player_numbers.size() == 20 and kit.skaters() == 18 and kit.backs.size() == 6, "%s does not have 18 men and two goalies" % file)
		for person: String in kit.player_names:
			check(not people.has(person) and person.length() <= 12, "%s is there twice or too long" % person)
			people[person] = true
		var numbers: Dictionary[int, bool] = {}
		for number: int in kit.player_numbers:
			numbers[number] = true
		check(numbers.size() == 20, "%s has a number twice" % file)
		for path: String in ["res://assets/textures/ribbon_%s.png", "res://assets/menu/rink_%s.jpg"]:
			check(ResourceLoader.exists(path % file), "missing " + path % file)


func test_every_team_has_three_jerseys() -> void:
	var designs: Dictionary[int, int] = {}
	var looks: Dictionary[String, bool] = {}
	for which: int in League.size():
		var kit: TeamData = League.club(which)
		check(kit.special != null and kit.special.title != "", "%s has no special jersey" % kit.nickname)
		check(kit.design == Jersey.Design.PLAIN, "%s's home jersey should be plain" % kit.nickname)
		var made: TeamData = League.dressed(which, League.Wear.SPECIAL)
		check(made.design != Jersey.Design.PLAIN and made.main_colour == kit.special.main_colour, "the special jersey is not on")
		check(made.nickname == kit.nickname and made.lefties == kit.lefties, "the team changed with its jersey")
		designs[made.design] = designs.get(made.design, 0) + 1
		var look: String = "%d %s" % [made.design, made.main_colour.to_html()]
		check(not looks.has(look), "%s has somebody else's special jersey" % kit.nickname)
		looks[look] = true
	for design: int in designs:
		check(designs[design] <= 4, "design %d is on %d teams" % [design, designs[design]])


func test_one_side_never_changes_the_other() -> void:
	for a: int in League.size():
		for wear: int in League.Wear.size():
			var s := GameSettings.new()
			s.team = a
			s.foe = a
			s.wear = Vector2i(0, wear)
			for jersey: int in League.Wear.size():
				s.put_on(0, jersey)
				check(s.wear == Vector2i(jersey, wear), "his jersey changed with yours")
			for step: int in League.size():
				s.cycle_team(0, 1)
				check(s.foe == a and s.wear.y == wear, "his team or jersey changed with yours")
			check(s.team == a, "a full turn did not come back")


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
	heard = LobbySetup.read(Packet.from(p.bytes))
	check(heard != null and heard.team == 6 and heard.foe == 6, "a team may play itself")
