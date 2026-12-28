extends TestCase
## Every team's own rink and goal horn: all there, all different, and the puck shows on all of them.

## Writes down what would be played.
class Ear:
	extends SoundBoard
	var heard: Array[String] = []

	func play(sound: String, _loudness: float = 1.0, _spread: float = 0.05, _at := Vector3.INF, _slower: float = 1.0) -> void:
		heard.append(sound)


const ICE := Color(0.84, 0.87, 0.88)
const PUCK: float = 0.02


## How bright a colour is to the eye, from the colour as it stands in the file.
func _bright(colour: Color) -> float:
	return colour.srgb_to_linear().get_luminance()


func _names() -> Array[String]:
	var names: Array[String] = []
	for file: String in League.CLUBS:
		names.append(file.get_file().get_basename())
	return names


func test_every_team_has_its_own_rink_and_horn() -> void:
	var horns: Dictionary[String, bool] = {}
	var patterns: Dictionary[String, bool] = {}
	for which: int in League.size():
		var kit: TeamData = League.club(which)
		var look: RinkLook = kit.rink
		check(look != null and look.pattern != null, "%s has no rink" % kit.nickname)
		check(ResourceLoader.exists(kit.crest.resource_path.replace("crest_", "ribbon_")), "%s has nothing on its LED boards" % kit.nickname)
		var horn: AudioStream = load(look.horn) as AudioStream
		check(horn != null and horn.get_length() > 3.0 and horn.get_length() < 6.0, "%s's horn is missing or the wrong length" % kit.nickname)
		horns[look.horn] = true
		patterns[look.pattern.resource_path] = true
		check(League.dressed(which, League.Wear.SPECIAL).rink == look, "%s lose their rink in another jersey" % kit.nickname)
	check(horns.size() == League.size() and patterns.size() == League.size(), "two teams share a horn or a pattern")


## Two teams must differ in more than one thing you see from the play camera.
func test_no_two_rinks_look_alike() -> void:
	var names: Array[String] = _names()
	for a: int in League.size():
		for b: int in range(a + 1, League.size()):
			var one: RinkLook = League.club(a).rink
			var two: RinkLook = League.club(b).rink
			var differ: float = 0.0
			differ += 1.0 if one.paint != two.paint else 0.0
			differ += 1.0 if one.crowd != two.crowd else 0.0
			for pair: Array in [[one.ring, two.ring], [one.panel, two.panel], [one.shirt_one, two.shirt_one], [one.ice_one, two.ice_one], [one.kick_plate, two.kick_plate]]:
				var x: Color = pair[0]
				var y: Color = pair[1]
				differ += 1.0 if Vector3(x.r - y.r, x.g - y.g, x.b - y.b).length() > 0.25 else 0.0
			check(differ >= 2.0, "%s and %s look the same" % [names[a], names[b]])


## The puck is black, so nothing it slides over or in front of may be dark.
func test_the_puck_shows_on_every_rink() -> void:
	for which: int in League.size():
		var look: RinkLook = League.club(which).rink
		var ice: float = ICE.get_luminance()
		for paint: Color in [look.ice_one, look.ice_two]:
			var under: float = lerpf(ice, _bright(paint), look.ice_strength)
			check(under > 0.5, "%s: the paint on the ice is too dark (%.2f)" % [_names()[which], under])
		check(lerpf(ice, _bright(look.ring), 0.8) > PUCK * 8.0, "%s: the ring in the middle is too dark" % _names()[which])
		check(_bright(look.kick_plate) > 0.09, "%s: the foot of the boards is too dark (%.2f)" % [_names()[which], _bright(look.kick_plate)])
		for lamp: float in [look.lamps.r, look.lamps.g, look.lamps.b]:
			check(lamp > 0.9, "%s: the lamps over the ice are coloured" % _names()[which])


## Our goal: our horn, wherever we play. Theirs: no horn at all.
func test_the_horn_is_ours_home_and_away() -> void:
	var board := Ear.new()
	var before: League.Matchup = League.now
	for home: int in 2:
		League.now = League.Matchup.new(4, 9)
		League.now.home = home
		var mine: String = League.club(4).rink.horn
		board.heard.clear()
		var e := SimEvent.new(SimEvent.GOAL, 0, Vector3.ZERO)
		e.team = 1
		board.on_event(e, 0)
		check(mine not in board.heard and "groan" in board.heard, "their goal sounds like ours")
		e.team = 0
		board.on_event(e, 0)
		check(mine in board.heard and "cheer" in board.heard, "our goal has another horn")
	League.now = before
	board.free()
