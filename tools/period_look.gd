extends "res://tools/smash_look.gd"
## The last seconds of a period as the player sees them, and what is played. Film strip.
## Run: godot --path . --windowed --resolution 1280x720 res://tools/period_look.tscn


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
	for i: int in 60:
		_step()
	sim.clock = 11.0
	var strip: Image = Image.create(CELL.x * COLUMNS, CELL.x * 9 / 16 * 4, false, Image.FORMAT_RGB8)
	var made: int = 0
	var beeps: int = 0
	var horns: int = 0
	var second: int = 0
	for tick: int in 60 * 60:
		var was: MatchSim.Phase = sim.phase
		_step()
		if was == MatchSim.Phase.PLAY and sim.phase == MatchSim.Phase.DEAD and sim.clock > 0.0:
			print("whistle with %.1f left" % sim.clock)
		if _main.sounds._second != second:
			second = _main.sounds._second
			beeps += int(second > 0)
		horns = maxi(horns, int(_main.sounds._horn_at > 0))
		var shoot: bool = tick % 55 == 20 and sim.clock > 0.0 or sim.clock == 0.0 and tick % 40 == 0
		if shoot and made < 16:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			var picture: Image = get_viewport().get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			picture.resize(CELL.x, CELL.x * 9 / 16)
			strip.blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), Vector2i(made % COLUMNS * CELL.x, made / COLUMNS * CELL.x * 9 / 16))
			RenderingServer.render_loop_enabled = false
			made += 1
		if sim.period == 2:
			break
	print("%d beeps, %d horn, period %d" % [beeps, horns, sim.period])
	strip.save_png(_out + "period.png")
	get_tree().quit()


func _step() -> void:
	_tick()
	_main._process(MatchSim.DT)
