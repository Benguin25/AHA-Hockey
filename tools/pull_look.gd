extends "res://tools/smash_look.gd"
## Our goalie skates to the bench, one more skater comes on, and he goes back. Film strip.
## Run: godot --path . --windowed --resolution 1280x720 res://tools/pull_look.tscn

var _made: int = 0
var _film: Image


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	AudioServer.set_bus_mute(0, true)
	_main.light.set_quality(0)
	var sim: MatchSim = _main.sim
	_idle.clear()
	_idle.resize(sim.skaters.size())
	while sim.phase != MatchSim.Phase.PLAY:
		_step()
	_main._cut_to(_main._play_view())
	_film = Image.create(CELL.x * COLUMNS, CELL.x * 9 / 16 * 4, false, Image.FORMAT_RGB8)
	await _call(sim)
	for i: int in 7:
		await _snap(sim, 32)
	await _call(sim)
	for i: int in 7:
		await _snap(sim, 40)
	print("goalie %d, extra %d, phase %d" % [sim.goalies[0].out, GoaliePull.extra_of(sim, 0).place, sim.phase])
	_film.save_png(_out + "pull.png")
	get_tree().quit()


func _call(sim: MatchSim) -> void:
	_idle[0] = SkaterInput.new()
	_idle[0].pull_goalie = true
	_step()
	_idle[0] = null
	await _snap(sim, 20)


## From beside our goalie, wherever he is, or the play when he is gone.
func _snap(sim: MatchSim, ticks: int) -> void:
	for i: int in ticks:
		_step()
	var g: GoalieState = sim.goalies[0]
	var at: Vector2 = GoaliePull.extra_of(sim, 0).pos if g.out == GoalieState.Out.OUT else g.pos
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 40.0
	eye.look_at_from_position(Vector3(at.x - 5.5 * sim.rink.bench_side, 2.2, at.y - 3.0), Vector3(at.x, 0.9, at.y))
	if _made % 4 != 0:
		eye.current = true
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(CELL.x, CELL.x * 9 / 16)
	_film.blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), Vector2i(_made % COLUMNS * CELL.x, _made / COLUMNS * CELL.x * 9 / 16))
	RenderingServer.render_loop_enabled = false
	_made += 1
	eye.queue_free()
	_main.camera.current = true


func _step() -> void:
	_tick()
	_main._process(MatchSim.DT)
