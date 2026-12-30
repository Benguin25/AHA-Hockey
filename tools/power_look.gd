extends "res://tools/juice_look.gd"
## Pictures of the powerups, from the game's camera and from the ice.
## Run: godot --path . --windowed --resolution 1280x720 res://tools/power_look.tscn -- men bar


func _play() -> void:
	_main.settings.powerups = true
	await super._play()


## Each kind on a man with the puck, and the tiny goalie.
func _men() -> void:
	var all: Array[Image] = []
	for kind: int in range(Powers.Kind.SHOT, Powers.Kind.TINY + 1):
		_clear_ice()
		var sim: MatchSim = _main.sim
		for s: SkaterState in sim.skaters:
			s.power = 0
			s.power_left = 0.0
		var end: float = MatchSim.attack_dir(0)
		var me: SkaterState = sim.skaters[0]
		me.pos = Vector2(1.0, sim.rink.goal_line_z() * end * 0.55)
		sim._give_puck(me)
		_main._remember()
		sim.powers.ready[0] = kind
		_main.seat.skater = 0
		sim.played.assign([true, false, false, false, false, false])
		sim.phase = MatchSim.Phase.PLAY
		var inputs: Array[SkaterInput] = []
		for s: SkaterState in sim.skaters:
			inputs.append(SkaterInput.new())
			inputs[-1].aim = Vector3(0, 0, sim.rink.goal_line_z() * end)
		sim.skaters[0].power_was_down = false
		inputs[0].power = true
		for i: int in 40:
			inputs[0].move = Vector2(0.4, end * 0.5)
			_main._remember()
			sim.tick(inputs)
			_main._tell_everyone(sim.events.duplicate())
			_main._draw_play(sim, 1.0, MatchSim.DT)
			if i % 4 == 0:
				RenderingServer.render_loop_enabled = true
				await RenderingServer.frame_post_draw
		_main.camera.follow(sim.puck.pos, Vector3.ZERO, sim.puck.flat_pos(), 5.0)
		all.append(await _picture())
		var at := Vector3(me.pos.x, 1.0, me.pos.y)
		if kind == Powers.Kind.TINY:
			at = Vector3(0.0, 0.8, sim.rink.goal_line_z() * end)
		all.append(await _picture(at + Vector3(4.5, 1.2, -end * 5.0), at))
	_sheet(all, 2, "powers")


## The meter filling up, and a full one.
func _bar() -> void:
	var all: Array[Image] = []
	_main.hud.visible = true
	_main.hud.set_playing(true)
	for kind: int in range(Powers.Kind.NONE, Powers.Kind.TINY + 1):
		_clear_ice()
		_main.sim.powers.meter[0] = 0.6
		_main.sim.powers.ready[0] = kind
		_main.hud.show_state(_main.sim.skaters[0], _main.sim, _main.stats, Vector2(600, 300), 0.02)
		all.append(await _picture())
	_sheet(all, 2, "bar")
