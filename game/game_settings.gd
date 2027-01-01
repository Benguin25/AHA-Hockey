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
## What there is to play. The pond comes in two sizes.
enum Kind { MATCH, DUEL, SHOOTOUT, POND, POND_ONE }
const KIND_NAMES: Array[String] = ["Match", "1 v 1", "Shootout", "Pond hockey"]
const KIND_FILES: Array[String] = ["", "res://tuning/duel.tres", "res://tuning/shootout.tres", "res://tuning/pond.tres", "res://tuning/pond.tres"]
## How long each of them can be: turns each, rounds, or goals to win. A match has periods.
const LENGTHS: Array[Array] = [[0], [3, 5, 7, 10], [3, 5, 10], [3, 5, 7, 10], [3, 5, 7, 10]]
## The share of fouls the referee calls, for penalties at 0, 25, 50, 75 and 100.
const STRICTNESS: Array[float] = [0.0, 0.4, 0.7, 0.85, 1.0]
## One press moves a slider this far.
const STEP: int = 5
const PRESETS: Array[String] = ["res://tuning/preset_sim.tres", "res://tuning/preset_normal.tres", "res://tuning/preset_arcade.tres"]
const NORMAL: int = 1
## In rules(), the sliders come after this many others.
const PLAIN_RULES: int = 9
## How many of those a preset sets: referee, glass, late hits, powerups and chaos.
const PLAIN_MIX: int = 5
## Seconds a minor can last.
const SHORTEST: int = 10
const LONGEST: int = 120
const LATE_NAMES: Array[String] = ["Allowed", "Big hits only", "Penalty"]
## Presets of his own, by name.
const MOST_SAVED: int = 10
const PRESET_LETTERS: int = 16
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

## A mix with a name of his own: every rule and slider, the players and the periods.
class Saved:
	extends RefCounted
	var name: String
	var minutes: int
	## As rules().
	var rules: Array[int]


var level: int = 1
## Minutes per period.
var minutes: int = 4
## Which of PLAYERS: 3 on 3 or 5 on 5.
var players: int = 0
## What you are called online until you say so yourself, and a few ideas.
const NO_NAME := "PLAYER"
const NICKNAMES: PackedStringArray = ["SNIPER", "DANGLES", "MOOSE", "BISCUIT", "TOP CHEDDA", "SAUCY", "BENDER", "THE WALL", "GRINDER", "ZAMBONI", "FLOW", "TWIG"]
var kind: Kind = Kind.MATCH
## The one of LENGTHS for each kind.
var lengths: Array[int] = [0, 5, 3, 5, 5]
## In a shootout your best shooter left just goes, and nobody asks.
var auto_shooter: bool = false
## Several people at this PC. It goes back to off with every start of the game.
enum Sharing { OFF, VERSUS, COOP }
var sharing: Sharing = Sharing.OFF
## People at this PC in a season or a tournament, all on one team. Not kept either.
var together: int = 1
## What each of them plays with, as LocalInput.only. Not kept either.
var holding: Array[int] = []
## Whose team each of them is on, 0 or 1. The first is always on 0.
var sitting: Array[int] = []
## Which of LocalPlayer.COLOURS each of them has.
var colours: Array[int] = []
## How much the referee calls, 0 to 100.
var refs: int = 50
## Seconds a minor lasts.
var sitting_time: int = 35
## Shooting it over the glass is a penalty, and hits after the whistle, as MatchConfig.LateHits.
var glass_penalty: bool = false
var late_hits: int = MatchConfig.LateHits.HUGE
## Powerups are on, and how much goofy stuff goes on, 0 to 100.
var powerups: bool = false
var chaos: int = preset(NORMAL).chaos
var saved: Array[Saved] = []
## The one of those he took last.
var chosen: String = ""
## Where each slider of tuning/sliders.tres stands, 0 to 100.
var picks: Array[int] = preset(NORMAL).picks.duplicate()
## The last mix of his own, as _mix(), so trying a preset never loses it.
var custom: Array[int] = []
## One for 3 on 3 and one for 5 on 5.
var offside: Array[bool] = [false, true]
var icing: Array[bool] = [false, true]
## 0 to 10.
var volume: int = 5
var crowd: int = 7
var music: int = 7
var announcer: int = 7
var graphics: int = 2
var fullscreen: bool = true
## Friends see that your game is open, and can invite you, even while you are not online.
var seen_online: bool = true
## When you host, your own keys wait as long as your friends' do.
var fair_online: bool = false
## The team each side had in each league when it looked at the other one.
var _left_at: Array[Array] = [[-1, -1], [-1, -1]]
## Your team and the other one, as League.CLUBS numbers them.
var team: int = 0
var foe: int = 1
## You play in the other team's building.
var away: bool = false
## What each of the two wears.
var wear := Vector2i(League.Wear.HOME, League.Wear.AWAY)
## What friends see online. Never taken from the PC, so nobody's real name gets out by itself.
var player_name: String = NO_NAME
## The players you made, and which of them plays for you in every game. -1 for none.
var made: Array[CreatedPlayer] = []
var starring: int = -1
## The first-game hints have been shown.
var taught: bool = false
## The four on the keys, as Celly.Kind. Never the same one twice.
var cellies: Array[int] = [1, 2, 3, 4]
## What the same four buttons say while the game is on.
var chirps: Array[String] = Chirps.YOURS.duplicate()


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


