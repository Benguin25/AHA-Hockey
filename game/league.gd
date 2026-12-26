class_name League
extends RefCounted
## The made-up teams, and who meets whom in this match. Side 0 is always the
## player's own team, side 1 the other one. Either can be the home team.

const CLUBS: Array[String] = [
	"res://data/teams/breakers.tres", "res://data/teams/stags.tres", "res://data/teams/foxes.tres", "res://data/teams/axemen.tres",
	"res://data/teams/voltage.tres", "res://data/teams/owls.tres", "res://data/teams/narwhals.tres", "res://data/teams/anvils.tres"]
## Two jerseys closer than this are hard to tell apart on the ice.
const ALIKE: float = 0.5
## A home team this light is white already, so the visitors keep their colours.
const LIGHT: float = 0.8
const WHITE := Color(0.93, 0.93, 0.92)


## Two teams, and which side is at home.
class Matchup:
	extends RefCounted
	var clubs := Vector2i(0, 1)
	var home: int = 0

	func _init(yours: int = 0, theirs: int = 1, p_home: int = 0) -> void:
		clubs = Vector2i(yours, theirs)
		home = p_home

	func same(other: Matchup) -> bool:
		return other != null and clubs == other.clubs and home == other.home


static var now := Matchup.new()
static var _whites: Dictionary[int, TeamData] = {}


static func size() -> int:
	return CLUBS.size()


static func club(which: int) -> TeamData:
	return load(CLUBS[which]) as TeamData


## What a side of this match is called and wears.
static func team(side: int) -> TeamData:
	return kit(now, side)


## The visitors change into white if their own jerseys look too much like the home team's.
static func kit(match_up: Matchup, side: int) -> TeamData:
	return whites(match_up.clubs[side]) if wears_white(match_up, side) else club(match_up.clubs[side])


static func wears_white(match_up: Matchup, side: int) -> bool:
	var home: TeamData = club(match_up.clubs[match_up.home])
	return side != match_up.home and home.main_colour.ok_hsl_l < LIGHT and alike(home, club(match_up.clubs[side]))


static func alike(a: TeamData, b: TeamData) -> bool:
	return _seen(a.main_colour).distance_to(_seen(b.main_colour)) < ALIKE


## A colour as a place, so that far apart means it looks different.
static func _seen(colour: Color) -> Vector3:
	var strong: float = colour.ok_hsl_s * minf(colour.ok_hsl_l, 1.0 - colour.ok_hsl_l) * 1.2
	return Vector3(colour.ok_hsl_l, strong * cos(colour.ok_hsl_h * TAU), strong * sin(colour.ok_hsl_h * TAU))


## The same team in white jerseys.
static func whites(which: int) -> TeamData:
	if not _whites.has(which):
		var own: TeamData = club(which)
		var made: TeamData = own.duplicate() as TeamData
		made.main_colour = WHITE
		made.helmet_colour = WHITE
		made.accent_colour = own.brand_colour
		made.trim_colour = own.pants_colour
		made.print_colour = own.brand_colour
		made.print_edge = own.pants_colour
		_whites[which] = made
	return _whites[which]


## The next team up or down the list, round and round, that is not the other one.
static func next(from: int, way: int, taken: int) -> int:
	var to: int = posmod(from + way, size())
	return to if to != taken else posmod(to + way, size())
