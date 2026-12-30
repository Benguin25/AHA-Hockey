class_name League
extends RefCounted
## The made-up teams, and who meets whom in this match. Side 0 is always the
## player's own team, side 1 the other one. Either can be the home team.

const CLUBS: Array[String] = [
	"res://data/teams/krackers.tres", "res://data/teams/hotwings.tres", "res://data/teams/fryers.tres", "res://data/teams/mild.tres",
	"res://data/teams/brewins.tres", "res://data/teams/quacks.tres", "res://data/teams/shakes.tres", "res://data/teams/boilers.tres",
	"res://data/teams/savers.tres", "res://data/teams/flans.tres", "res://data/teams/candycanes.tres", "res://data/teams/backhoes.tres",
	"res://data/teams/avalunch.tres", "res://data/teams/jorts.tres", "res://data/teams/stares.tres", "res://data/teams/pancakes.tres",
	"res://data/teams/rings.tres", "res://data/teams/canoedians.tres", "res://data/teams/breadators.tres", "res://data/teams/evileggs.tres",
	"res://data/teams/eyelanders.tres", "res://data/teams/strangers.tres", "res://data/teams/cinnators.tres", "res://data/teams/pigeons.tres",
	"res://data/teams/boos.tres", "res://data/teams/lightbulbs.tres", "res://data/teams/leaks.tres", "res://data/teams/manmoths.tres",
	"res://data/teams/coconuts.tres", "res://data/teams/knits.tres", "res://data/teams/bottlecaps.tres", "res://data/teams/jetlags.tres",
	# The countries (tools/make_nations.py). Saved games number the teams, so new ones only go at the end.
	"res://data/teams/nation_canada.tres", "res://data/teams/nation_usa.tres", "res://data/teams/nation_russia.tres", "res://data/teams/nation_finland.tres",
	"res://data/teams/nation_sweden.tres", "res://data/teams/nation_czechia.tres", "res://data/teams/nation_switzerland.tres", "res://data/teams/nation_germany.tres"]
## The two leagues, one after the other in CLUBS, and how many teams each has.
enum Group { AHA, INTERNATIONAL }
const GROUPS: Array[String] = ["AHA", "International"]
const SIZES: Array[int] = [32, 8]
const WHITE := Color(0.93, 0.93, 0.92)


## What a team can wear: its own colours, white, or something special.
enum Wear { HOME, AWAY, SPECIAL }


## Two teams, what each wears, and which side is at home.
class Matchup:
	extends RefCounted
	var clubs := Vector2i(0, 1)
	var home: int = 0
	var wear := Vector2i(Wear.HOME, Wear.AWAY)
	## Created players on each side. They take the first places on the roster.
	var guests: Array[Array] = [[], []]
	## Changes a side's roster before anybody sees it: (its team, which side). For Be a Pro.
	var casting := Callable()
	var _squads: Array[TeamData] = [null, null]

	func _init(yours: int = 0, theirs: int = 1, p_home: int = 0, p_wear := Vector2i(Wear.HOME, Wear.AWAY)) -> void:
		clubs = Vector2i(yours, theirs)
		home = p_home
		wear = p_wear

	func same(other: Matchup) -> bool:
		if casting.is_valid() or other != null and other.casting.is_valid():
			return self == other
		if other == null or clubs != other.clubs or home != other.home or wear != other.wear:
			return false
		for side: int in 2:
			if guests[side].size() != other.guests[side].size():
				return false
			for i: int in guests[side].size():
				if not (guests[side][i] as CreatedPlayer).same(other.guests[side][i] as CreatedPlayer):
					return false
		return true

	func invite(side: int, player: CreatedPlayer) -> void:
		if player != null:
			guests[side].append(player)
			_squads[side] = null

	## A side in its jersey, with its created players.
	func squad(side: int) -> TeamData:
		if guests[side].is_empty() and not casting.is_valid():
			return League.dressed(clubs[side], wear[side] as Wear)
		if _squads[side] == null:
			_squads[side] = League.dressed(clubs[side], wear[side] as Wear).own_copy()
			for man: int in guests[side].size():
				_squads[side].sign_up(man, guests[side][man] as CreatedPlayer)
			if casting.is_valid():
				casting.call(_squads[side], side)
		return _squads[side]


static var now := Matchup.new()
static var _dressed: Dictionary[Vector2i, TeamData] = {}


static func size() -> int:
	return CLUBS.size()


static func club(which: int) -> TeamData:
	return load(CLUBS[which]) as TeamData


## What a side of this match is called and wears.
static func team(side: int) -> TeamData:
	return now.squad(side)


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


## The numbers of a league's teams.
static func teams_of(group: Group) -> Array[int]:
	var made: Array[int] = []
	made.assign(range(_first_of(group), _first_of(group) + SIZES[group]))
	return made


static func group_of(which: int) -> Group:
	return Group.INTERNATIONAL if which >= SIZES[Group.AHA] else Group.AHA


static func _first_of(group: Group) -> int:
	return SIZES[Group.AHA] if group == Group.INTERNATIONAL else 0


## The next team up or down its own league, round and round. Both sides may be the same team.
static func next(from: int, way: int) -> int:
	var group: Group = group_of(from)
	return _first_of(group) + posmod(from - _first_of(group) + way, SIZES[group])


## If a saved game numbers its teams as we do. Teams added at the end change nothing.
static func knows(clubs: Array) -> bool:
	return clubs.size() >= SIZES[Group.AHA] and clubs == Array(CLUBS).slice(0, clubs.size())
