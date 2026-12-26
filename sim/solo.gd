class_name Solo
extends RefCounted
## One man alone against the goalie: a penalty shot, or a turn in the shootout.

var shooter: int
var shootout: bool
## Seconds until he may go.
var wait: float
## Seconds since he went, and since the puck left his stick.
var clock: float = 0.0
var loose: float = 0.0


func _init(p_shooter: int, p_shootout: bool, p_wait: float) -> void:
	shooter = p_shooter
	shootout = p_shootout
	wait = p_wait
