class_name GameSettings
extends RefCounted
## What the player picked in the menu, remembered between sessions.

const FILE := "user://settings.cfg"
const LEVELS: Array[String] = ["rookie", "pro", "all_star"]
const LEVEL_NAMES: Array[String] = ["Rookie", "Pro", "All-Star"]
const NAME_LENGTH: int = 12
const MOST_MADE: int = 8
const MINUTES: Array[int] = [2, 3, 4, 5, 8, 10]
const PLAYERS: Array[int] = [3, 5]
const CONFIGS: Array[String] = ["res://tuning/match.tres", "res://tuning/match_5.tres"]
## The share of fouls the referee calls, for penalties at 0, 25, 50, 75 and 100.
const STRICTNESS: Array[float] = [0.0, 0.4, 0.7, 0.85, 1.0]
## One press moves a slider this far.
const STEP: int = 5
const PRESETS: Array[String] = ["res://tuning/preset_sim.tres", "res://tuning/preset_normal.tres", "res://tuning/preset_arcade.tres"]
const NORMAL: int = 1
## In rules(), the sliders come after this many others.
const PLAIN_RULES: int = 4
## Sliders named one by one on the friend's screen.
const MOST_SAID: int = 5
## Where the named positions of before stand now.
const OLD_PLACES: Dictionary[String, Array] = {
	"refs": [0, 25, 50, 100], "hits": [35, 50, 65], "glass": [0, 25, 50, 65], "over": [0, 25, 50, 75],
	"injuries": [0, 25, 50, 75], "goalie": [0, 25, 50, 75], "speed": [25, 50, 75, 100]}
## Until version 0.28 the sound was usually at 7. What each of those is now.
const OLD_LOUDNESS: Array[int] = [0, 1, 2, 3, 4, 4, 5, 5, 5, 6, 6]
## How often men got hurt in Arcade until then.
const OLD_ARCADE_INJURIES: int = 50
const GRAPHICS: Array[String] = ["Low", "Medium", "High"]

## The check tools set this, so they never change the player's own settings.
static var keep_file: bool = false

var level: int = 1
## Minutes per period.
var minutes: int = 4
## Which of PLAYERS: 3 on 3 or 5 on 5.
var players: int = 0
## Several people at this PC. It goes back to off with every start of the game.
enum Sharing { OFF, VERSUS, COOP }
var sharing: Sharing = Sharing.OFF
## What each of them plays with, as LocalInput.only. Not kept either.
var holding: Array[int] = []
## Whose team each of them is on, 0 or 1. The first is always on 0.
var sitting: Array[int] = []
## Which of LocalPlayer.COLOURS each of them has.
var colours: Array[int] = []
## How much the referee calls, 0 to 100.
var refs: int = 50
## Where each slider of tuning/sliders.tres stands, 0 to 100.
var picks: Array[int] = preset(NORMAL).picks.duplicate()
## The last mix of his own, referee first, so trying a preset never loses it.
var custom: Array[int] = []
## One for 3 on 3 and one for 5 on 5.
var offside: Array[bool] = [false, true]
var icing: Array[bool] = [false, true]
## 0 to 10.
var volume: int = 5
var crowd: int = 7
var music: int = 7
var graphics: int = 2
var fullscreen: bool = true
## Your team and the other one, as League.CLUBS numbers them.
var team: int = 0
var foe: int = 1
## You play in the other team's building.
var away: bool = false
## What each of the two wears.
var wear := Vector2i(League.Wear.HOME, League.Wear.AWAY)
## What friends see online. Never taken from the PC, so nobody's real name gets out by itself.
var player_name: String = "PLAYER"
## The players you made, and which of them plays for you in every game. -1 for none.
var made: Array[CreatedPlayer] = []
var starring: int = -1
## The first-game hints have been shown.
var taught: bool = false
## The four on the keys, as Celly.Kind. Never the same one twice.
var cellies: Array[int] = [1, 2, 3, 4]


## Your own created player, or null.
func star() -> CreatedPlayer:
	return made[starring] if starring >= 0 and starring < made.size() else null


func matchup() -> League.Matchup:
	return League.Matchup.new(team, foe, 1 if away else 0, wear)


