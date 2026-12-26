class_name League
extends RefCounted
## The made-up teams, and who meets whom in this match. Side 0 is always the
## player's own team, side 1 the other one. Either can be the home team.

const CLUBS: Array[String] = [
	"res://data/teams/breakers.tres", "res://data/teams/stags.tres", "res://data/teams/foxes.tres", "res://data/teams/axemen.tres",
	"res://data/teams/voltage.tres", "res://data/teams/owls.tres", "res://data/teams/narwhals.tres", "res://data/teams/anvils.tres"]
## Two jerseys closer than this are hard to tell apart on the ice.
const ALIKE: float = 0.5
const WHITE := Color(0.93, 0.93, 0.92)


## What a team can wear: its own colours, white, or something special.
enum Wear { HOME, AWAY, SPECIAL }


## Two teams, what each wears, and which side is at home.
class Matchup:
	extends RefCounted
	var clubs := Vector2i(0, 1)
	var home: int = 0
	var wear := Vector2i(Wear.HOME, Wear.AWAY)

	func _init(yours: int = 0, theirs: int = 1, p_home: int = 0, p_wear := Vector2i(Wear.HOME, Wear.AWAY)) -> void:
		clubs = Vector2i(yours, theirs)
		home = p_home
		wear = p_wear

	func same(other: Matchup) -> bool:
		return other != null and clubs == other.clubs and home == other.home and wear == other.wear


static var now := Matchup.new()
static var _dressed: Dictionary[Vector2i, TeamData] = {}


static func size() -> int:
	return CLUBS.size()


static func club(which: int) -> TeamData:
	return load(CLUBS[which]) as TeamData


## What a side of this match is called and wears.
static func team(side: int) -> TeamData:
	return dressed(now.clubs[side], now.wear[side] as Wear)


static func alike(a: TeamData, b: TeamData) -> bool:
	return _seen(a.main_colour).distance_to(_seen(b.main_colour)) < ALIKE


## A colour as a place, so that far apart means it looks different.
static func _seen(colour: Color) -> Vector3:
	var strong: float = colour.ok_hsl_s * minf(colour.ok_hsl_l, 1.0 - colour.ok_hsl_l) * 1.2
	return Vector3(colour.ok_hsl_l, strong * cos(colour.ok_hsl_h * TAU), strong * sin(colour.ok_hsl_h * TAU))


## The team in one of its jerseys.
static func dressed(which: int, wear: Wear) -> TeamData:
	var own: TeamData = club(which)
	if wear == Wear.HOME:
		return own
	var key := Vector2i(which, wear)
	if _dressed.has(key):
		return _dressed[key]
	var made: TeamData = own.duplicate() as TeamData
	if wear == Wear.AWAY:
		made.main_colour = WHITE
		made.helmet_colour = WHITE
		made.accent_colour = own.brand_colour
		made.trim_colour = own.pants_colour
		made.print_colour = own.brand_colour
		made.print_edge = own.pants_colour
	else:
		for part: StringName in [&"design", &"main_colour", &"trim_colour", &"accent_colour", &"second_colour", &"pants_colour",
				&"helmet_colour", &"glove_colour", &"print_colour", &"print_edge"]:
			made.set(part, own.special.get(part))
	_dressed[key] = made
	return made


## What this team should wear against the other one: what it wanted, or the first
## of its jerseys that does not look like theirs.
static func fitting(which: int, wanted: Wear, against: TeamData) -> Wear:
	for wear: Wear in [wanted, Wear.HOME, Wear.AWAY, Wear.SPECIAL]:
		if not alike(dressed(which, wear), against):
			return wear
	return wanted


## The next team up or down the list, round and round, that is not the other one.
static func next(from: int, way: int, taken: int) -> int:
	var to: int = posmod(from + way, size())
	return to if to != taken else posmod(to + way, size())
