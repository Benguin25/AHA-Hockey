class_name SkillStick
extends RefCounted
## The right stick. For shots forward is the way he attacks, so for a man who goes down
## the screen it is down. Hits are always up on the screen. With the puck: pull it back and push it forward to shoot, straight forward for
## a quick wrist shot, and to the side to carry the puck there, forehand to backhand. Without it a flick up or to the side is a body check, held it waits for somebody to hit, and
## in a fight a punch. While a pass is on its way, holding it is a one-timer.

## What a flick means right now.
enum Play { PUCK, PASS_COMING, LOOSE, ANY_FLICK }
enum Zone { REST, UP, DOWN, LEFT, RIGHT }

var shoot: bool = false
## He let go without shooting.
var keep: bool = false
## How far the puck is carried to a side of the screen: -1 left, 1 right.
var across: float = 0.0
var _t: PadTuning
var _zone: Zone = Zone.REST
var _pulled: bool = false
## Pulled back since before it meant anything, or done with. Has to move first.
var _spent: bool = false
## Forward is down on the screen right now.
var _turned: bool = false
var _slack: float = 0.0
var _shoot_ticks: int = 0
## Still holding the stick where he flicked it for a hit.
var _hitting: bool = false


func _init(tuning: PadTuning) -> void:
	_t = tuning


## Whatever it is doing now is over. It has to move again to count.
func forget() -> void:
	_pulled = false
	_spent = true
	_hitting = false
	_shoot_ticks = 0


## Once a tick. Down is positive, like on the screen. Down_ice when he attacks down the screen.
func read(at: Vector2, play: Play, dt: float, down_ice: bool = false) -> void:
	var turned: bool = down_ice and play in [Play.PUCK, Play.PASS_COMING]
	if turned:
		at.y = -at.y
	if turned != _turned:
		_turn(play)
	keep = false
	var before: Zone = _zone
	_zone = _zone_of(at)
	var moved: bool = _zone != before
	if moved:
		_spent = false
	_shoot_ticks = maxi(_shoot_ticks - 1, 0)
	var flicked: bool = moved and _zone != Zone.REST
	if play != Play.LOOSE or _zone in [Zone.REST, Zone.DOWN]:
		_hitting = false
	match play:
		Play.PUCK:
			_with_puck(at, flicked, dt)
		Play.PASS_COMING:
			_pulled = _zone in [Zone.DOWN, Zone.UP] and not _spent
			_slack = 0.0
		Play.LOOSE:
			_pulled = false
			if flicked and _zone != Zone.DOWN:
				_shoot_ticks = _t.flick_ticks
				_hitting = true
		Play.ANY_FLICK:
			_pulled = false
			if flicked:
				_shoot_ticks = _t.flick_ticks
	shoot = _pulled or _hitting or _shoot_ticks > 0
	var far: float = (absf(at.x) - _t.dead) / (_t.carry - _t.dead)
	across = signf(at.x) * clampf(far, 0.0, 1.0) if play == Play.PUCK and not _pulled else 0.0


## Up is down from now on. The stick itself did not move, so that is no flick, and a hit he is
## still holding does not become a wind-up when he gets the puck.
func _turn(play: Play) -> void:
	_turned = not _turned
	_pulled = false
	if _zone in [Zone.UP, Zone.DOWN]:
		_zone = Zone.DOWN if _zone == Zone.UP else Zone.UP
		_spent = play == Play.PUCK


func _with_puck(at: Vector2, flicked: bool, dt: float) -> void:
	if _pulled:
		if at.y < -_t.forward:
			_pulled = false
			_spent = true
		elif at.length() < _t.rest:
			_slack += dt
			if _slack >= _t.change_of_mind:
				_pulled = false
				keep = true
		else:
			# It may roll round the edge on its way forward.
			_slack = 0.0
	elif _zone == Zone.DOWN and not _spent:
		_pulled = true
		_slack = 0.0
	elif flicked and _zone == Zone.UP:
		_shoot_ticks = 1


func _zone_of(at: Vector2) -> Zone:
	if at.length() < _t.rest:
		return Zone.REST
	if at.length() < _t.push:
		return _zone
	if absf(at.x) > absf(at.y):
		return Zone.LEFT if at.x < 0.0 else Zone.RIGHT
	return Zone.DOWN if at.y > 0.0 else Zone.UP