## The next team up or down for you (0) or the other side (1). Neither side's
## team or jersey ever changes the other's.
func cycle_team(side: int, way: int) -> void:
	if side == 0:
		team = League.next(team, way)
	else:
		foe = League.next(foe, way)


## Any other team for this side, but not the one it plays against. The jersey stays.
func random_team(side: int) -> void:
	var others: Array = range(League.size()).filter(func(which: int) -> bool: return which != team and which != foe)
	take(side, others.pick_random(), wear[side])


## Puts a side in this jersey.
func put_on(side: int, jersey: int) -> void:
	wear[side] = posmod(jersey, League.Wear.size())


## This side wants another team, in this jersey.
func take(side: int, which: int, jersey: int) -> void:
	if side == 0:
		team = which
	else:
		foe = which
	put_on(side, jersey)


## You play on the right or the left from now on. The teams stay where they are on the
## screen, so yours is the one that was there.
func take_side(right: bool) -> void:
	if right == away:
		return
	away = right
	var other: int = team
	team = foe
	foe = other
	wear = Vector2i(wear.y, wear.x)


func dressed(side: int) -> TeamData:
	return League.dressed(foe if side == 1 else team, wear[side] as League.Wear)


## On this key from now on. If it was on another one, the two trade.
func put_celly(slot: int, kind: int) -> void:
	var before: int = cellies.find(kind)
	if before >= 0:
		cellies[before] = cellies[slot]
	cellies[slot] = kind


static func sliders() -> RuleSliders:
	return load("res://tuning/sliders.tres") as RuleSliders


static func preset(which: int) -> RulePreset:
	return load(PRESETS[which]) as RulePreset


## Which preset these are, or -1 for a mix of his own.
static func style_of(all: Array[int]) -> int:
	for i: int in PRESETS.size():
		if preset(i).refs == all[1] and preset(i).picks == all.slice(PLAIN_RULES):
			return i
	return -1


static func style_name(all: Array[int]) -> String:
	var which: int = style_of(all)
	return "Custom" if which < 0 else preset(which).words


## Everything that is not as it is in Normal, in a few words.
static func slider_words(all: Array[int]) -> String:
	var said: PackedStringArray = []
	var usual: Array[int] = preset(NORMAL).picks
	for i: int in usual.size():
		var slider: RuleSlider = sliders().all[i]
		if all[PLAIN_RULES + i] != usual[i]:
			said.append("%s %s" % [slider.words.to_lower(), slider.shown(all[PLAIN_RULES + i]).to_lower()])
	if said.size() > MOST_SAID:
		var more: int = said.size() - MOST_SAID
		said.resize(MOST_SAID)
		said.append("and %d more" % more)
	return "" if said.is_empty() else (said[0].left(1).to_upper() + ", ".join(said).substr(1))


## The next preset, or back to his own mix.
func next_style(way: int) -> void:
	var stops: int = PRESETS.size() + int(not custom.is_empty())
	var now: int = style_of(rules())
	var next: int = posmod(now + way, stops) if now >= 0 else 0 if way > 0 else PRESETS.size() - 1
	if next == PRESETS.size():
		refs = custom[0]
		picks = custom.slice(1)
	else:
		refs = preset(next).refs
		picks = preset(next).picks.duplicate()


func turn_slider(which: int, way: int) -> void:
	set_slider(which, picks[which] + way * STEP)


func turn_refs(way: int) -> void:
	set_refs(refs + way * STEP)


func set_slider(which: int, to: int) -> void:
	picks[which] = clampi(to, 0, RuleSlider.MOST)
	keep_mix()


func set_refs(to: int) -> void:
	refs = clampi(to, 0, RuleSlider.MOST)
	keep_mix()


static func refs_shown(at: int) -> String:
	return "Off" if at == 0 else str(at)


static func strictness(at: int) -> float:
	var place: float = at / float(RuleSlider.MOST) * (STRICTNESS.size() - 1)
	var below: int = mini(floori(place), STRICTNESS.size() - 2)
	return lerpf(STRICTNESS[below], STRICTNESS[below + 1], place - below)


func keep_mix() -> void:
	if style_of(rules()) < 0:
		custom = [refs]
		custom.append_array(picks)


