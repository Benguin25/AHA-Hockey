class_name TeamScale
extends Resource
## The numbers a team shows in the menus. The average of nine players hardly differs from one
## team to the next, so what is left of the difference is stretched. Only for the eye: games
## go by the players themselves.

## What an average team shows, and the average of players that is.
@export_range(60, 95, 1) var middle: float
@export_range(60, 95, 1) var players_middle: float
## How many points one point of difference shows as: offense, defense, goalie.
@export var stretch: Vector3
@export_range(40, 80, 1) var least: int


func shown(average: float, part: int) -> int:
	return clampi(roundi(middle + (average - players_middle) * stretch[part]), least, Skills.MOST)
