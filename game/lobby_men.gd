class_name LobbyMen
extends MenuMen
## Everybody in an online lobby, standing next to each other on the ice and alive. The rink
## behind them is a picture taken from the same spot (tools/lobby_photo.gd).

const PLACES: int = 4
const GAP: float = 1.55
## The camera of the picture.
const FROM := Vector3(0, 1.15, 9.0)
const TO := Vector3(0, 1.0, 0)
const LENS: float = 25.0
## Those further out turn a little to the middle.
const TURN: float = -6.0
## Seconds a celly goes on.
const CELLY_TIME: float = 5.0
const FRONT: float = 5.0
const BEHIND: float = 11.0

var _celly_left: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _wears: Array[int] = [-1, -1, -1, -1]


static func x_of(place: int) -> float:
	return (place - (PLACES - 1) * 0.5) * GAP


func build() -> void:
	_build_stage(FROM, TO, LENS)
	for i: int in PLACES:
		_add_man(i)


func _add_man(i: int) -> void:
	var x: float = x_of(i)
	var man := Man.new()
	man.idle = IdlePose.new(i + 1)
	man.corner = Node3D.new()
	_port.add_child(man.corner)
	man.holder = Node3D.new()
	man.holder.position = Vector3(x, 0, 0)
	man.holder.rotation_degrees.y = 180.0 + ((PLACES - 1) * 0.5 - i) * TURN
	man.corner.add_child(man.holder)
	man.view = SkaterView.stand_in(man.holder)
	man.view.build(League.club(i), i + 1, i + 1)
	man.corner.visible = false
	_men.append(man)
	var chest := Vector3(x, 1.0, 0)
	man.key = _lamp(man.corner, Vector3(x * 1.2, 3.2, 6.0), chest, FRONT, WARM, 11, 0.3)
	man.glow = _lamp(man.corner, Vector3(x, 6.0, -3.5), chest, BEHIND, COLD, 16, 0.25)


## Somebody stands here in this club's jersey, or nobody for -1.
func put(place: int, club: int) -> void:
	_men[place].corner.visible = club >= 0
	if club < 0:
		_celly_left[place] = 0.0
		_men[place].view.calm_down()
	elif _wears[place] != club:
		_wears[place] = club
		_men[place].view.dress(League.dressed(club, League.Wear.HOME), place + 1, place + 1)


func celebrate(place: int, kind: int) -> void:
	_celly_left[place] = CELLY_TIME
	_men[place].view.show_celly(kind)


func open(_near: bool = false) -> void:
	visible = true
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	set_process(true)
	_process(0.0)


func _process(dt: float) -> void:
	for i: int in _men.size():
		if not _men[i].corner.visible:
			continue
		if _celly_left[i] > 0.0:
			_celly_left[i] -= dt
			if _celly_left[i] <= 0.0:
				_men[i].view.calm_down()
		_men[i].view.stand_idle(_men[i].idle, _men[i].left, minf(dt, 0.05))
