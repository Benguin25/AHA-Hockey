class_name Penalty
extends RefCounted
## One man's time in the box.

const KINDS: Array[String] = ["tripping", "hooking", "high_stick", "interference", "boarding", "charging",
	"cross_checking", "slashing", "delay_of_game", "roughing"]

var skater: int
var team: int
var kind: String
var length: float
## Seconds still to serve.
var left: float
## A goal against does not end a major.
var major: bool
## The man he fouled gets a penalty shot, so nobody sits.
var free_shot: bool = false


func _init(p_skater: int, p_team: int, p_kind: String, p_length: float, p_major: bool) -> void:
	skater = p_skater
	team = p_team
	kind = p_kind
	length = p_length
	left = p_length
	major = p_major