## The other league for this side: the team it had there last, or the first one.
func cycle_league(side: int) -> void:
	var now: int = team if side == 0 else foe
	var group: League.Group = League.group_of(now)
	_left_at[side][group] = now
	var other: int = _left_at[side][1 - group]
	take(side, other if other >= 0 else League.teams_of((1 - group) as League.Group)[0], wear[side])


## Any other team of its league for this side, but not the one it plays against. The jersey stays.
func random_team(side: int) -> void:
	var others: Array = League.teams_of(League.group_of(team if side == 0 else foe)).filter(func(which: int) -> bool: return which != team and which != foe)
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
		var one: RulePreset = preset(i)
		if one.refs == all[1] and int(one.glass_penalty) == all[5] and one.late_hits == all[6] and int(one.powerups) == all[7] and one.chaos == all[8] and one.picks == all.slice(PLAIN_RULES):
			return i
	return -1


static func style_name(all: Array[int]) -> String:
	var which: int = style_of(all)
	return "Custom" if which < 0 else preset(which).words


## Referee, glass, after the whistle, powerups, chaos, and the sliders: what a preset sets.
func _mix() -> Array[int]:
	var all: Array[int] = [refs, int(glass_penalty), late_hits, int(powerups), chaos]
	all.append_array(picks)
	return all


func _use_mix(all: Array[int]) -> void:
	refs = all[0]
	glass_penalty = all[1] == 1
	late_hits = all[2]
	powerups = all[3] == 1
	chaos = all[4]
	picks = all.slice(PLAIN_MIX)


## His own preset that everything is set to now, or -1.
func saved_now() -> int:
	var found: int = -1
	for i: int in saved.size():
		if saved[i].minutes == minutes and saved[i].rules == rules():
			found = i
			if saved[i].name == chosen:
				return i
	# Without taking it, the same as Normal is Normal.
	return found if style_of(rules()) < 0 else -1


## What the screen calls this mix.
func style_here() -> String:
	var mine: int = saved_now()
	return saved[mine].name if mine >= 0 else style_name(rules())


## The next preset, then his own, or back to the last mix without a name.
func next_style(way: int) -> void:
	var usual: int = PRESETS.size()
	var stops: int = usual + saved.size() + int(not custom.is_empty())
	var mine: int = saved_now()
	var now: int = usual + mine if mine >= 0 else style_of(rules())
	take_style(posmod(now + way, stops) if now >= 0 else 0 if way > 0 else usual + saved.size() - 1)


## Counted through the presets, his own, and the mix without a name.
func take_style(which: int) -> void:
	chosen = ""
	if which < PRESETS.size():
		var one: RulePreset = preset(which)
		var all: Array[int] = [one.refs, int(one.glass_penalty), one.late_hits, int(one.powerups), one.chaos]
		all.append_array(one.picks)
		_use_mix(all)
	elif which < PRESETS.size() + saved.size():
		var mine: Saved = saved[which - PRESETS.size()]
		chosen = mine.name
		minutes = mine.minutes
		take_rules(mine.rules)
	else:
		_use_mix(custom)


## Plays by these, as rules() gives them.
func take_rules(all: Array[int]) -> void:
	players = all[0]
	offside[players] = all[2] == 1
	icing[players] = all[3] == 1
	sitting_time = all[4]
	var mix: Array[int] = [all[1], all[5], all[6], all[7], all[8]]
	mix.append_array(all.slice(PLAIN_RULES))
	_use_mix(mix)


