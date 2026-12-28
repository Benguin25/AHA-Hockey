extends SceneTree
## How the picture for two people behaves over computer games: does it show the puck and both
## of them, and does it jump? Run: godot --headless --path . -s res://tools/two_camera.gd

const TICKS: int = 7200


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	root.size = Vector2i(1920, 1080)
	for team: int in [-1, 1, 0]:
		_watch(team)
	quit()


## Team of the second person, or -1 for one person alone.
func _watch(team: int) -> void:
	var rig := CameraRig.new()
	root.add_child(rig)
	var view := load("res://tuning/camera.tres") as CameraTuning
	var made: MatchSim = _match()
	rig.two = team >= 0
	rig.versus = team == 1
	rig.setup(view, MatchSim.attack_dir(0), Vector2.ZERO)
	var seats: Array[HumanSeat] = [HumanSeat.new(0, made.centre_of(0).id)]
	if team >= 0:
		seats.append(HumanSeat.new(team, made.centre_of(team).id))
		HumanSeat.share(seats, made)
	var out := Vector3.ZERO
	var counted: int = 0
	var was: Vector3 = rig.position
	var speed := Vector3.ZERO
	var jumps: int = 0
	var fastest: float = 0.0
	var turns: float = 0.0
	for i: int in TICKS:
		var inputs: Array[SkaterInput] = []
		inputs.resize(made.skaters.size())
		made.tick(inputs)
		for seat: HumanSeat in seats:
			seat.follow_play(made)
		var a: Vector2 = made.skaters[seats[0].skater].pos
		var b: Vector2 = made.skaters[seats[1].skater].pos if team >= 0 else Vector2.INF
		rig.follow(made.puck.pos, made.puck.vel, a, MatchSim.DT, b)
		var now: Vector3 = (rig.position - was) / MatchSim.DT
		was = rig.position
		if made.phase != MatchSim.Phase.PLAY:
			speed = now
			continue
		counted += 1
		var pull: float = (now - speed).length() / MatchSim.DT
		jumps += int(pull > 60.0)
		turns += pull
		fastest = maxf(fastest, now.length())
		speed = now
		out.x += int(not _seen(rig, made.puck.pos))
		out.y += int(not _seen(rig, Vector3(a.x, 1.0, a.y)))
		out.z += int(b.is_finite() and not _seen(rig, Vector3(b.x, 1.0, b.y)))
	out *= 100.0 / counted
	print("%-10s puck out %4.1f%%  first out %4.1f%%  second out %4.1f%%  fastest %4.1f m/s  pull %5.1f m/s2  jolts %d" % [
		["alone", "co-op", "versus"][team + 1], out.x, out.y, out.z, fastest, turns / counted, jumps])
	HumanSeat.part(seats)
	rig.queue_free()


static func _match() -> MatchSim:
	var pro := load("res://tuning/ai_pro.tres") as AiLevel
	var levels: Array[AiLevel] = [pro, pro]
	return MatchSim.new(load("res://tuning/rink.tres") as RinkSpec, load("res://tuning/sim.tres") as SimTuning, load("res://tuning/match.tres") as MatchConfig, 7, levels, load("res://tuning/ai.tres") as AiTuning)


static func _seen(rig: CameraRig, at: Vector3) -> bool:
	return Rect2(0, 0, 1920, 1080).grow(-20).has_point(rig.unproject_position(at)) and not rig.is_position_behind(at)
