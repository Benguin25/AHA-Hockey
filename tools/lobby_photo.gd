extends "res://tools/try_photos.gd"
## The rink behind the online lobby, with four pools of light and nobody in them. LobbyMen puts
## the living men on top, so its camera has to stay the same as this one.
## Run: tools/draw.sh res://tools/lobby_photo.tscn stage

const FILE := "res://assets/menu/lobby.jpg"


func shot_stage() -> void:
	_mood(0.10, 0.06, 0.010)
	for i: int in LobbyMen.PLACES:
		var x: float = LobbyMen.x_of(i)
		_spot(Vector3(x * 1.2, 3.2, 6.0), Vector3(x, 1.0, 0), 5.0, WARM, 11)
		_spot(Vector3(x, 8, -3.5), Vector3(x, 0.8, 0), 20.0, COLD, 8)
	await _shoot("lobby", LobbyMen.FROM, LobbyMen.TO, LobbyMen.LENS, 9.0, 0.06)
	_port.get_texture().get_image().save_jpg(FILE, 0.9)
