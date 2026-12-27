extends "res://tools/smash_look.gd"
## Photographs the big moments for the slider pages of the menu, in the real game.
## Run: godot --path . --windowed --resolution 1920x1080 res://tools/slider_photos.tscn
## Add "-- glass over" to make only some. "-- try" saves several moments of each
## to screenshots/ instead, to pick the best "at_tick" from.


func _play() -> void:
	_main.settings.refs = 0
	_main.settings.graphics = 2
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.light.set_quality(2)
	_eye = Camera3D.new()
	add_child(_eye)
	_eye.fov = 34.0
	_main.hud.visible = false
	_main._preview.visible = false
	for s: SkaterState in _main.sim.skaters:
		_idle.append(SkaterInput.new())
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var trying: bool = only.has("try")
	for shot: Dictionary in _list():
		if only.is_empty() or trying or shot["name"] in only:
			var moments: Array = range(6, 60, 6) if trying else [shot["at_tick"]]
			await _photograph(shot, moments, trying)
	get_tree().quit()


func _list() -> Array[Dictionary]:
	var wide: float = _main.sim.rink.half_width()
	return [
		{"name": "hits", "at": Vector2(0, -8), "vel": Vector2(0, -6), "way": Vector2(0.3, 1), "force": 14.0, "eye": Vector3(3.6, 1.1, 3.4), "at_tick": 30},
		{"name": "style", "at": Vector2(0, -8), "vel": Vector2(0, -7), "way": Vector2(1, 0.1), "force": 13.0, "eye": Vector3(1.5, 1.2, -5), "at_tick": 24},
		{"name": "glass", "at": Vector2(wide - 1.6, -9), "vel": Vector2(0, -2), "way": Vector2(1, -0.1), "force": 13.0, "eye": Vector3(-5.0, 1.8, 3.0), "at_tick": 18, "over": true},
		{"name": "over", "at": Vector2(-wide + 1.6, 3.5), "vel": Vector2(0, 2), "way": Vector2(-1, 0.1), "force": 13.0, "eye": Vector3(5.0, 2.0, 3.0), "at_tick": 24, "over": true},
		{"name": "injuries", "at": Vector2(0, -8), "vel": Vector2(0, -6), "way": Vector2(0.3, 1), "force": 14.0, "eye": Vector3(2.6, 1.3, 3.4), "at_tick": 54, "aim_low": 0.9},
		{"name": "penalties", "at": Vector2(3.0, 8.0), "vel": Vector2(0, 5), "way": Vector2(1, 0.25), "force": 12.0, "eye": Vector3(-2.4, 0.5, 3.8), "at_tick": 14},
		{"name": "goalie", "shot": true, "eye": Vector3(2.4, 1.1, 4.6), "at_tick": 30},
	]


## He stands right of the middle, because the list covers the left.
func _photograph(shot: Dictionary, moments: Array, trying: bool) -> void:
	var middle: Vector3 = _set_up(shot)
	var victim: SkaterState = _main.sim.skaters[3]
	var done: int = 0
	for moment: int in moments:
		RenderingServer.render_loop_enabled = false
		while done < moment:
			_tick()
			done += 1
		var watch: Vector3 = middle if shot.get("shot", false) else middle.lerp(Vector3(victim.pos.x, 0.7, victim.pos.y), 0.8)
		var from: Vector3 = watch + (shot["eye"] as Vector3)
		var right: Vector3 = (watch - from).cross(Vector3.UP).normalized()
		watch.y -= shot.get("aim_low", 0.0)
		_eye.look_at_from_position(from, watch - right * from.distance_to(watch) * 0.2)
		_eye.current = true
		for view: SkaterView in _main._skater_views:
			view.show_marks(false, false, false)
		RenderingServer.render_loop_enabled = true
		for i: int in 3:
			await RenderingServer.frame_post_draw
		var file: String = _out + "slider_%s_%d.jpg" % [shot["name"], moment] if trying else ProjectSettings.globalize_path("res://assets/menu/%s.jpg" % shot["name"])
		get_viewport().get_texture().get_image().save_jpg(file, 0.9)
		print(file)
