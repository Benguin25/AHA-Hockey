extends Node
## Pictures of a faceoff as you see it: waiting, the drop, too early, won and lost. Also a puck
## over the glass. Into screenshots/draw. Run: godot --path . --windowed --resolution 1600x900 res://tools/draw_look.tscn

const OUT := "res://screenshots/draw/"

var _main: Main


func _ready() -> void:
	GameSettings.keep_file = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_main = (load("res://game/main.tscn") as PackedScene).instantiate() as Main
	add_child(_main)
	_play.call_deferred()


func _shot(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + title + ".png")


func _until(what: Callable) -> void:
	for i: int in 900:
		if what.call():
			return
		await get_tree().process_frame
	print("FAIL  waited too long")


func _press() -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().physics_frame
		await get_tree().physics_frame


func _play() -> void:
	await get_tree().create_timer(1.0).timeout
	_main._end_opening() if _main.opening != null else null
	_main.start(false, false)
	_main.menu.visible = false
	var sim: MatchSim = _main.sim
	_main._skip_shot()
	for way: String in ["won", "early", "lost"]:
		if way == "lost":
			# A whistle first, so everybody has the usual time to get there.
			sim.blow(sim.tuning.out_pause, sim.rink.nearest_dot(Vector2(5, -20)), "over_glass")
			await _until(func() -> bool: return sim.phase == MatchSim.Phase.FACEOFF)
		else:
			sim._set_faceoff(Vector2.ZERO)
		# The game does this when it hears of the faceoff, which it does not here.
		_main.seat.skater = sim.centre_of(0).id
		await _until(func() -> bool: return sim.faceoff_timer > 0.0 and sim.faceoff_timer < 0.6)
		await _shot(way + "_1_wait")
		if way == "early":
			await _press()
			await _shot(way + "_2_early")
		else:
			await _until(func() -> bool: return sim.faceoff_timer <= 0.0)
			await _shot(way + "_2_drop")
			if way == "won":
				await _press()
		await _until(func() -> bool: return sim.phase == MatchSim.Phase.PLAY)
		await get_tree().create_timer(0.15).timeout
		await _shot(way + "_3_after")
		await get_tree().create_timer(0.5).timeout
	sim.phase = MatchSim.Phase.PLAY
	sim.puck.carrier = PuckState.NOBODY
	sim.puck.pos = Vector3(4.0, 2.0, -6.0)
	sim.puck.vel = Vector3(16.0, 6.0, -3.0)
	for i: int in 4:
		await get_tree().create_timer(0.22).timeout
		await _shot("out_%d" % i)
	print("out: %s, phase %d, puck %s" % [sim.puck_is_out(), sim.phase, sim.puck.pos])
	get_tree().quit()
