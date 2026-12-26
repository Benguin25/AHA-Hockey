class_name GameSettings
extends RefCounted
## What the player picked in the menu, remembered between sessions.

const FILE := "user://settings.cfg"
const LEVELS: Array[String] = ["rookie", "pro", "all_star"]
const LEVEL_NAMES: Array[String] = ["Rookie", "Pro", "All-Star"]
const MINUTES: Array[int] = [2, 3, 4, 5, 8, 10]

var level: int = 1
## Minutes per period.
var minutes: int = 4
## 0 to 10.
var volume: int = 7


func read() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) != OK:
		return
	level = clampi(int(file.get_value("game", "level", level)), 0, LEVELS.size() - 1)
	minutes = int(file.get_value("game", "minutes", minutes))
	if minutes not in MINUTES:
		minutes = 4
	volume = clampi(int(file.get_value("sound", "volume", volume)), 0, 10)


func write() -> void:
	var file := ConfigFile.new()
	file.set_value("game", "level", level)
	file.set_value("game", "minutes", minutes)
	file.set_value("sound", "volume", volume)
	file.save(FILE)