## Everything as it is now, under this name. The same name is written over. False if there is no room.
func save_style(name: String) -> bool:
	name = preset_name(name)
	if name == "" or PRESETS.any(func(file: String) -> bool: return (load(file) as RulePreset).words.to_upper() == name.to_upper()) or name.to_upper() == "CUSTOM":
		return false
	var one: Saved = null
	for other: Saved in saved:
		if other.name.to_upper() == name.to_upper():
			one = other
	if one == null:
		if saved.size() >= MOST_SAVED:
			return false
		one = Saved.new()
		saved.append(one)
	one.name = name
	one.minutes = minutes
	one.rules = rules()
	chosen = name
	return true


func forget_style(which: int) -> void:
	saved.remove_at(which)
	chosen = ""
	keep_mix()


static func preset_name(words: String) -> String:
	var kept: String = ""
	for letter: String in words:
		if letter.unicode_at(0) >= 32 and letter.unicode_at(0) != 127:
			kept += letter
	return kept.strip_edges().left(PRESET_LETTERS).strip_edges()


func turn_slider(which: int, way: int) -> void:
	set_slider(which, picks[which] + way * STEP)


func turn_refs(way: int) -> void:
	set_refs(refs + way * STEP)


func set_slider(which: int, to: int) -> void:
	picks[which] = clampi(to, 0, RuleSlider.MOST)
	keep_mix()


## Turns any of the plain rules on and keeps the mix.
func set_late_hits(to: int) -> void:
	late_hits = posmod(to, LATE_NAMES.size())
	keep_mix()


func set_powerups(on: bool) -> void:
	powerups = on
	keep_mix()


func set_chaos(to: int) -> void:
	chaos = clampi(to, 0, RuleSlider.MOST)
	keep_mix()


func set_glass_penalty(on: bool) -> void:
	glass_penalty = on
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
	if style_of(rules()) < 0 and saved_now() < 0:
		custom = _mix()


## Everything the other end of an online game needs to play by the same rules.
func rules() -> Array[int]:
	var all: Array[int] = [players, refs, int(offside[players]), int(icing[players]), sitting_time, int(glass_penalty), late_hits, int(powerups), chaos]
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


## The game that was picked to play, for this many people on the bigger side.
func config_of(most: int = 1) -> MatchConfig:
	return config_for(minutes, rules()) if kind == Kind.MATCH else kind_config(kind_for(most), lengths[kind])


## Two on one side do not fit into one against one on the pond.
func kind_for(most: int) -> Kind:
	return Kind.POND if kind == Kind.POND_ONE and most > 1 else kind


## Anything but a match, by its length.
static func kind_config(which: Kind, length: int) -> MatchConfig:
	var made: MatchConfig = (load(KIND_FILES[which]) as MatchConfig).duplicate() as MatchConfig
	match which:
		Kind.DUEL:
			made.turns = length
		Kind.SHOOTOUT:
			made.shootout_rounds = length
		_:
			made.first_to = length
	if which == Kind.POND_ONE:
		made.skaters_team_0 = 1
		made.skaters_team_1 = 1
		made.dressed = 1
	return made


static func good_kind(which: int, length: int) -> bool:
	return which >= 0 and which < Kind.size() and length in LENGTHS[which]


func turn_length(way: int) -> void:
	var all: Array = LENGTHS[kind]
	lengths[kind] = all[posmod(all.find(lengths[kind]) + way, all.size())]


static func length_words(which: int, length: int) -> String:
	return ["", "%d turns each", "%d rounds", "First to %d", "First to %d"][which] % ([] if which == Kind.MATCH else [length])


## For a game at this PC: as many a side as it takes for everybody to play.
func config_here() -> MatchConfig:
	if kind != Kind.MATCH:
		return config_of(maxi(sitting.count(0), sitting.count(1)) if sharing != Sharing.OFF else 1)
	var all: Array[int] = rules()
	if is_crowded():
		all[0] = PLAYERS.size() - 1
		all[2] = int(offside[all[0]])
		all[3] = int(icing[all[0]])
	return config_for(minutes, all)


