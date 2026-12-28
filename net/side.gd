class_name Side
extends RefCounted
## In a versus game the friend sees the rink turned half way round, with his own
## team as team 0. So camera, HUD, sounds and arena never need to know. This
## turns everything that crosses the wire.

var turned: bool
## One more for each team at the end, for when its goalie is off.
const EXTRAS: int = 2
## Skaters on the host's team 0 and team 1.
var sizes: Array[int]


func _init(p_turned: bool, p_sizes: Array[int]) -> void:
	turned = p_turned
	sizes = p_sizes


func count() -> int:
	return sizes[0] + sizes[1] + EXTRAS


## The host's team of one of his numbers.
func host_team(id: int) -> int:
	var men: int = sizes[0] + sizes[1]
	return int(id >= sizes[0]) if id < men else id - men


## From the host's number for a skater to ours.
func skater(id: int) -> int:
	if not turned or id < 0:
		return id
	var men: int = sizes[0] + sizes[1]
	if id >= men:
		return men * 2 + 1 - id
	return id + sizes[1] if id < sizes[0] else id - sizes[0]


func team(which: int) -> int:
	return 1 - which if turned and which >= 0 else which


func flat(at: Vector2) -> Vector2:
	return -at if turned else at


func place(at: Vector3) -> Vector3:
	return Vector3(-at.x, at.y, -at.z) if turned else at


func angle(value: float) -> float:
	return wrapf(value + PI, -PI, PI) if turned else value


## The same rink from this side: turned round, the benches are across the ice.
func rink(theirs: RinkSpec) -> RinkSpec:
	return theirs.seen_from_behind() if turned else theirs


## The same match from this side.
func config(theirs: MatchConfig) -> MatchConfig:
	var ours: MatchConfig = theirs.duplicate() as MatchConfig
	if turned:
		ours.skaters_team_0 = theirs.skaters_team_1
		ours.skaters_team_1 = theirs.skaters_team_0
	return ours