## Everything the other end of an online game needs to play by the same rules.
func rules() -> Array[int]:
	var all: Array[int] = [players, refs, int(offside[players]), int(icing[players])]
	all.append_array(picks)
	return all


static func rule_count() -> int:
	return PLAIN_RULES + sliders().all.size()


## players is 0 for the size that was picked, or else how many skaters a side.
func config(players: int = 0) -> MatchConfig:
	var all: Array[int] = rules()
	if players > 0:
		all[0] = PLAYERS.find(players)
	return config_for(minutes, all)


## More people on one team than it has men on the ice in the size that was picked.
func is_crowded() -> bool:
	return sharing != Sharing.OFF and maxi(sitting.count(0), sitting.count(1)) > PLAYERS[players]


## For a game at this PC: as many a side as it takes for everybody to play.
func config_here() -> MatchConfig:
	var all: Array[int] = rules()
	if is_crowded():
		all[0] = PLAYERS.size() - 1
		all[2] = int(offside[all[0]])
		all[3] = int(icing[all[0]])
	return config_for(minutes, all)


static func good_rules(all: Array[int]) -> bool:
	return all.size() == rule_count() and sliders().good(all.slice(PLAIN_RULES)) and all[0] < PLAYERS.size() and all[1] >= 0 and all[1] <= RuleSlider.MOST and all[2] < 2 and all[3] < 2


static func config_for(period_minutes: int, all: Array[int]) -> MatchConfig:
	var made: MatchConfig = (load(CONFIGS[all[0]]) as MatchConfig).duplicate() as MatchConfig
	made.period_seconds = period_minutes * 60.0
	made.ref_strictness = strictness(all[1])
	made.offside = all[2] == 1
	made.icing = all[3] == 1
	return made


static func clean_name(words: String) -> String:
	var kept: String = ""
	for letter: String in words.to_upper():
		if letter.unicode_at(0) >= 32 and letter.unicode_at(0) != 127:
			kept += letter
	kept = kept.strip_edges().left(NAME_LENGTH).strip_edges()
	return kept if kept != "" else "PLAYER"


## A damaged file can hold anything, so whatever is no number is left as it was.
static func _whole(file: ConfigFile, section: String, key: String, usual: int) -> int:
	var kept: Variant = file.get_value(section, key, usual)
	return int(kept) if kept is int or kept is float or kept is bool else usual


static func _yes(file: ConfigFile, section: String, key: String, usual: bool) -> bool:
	return _whole(file, section, key, int(usual)) != 0


func read() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) != OK:
		return
	# The check tools press the usual keys.
	if not keep_file:
		Keys.read(file)
	level = clampi(_whole(file, "game", "level", level), 0, LEVELS.size() - 1)
	minutes = _whole(file, "game", "minutes", minutes)
	if minutes not in MINUTES:
		minutes = 4
	team = clampi(_whole(file, "game", "team", team), 0, League.size() - 1)
	foe = clampi(_whole(file, "game", "foe", foe), 0, League.size() - 1)
	away = _yes(file, "game", "away", away)
	for side: int in 2:
		var usual: int = League.Wear.HOME if (side == 1) == away else League.Wear.AWAY
		wear[side] = clampi(_whole(file, "game", "jersey_%d" % side, usual), 0, League.Wear.size() - 1)
	player_name = clean_name(str(file.get_value("game", "name", player_name)))
	taught = _yes(file, "game", "taught", taught)
	var picked: Array[int] = []
	for i: int in cellies.size():
		var kept: int = _whole(file, "game", "celly_%d" % (i + 1), cellies[i])
		if kept >= 1 and kept <= Celly.COUNT and kept not in picked:
			picked.append(kept)
	if picked.size() == cellies.size():
		cellies = picked
	made.clear()
	var asked: int = _whole(file, "players", "starring", -1)
	starring = -1
	for i: int in MOST_MADE:
		var kept: Variant = file.get_value("players", "player_%d" % i, {})
		var player: CreatedPlayer = CreatedPlayer.from_save(kept as Dictionary) if kept is Dictionary and not (kept as Dictionary).is_empty() else null
		if player != null:
			if i == asked:
				starring = made.size()
			made.append(player)
	players = clampi(_whole(file, "rules", "players", players), 0, PLAYERS.size() - 1)
	_read_sliders(file)
	keep_mix()
	for i: int in PLAYERS.size():
		offside[i] = _yes(file, "rules", "offside_%d" % PLAYERS[i], offside[i])
		icing[i] = _yes(file, "rules", "icing_%d" % PLAYERS[i], icing[i])
	# The scale moved, so what was kept under the old name would be far too quiet.
	if file.has_section_key("sound", "level"):
		volume = clampi(_whole(file, "sound", "level", volume), 0, 10)
	else:
		volume = OLD_LOUDNESS[clampi(_whole(file, "sound", "loudness", 7), 0, 10)]
	crowd = clampi(_whole(file, "sound", "crowd", crowd), 0, 10)
	music = clampi(_whole(file, "sound", "music", music), 0, 10)
	graphics = clampi(_whole(file, "picture", "graphics", graphics), 0, GRAPHICS.size() - 1)
	fullscreen = _yes(file, "picture", "fullscreen", fullscreen)