static func good_rules(all: Array[int]) -> bool:
	return all.size() == rule_count() and sliders().good(all.slice(PLAIN_RULES)) and all[0] < PLAYERS.size() and all[1] >= 0 and all[1] <= RuleSlider.MOST and all[2] < 2 and all[3] < 2 \
		and all[4] >= SHORTEST and all[4] <= LONGEST and all[5] < 2 and all[6] < LATE_NAMES.size() and all[7] < 2 and all[8] <= RuleSlider.MOST and all.min() >= 0


static func config_for(period_minutes: int, all: Array[int]) -> MatchConfig:
	var made: MatchConfig = (load(CONFIGS[all[0]]) as MatchConfig).duplicate() as MatchConfig
	made.period_seconds = period_minutes * 60.0
	made.ref_strictness = strictness(all[1])
	made.offside = all[2] == 1
	made.icing = all[3] == 1
	made.penalty_seconds = all[4]
	made.glass_penalty = all[5] == 1
	made.late_hits = all[6] as MatchConfig.LateHits
	made.powerups = all[7] == 1
	made.chaos = all[8] / float(RuleSlider.MOST)
	return made


static func clean_name(words: String) -> String:
	var kept: String = ""
	for letter: String in words.to_upper():
		if letter.unicode_at(0) >= 32 and letter.unicode_at(0) != 127:
			kept += letter
	kept = kept.strip_edges().left(NAME_LENGTH).strip_edges()
	return kept if kept != "" else NO_NAME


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
	seen_online = _yes(file, "game", "seen_online", seen_online)
	fair_online = _yes(file, "game", "fair_online", fair_online)
	kind = clampi(_whole(file, "game", "kind", kind), 0, Kind.size() - 1) as Kind
	for i: int in lengths.size():
		var long: int = _whole(file, "game", "length_%d" % i, lengths[i])
		if good_kind(i, long):
			lengths[i] = long
	auto_shooter = _yes(file, "game", "auto_shooter", auto_shooter)
	var picked: Array[int] = []
	for i: int in chirps.size():
		var said: Variant = file.get_value("game", "chirp_%d" % (i + 1), chirps[i])
		if said is String and Chirps.clean(said as String) != "":
			chirps[i] = Chirps.clean(said as String)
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
	_read_saved(file)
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
	announcer = clampi(_whole(file, "sound", "announcer", announcer), 0, 10)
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


## Until version 0.33 a preset did not say what happens after the whistle, or over the glass.
func _follow_presets() -> void:
	for i: int in PRESETS.size():
		if preset(i).refs == refs and preset(i).picks == picks:
			glass_penalty = preset(i).glass_penalty
			late_hits = preset(i).late_hits


## Until version 0.38 there were no powerups and nothing goofy. A mix of his own gets what Normal has.
func _follow_goofy() -> void:
	for i: int in PRESETS.size():
		var one: RulePreset = preset(i)
		if one.refs == refs and one.picks == picks and one.glass_penalty == glass_penalty and one.late_hits == late_hits:
			powerups = one.powerups
			chaos = one.chaos


func _read_sliders(file: ConfigFile) -> void:
	# Until version 0.27 each slider had three or four named positions.
	var old: bool = file.has_section("sliders")
	var from: String = "sliders" if old else "levels"
	var mixed: String = "custom" if old else "own_levels"
	refs = _place(file, "rules" if old else from, "refs", refs, old)
	sitting_time = clampi(_whole(file, "rules", "sitting_time", sitting_time), SHORTEST, LONGEST)
	glass_penalty = _yes(file, "rules", "glass_penalty", glass_penalty)
	late_hits = clampi(_whole(file, "rules", "late_hits", late_hits), 0, LATE_NAMES.size() - 1)
	powerups = _yes(file, "rules", "powerups", powerups)
	chaos = clampi(_whole(file, "rules", "chaos", chaos), 0, RuleSlider.MOST)
	custom.clear()
	var mix: Array[int] = [_place(file, mixed, "refs", refs, old), int(_yes(file, mixed, "glass_penalty", glass_penalty)),
		clampi(_whole(file, mixed, "late_hits", late_hits), 0, LATE_NAMES.size() - 1),
		int(_yes(file, mixed, "powerups", powerups)), clampi(_whole(file, mixed, "chaos", chaos), 0, RuleSlider.MOST)]
	for i: int in picks.size():
		var key: String = sliders().all[i].key
		picks[i] = _place(file, from, key, picks[i], old)
		mix.append(_place(file, mixed, key, picks[i], old))
	if file.has_section_key(mixed, "refs"):
		custom = mix
	if not file.has_section_key("sound", "level"):
		_follow_arcade()
	if not file.has_section_key("rules", "late_hits"):
		_follow_presets()
	if not file.has_section_key("rules", "chaos"):
		_follow_goofy()


