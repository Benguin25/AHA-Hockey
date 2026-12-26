class_name GameSettings
extends RefCounted
## What the player picked in the menu, remembered between sessions.

const FILE := "user://settings.cfg"
const LEVELS: Array[String] = ["rookie", "pro", "all_star"]
const LEVEL_NAMES: Array[String] = ["Rookie", "Pro", "All-Star"]
const MINUTES: Array[int] = [2, 3, 4, 5, 8, 10]
const GRAPHICS: Array[String] = ["Low", "Medium", "High"]

var level: int = 1
## Minutes per period.
var minutes: int = 4
## 0 to 10.
var volume: int = 7
var crowd: int = 7
var graphics: int = 2
var fullscreen: bool = true
## Which of the two teams is yours.
var team: int = 0
## The first-game hints have been shown.
var taught: bool = false


func read() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) != OK:
		return
	level = clampi(int(file.get_value("game", "level", level)), 0, LEVELS.size() - 1)
	minutes = int(file.get_value("game", "minutes", minutes))
	if minutes not in MINUTES:
		minutes = 4
	team = clampi(int(file.get_value("game", "team", team)), 0, 1)
	taught = bool(file.get_value("game", "taught", taught))
	volume = clampi(int(file.get_value("sound", "volume", volume)), 0, 10)
	crowd = clampi(int(file.get_value("sound", "crowd", crowd)), 0, 10)
	graphics = clampi(int(file.get_value("picture", "graphics", graphics)), 0, GRAPHICS.size() - 1)
	fullscreen = bool(file.get_value("picture", "fullscreen", fullscreen))


func write() -> void:
	var file := ConfigFile.new()
	file.set_value("game", "level", level)
	file.set_value("game", "minutes", minutes)
	file.set_value("game", "team", team)
	file.set_value("game", "taught", taught)
	file.set_value("sound", "volume", volume)
	file.set_value("sound", "crowd", crowd)
	file.set_value("picture", "graphics", graphics)
	file.set_value("picture", "fullscreen", fullscreen)
	file.save(FILE)
