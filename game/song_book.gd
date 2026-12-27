class_name SongBook
extends Resource
## Which songs play where.

const FILE := "res://data/songs.tres"

## Behind the menus, in any order.
@export var menu: Array[Song] = []
## In the arena while play is stopped.
@export var stoppage: Array[Song] = []
## After your team scores.
@export var goal: Song


static func read() -> SongBook:
	return load(FILE) as SongBook


func all() -> Array[Song]:
	var songs: Array[Song] = menu.duplicate()
	songs.append_array(stoppage)
	songs.append(goal)
	return songs