func _read_saved(file: ConfigFile) -> void:
	saved.clear()
	for i: int in MOST_SAVED:
		var kept: Variant = file.get_value("presets", "preset_%d" % i, {})
		if not kept is Dictionary or (kept as Dictionary).is_empty():
			continue
		var one := Saved.new()
		one.name = preset_name(str((kept as Dictionary).get("name", "")))
		var long: Variant = (kept as Dictionary).get("minutes", 4)
		var all: Variant = (kept as Dictionary).get("rules", {})
		if one.name == "" or not long is int or long not in MINUTES or not all is Dictionary:
			continue
		one.minutes = long
		one.rules = _named_rules(all as Dictionary)
		if good_rules(one.rules):
			saved.append(one)
	chosen = str(file.get_value("presets", "chosen", ""))


## By name, so a preset outlives new sliders and rules.
static func _rule_names() -> Array[String]:
	var names: Array[String] = ["players", "refs", "offside", "icing", "sitting_time", "glass_penalty", "late_hits", "powerups", "chaos"]
	for slider: RuleSlider in sliders().all:
		names.append("slider_" + slider.key)
	return names


static func _named_rules(from: Dictionary) -> Array[int]:
	var all: Array[int] = GameSettings.new().rules()
	var names: Array[String] = _rule_names()
	for i: int in names.size():
		var value: Variant = from.get(names[i], all[i])
		all[i] = value if value is int else -1
	return all


static func _place(file: ConfigFile, section: String, key: String, usual: int, old: bool) -> int:
	if not file.has_section_key(section, key):
		return usual
	var kept: int = _whole(file, section, key, -1)
	if old:
		return OLD_PLACES[key][kept] if OLD_PLACES.has(key) and kept >= 0 and kept < OLD_PLACES[key].size() else usual
	return kept if kept >= 0 and kept <= RuleSlider.MOST else usual


func put_presets(file: ConfigFile) -> void:
	for i: int in saved.size():
		var by_name: Dictionary = {}
		for k: int in saved[i].rules.size():
			by_name[_rule_names()[k]] = saved[i].rules[k]
		file.set_value("presets", "preset_%d" % i, {"name": saved[i].name, "minutes": saved[i].minutes, "rules": by_name})
	file.set_value("presets", "chosen", chosen)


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
	file.set_value("game", "seen_online", seen_online)
	file.set_value("game", "fair_online", fair_online)
	file.set_value("game", "kind", kind)
	for i: int in lengths.size():
		file.set_value("game", "length_%d" % i, lengths[i])
	file.set_value("game", "auto_shooter", auto_shooter)
	for i: int in chirps.size():
		file.set_value("game", "chirp_%d" % (i + 1), chirps[i])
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
			file.set_value("own_levels", sliders().all[i].key, custom[i + PLAIN_MIX])
	if not custom.is_empty():
		file.set_value("own_levels", "refs", custom[0])
		file.set_value("own_levels", "glass_penalty", custom[1] == 1)
		file.set_value("own_levels", "late_hits", custom[2])
		file.set_value("own_levels", "powerups", custom[3] == 1)
		file.set_value("own_levels", "chaos", custom[4])
	file.set_value("rules", "sitting_time", sitting_time)
	file.set_value("rules", "glass_penalty", glass_penalty)
	file.set_value("rules", "late_hits", late_hits)
	file.set_value("rules", "powerups", powerups)
	file.set_value("rules", "chaos", chaos)
	put_presets(file)
	for i: int in PLAYERS.size():
		file.set_value("rules", "offside_%d" % PLAYERS[i], offside[i])
		file.set_value("rules", "icing_%d" % PLAYERS[i], icing[i])
	file.set_value("sound", "level", volume)
	file.set_value("sound", "crowd", crowd)
	file.set_value("sound", "music", music)
	file.set_value("sound", "announcer", announcer)
	file.set_value("picture", "graphics", graphics)
	file.set_value("picture", "fullscreen", fullscreen)
	Keys.write(file)
	file.save(FILE)