## Whoever plays Arcade as it was gets Arcade as it is now, and not a mix of his own.
func _follow_arcade() -> void:
	var arcade: RulePreset = preset(PRESETS.size() - 1)
	var before: Array[int] = arcade.picks.duplicate()
	for i: int in before.size():
		if sliders().all[i].key == "injuries":
			before[i] = OLD_ARCADE_INJURIES
	if refs == arcade.refs and picks == before:
		picks = arcade.picks.duplicate()


## Until version 0.27 each slider had three or four named positions.
func _read_sliders(file: ConfigFile) -> void:
	var old: bool = file.has_section("sliders")
	var from: String = "sliders" if old else "levels"
	var mixed: String = "custom" if old else "own_levels"
	refs = _place(file, "rules" if old else from, "refs", refs, old)
	custom.clear()
	var mix: Array[int] = [_place(file, mixed, "refs", refs, old)]
	for i: int in picks.size():
		var key: String = sliders().all[i].key
		picks[i] = _place(file, from, key, picks[i], old)
		mix.append(_place(file, mixed, key, picks[i], old))
	if file.has_section_key(mixed, "refs"):
		custom = mix
	if not file.has_section_key("sound", "level"):
		_follow_arcade()


static func _place(file: ConfigFile, section: String, key: String, usual: int, old: bool) -> int:
	if not file.has_section_key(section, key):
		return usual
	var kept: int = _whole(file, section, key, -1)
	if old:
		return OLD_PLACES[key][kept] if OLD_PLACES.has(key) and kept >= 0 and kept < OLD_PLACES[key].size() else usual
	return kept if kept >= 0 and kept <= RuleSlider.MOST else usual


func write() -> void:
	if keep_file:
		return
	var file := ConfigFile.new()
	file.set_value("game", "level", level)
	file.set_value("game", "minutes", minutes)
	file.set_value("game", "team", team)
	file.set_value("game", "foe", foe)
	file.set_value("game", "away", away)
	for side: int in 2:
		file.set_value("game", "jersey_%d" % side, wear[side])
	file.set_value("game", "name", player_name)
	file.set_value("game", "taught", taught)
	for i: int in cellies.size():
		file.set_value("game", "celly_%d" % (i + 1), cellies[i])
	file.set_value("players", "starring", starring)
	for i: int in made.size():
		file.set_value("players", "player_%d" % i, made[i].to_save())
	file.set_value("rules", "players", players)
	file.set_value("levels", "refs", refs)
	for i: int in picks.size():
		file.set_value("levels", sliders().all[i].key, picks[i])
		if not custom.is_empty():
			file.set_value("own_levels", sliders().all[i].key, custom[i + 1])
	if not custom.is_empty():
		file.set_value("own_levels", "refs", custom[0])
	for i: int in PLAYERS.size():
		file.set_value("rules", "offside_%d" % PLAYERS[i], offside[i])
		file.set_value("rules", "icing_%d" % PLAYERS[i], icing[i])
	file.set_value("sound", "level", volume)
	file.set_value("sound", "crowd", crowd)
	file.set_value("sound", "music", music)
	file.set_value("picture", "graphics", graphics)
	file.set_value("picture", "fullscreen", fullscreen)
	Keys.write(file)
	file.save(FILE)
