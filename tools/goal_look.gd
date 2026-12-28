extends "res://tools/smash_look.gd"
## The same few goals in the replay, and how far the drawn puck ever gets out of
## the netting. Run: godot --path . --windowed --resolution 1280x720 res://tools/goal_look.tscn

## Where the shot comes from, how fast, how high over the line, and where across the net.
const GOALS: Array[Dictionary] = [
	{"from": Vector2(2.0, 9.0), "to": Vector2(-0.7, 1.05), "speed": 30.0},
	{"from": Vector2(0.8, 2.2), "to": Vector2(-0.6, 0.9), "speed": 16.0}]
const SHOTS: Array[int] = [20, 48, 60, 66, 76, 90]

var _worst: float = -INF


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	AudioServer.set_bus_mute(0, true)
	_main.light.set_quality(0)
	var small := Vector2i(400, 225)
	var strips: Dictionary[String, Image] = {}
	for i: int in GOALS.size():
		_make(GOALS[i])
		var replay: Replay = _main._replay
		if not replay.ready():
			print("goal %d did not go in, score %s" % [i, _main.sim.score])
			continue
		var clip: Array[Replay.Frame] = replay._clip.duplicate()
		var best: Replay.Moment = replay.best
		var sheet: Image = Image.create(small.x * SHOTS.size(), small.y * 1, false, Image.FORMAT_RGB8)
		for v: int in 1:
			replay.best = best
			replay._clip = clip.duplicate()
			_main._start_replay()
			var goal_at: float = best.until - Replay.AFTER_GOAL - best.clip_from
			var shot: int = 0
			while replay.showing and shot < SHOTS.size():
				_main._process(MatchSim.DT)
				if not replay.showing:
					break
				_measure()
				if replay._at / clip.size() * 100.0 >= SHOTS[shot]:
					RenderingServer.render_loop_enabled = true
					await RenderingServer.frame_post_draw
					var picture: Image = get_viewport().get_texture().get_image()
					picture.convert(Image.FORMAT_RGB8)
					picture.resize(small.x, small.y)
					sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, small), Vector2i(shot * small.x, v * small.y))
					RenderingServer.render_loop_enabled = false
					shot += 1
			while replay.showing:
				_main._process(MatchSim.DT)
		sheet.save_png(_out + "goal_%d.png" % i)
	print("puck past the netting: %.3f m, 0 or less is inside" % _worst)
	get_tree().quit()


## How deep the puck and the netting behind it are drawn: they must never cross.
func _measure() -> void:
	var rink: RinkSpec = _main.sim.rink
	var at: Vector3 = _main._puck_view.spot()
	var deep: float = absf(at.z) - rink.goal_line_z()
	if deep <= 0.0 or absf(at.x) > 1.0:
		return
	_worst = maxf(_worst, deep + PuckView.size_of(_main.sim.tuning).x - rink.net_depth * lerpf(1.0, NetView.SHELF, clampf(at.y / rink.net_height, 0.0, 1.0)))


func _make(goal: Dictionary) -> void:
	var sim: MatchSim = _main.sim
	_idle.clear()
	for s: SkaterState in sim.skaters:
		_idle.append(SkaterInput.new())
	while sim.phase != MatchSim.Phase.PLAY:
		_tick()
	var end: float = MatchSim.attack_dir(0)
	var line: float = sim.rink.goal_line_z()
	var from := Vector2(goal["from"].x, (line - goal["from"].y) * end)
	var places := PackedVector2Array()
	for s: SkaterState in sim.skaters:
		places.append(Vector2(-8.0 + s.id * 3.0, (line - 13.0) * end))
	places[0] = from
	places[3] = from + Vector2(-signf(from.x) * 2.5, end * 2.0)
	sim.arrange(places, 0)
	sim.skaters[0].facing = (Vector2(0, line * end) - from).angle()
	for i: int in 60:
		_tick()
	sim.goalies[1].knocked_left = 0.0
	var aim := Vector3(goal["to"].x, goal["to"].y, line * end)
	var way: Vector3 = aim - sim.puck.pos
	var flat: float = Vector2(way.x, way.z).length()
	var time: float = flat / goal["speed"]
	sim.release_puck(sim.skaters[0])
	sim.puck.vel = Vector3(way.x / time, way.y / time + 0.5 * sim.tuning.gravity * time, way.z / time)
	# Beaten: he is on the other side.
	sim.goalies[1].pos.x = -signf(aim.x) * 0.75
	var made: Array[SimEvent] = [SimEvent.new(SimEvent.SHOT, sim.tick_count, sim.puck.pos, 0, goal["speed"], "wrist", 0)]
	_main._tell_everyone(made)
	for i: int in 60:
		sim.goalies[1].pos.x = -signf(aim.x) * 0.75
		_tick()
		if i > 45 and sim.phase == MatchSim.Phase.DEAD:
			break
