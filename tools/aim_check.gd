extends "res://tools/capture.gd"
## Real clicks in the real game: the mouse goes to a part of the net, a shot is
## taken, and this says where it crossed the goal line. The goalie is out of it.
## Run: godot --path . --windowed --resolution 960x540 res://tools/aim_check.tscn

## Where the mouse is, seen from the middle of the net: 1 is a post, the bar or the ice.
const SPOTS: Array[Array] = [["left", -1.3, 0.0], ["right", 1.3, 0.0], ["middle", 0.0, 0.0],
	["top left", -1.3, -1.3], ["top right", 1.3, -1.3], ["low left", -1.3, 1.3], ["low right", 1.3, 1.3]]
## Where he shoots from and how he is skating.
const FROM: Array[Array] = [[Vector2(0, -16), Vector2(0, -5)], [Vector2(-6, -19), Vector2(7, 0)], [Vector2(6, -14), Vector2(0, 8)]]


func _play() -> void:
	# The mouse on the desk must not move the aim.
	get_window().mouse_passthrough = true
	_main.settings.refs = 0
	_main.start(true)
	_main._cut_to(CameraShots.Show.NONE)
	await _wait(0.5)
	var sim: MatchSim = _main.sim
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var wrong: int = 0
	var shots: int = 0
	var on_net: int = 0
	for spot: Array in SPOTS:
		var said: String = "%s:" % spot[0]
		for from: Array in FROM:
			var me: SkaterState = sim.skaters[_main.seat.skater]
			sim.phase = MatchSim.Phase.PLAY
			sim.dead_timer = 0.0
			for s: SkaterState in sim.skaters:
				if s != me:
					s.pos = Vector2(-10.0 + s.id * 3.0, 24.0)
					s.vel = Vector2.ZERO
			for g: GoalieState in sim.goalies:
				g.pos = Vector2(0, 100)
			me.pos = from[0]
			me.vel = from[1]
			me.facing = me.vel.angle()
			sim._give_puck(me)
			await _wait(0.25)
			var net: Rect2 = Aiming.net_on_screen(_main.camera, screen, -1.0, sim.rink, _main._camera_tuning)
			var asked_at: Vector2 = net.get_center() + net.size * 0.5 * Vector2(spot[1], spot[2])
			_point(asked_at)
			await get_tree().process_frame
			if spot[0] in ["top right", "low left"] and from == FROM[0]:
				await _shot("aim_%s" % (spot[0] as String).replace(" ", "_"))
			_click(true)
			await get_tree().physics_frame
			await get_tree().physics_frame
			if spot[0] == "top right" and from == FROM[0]:
				await _shot("aim_pressed")
			_click(false)
			if _main._keys.cursor.distance_to(asked_at) > 2.0:
				said += "  SOMEBODY MOVED THE MOUSE"
				wrong += 1
				continue
			var went: bool = false
			for i: int in 20:
				await get_tree().physics_frame
				if sim.puck.carrier != me.id:
					went = true
					break
			if not went:
				said += "  NO SHOT"
				wrong += 1
				continue
			var at: Vector3 = sim.rink.crossing(sim.puck.pos, sim.puck.vel, -1.0, sim.tuning.gravity)
			# Which side of the middle of the net that is on the screen.
			var middle: Vector2 = _main.camera.unproject_position(Vector3(0, at.y, at.z))
			var side: float = _main.camera.unproject_position(at).x - middle.x
			var hit: bool = sim.rink.in_net_mouth(at)
			var asked: float = float(spot[1])
			var ok: bool = asked == 0.0 and absf(at.x) < 0.5 or asked != 0.0 and signf(side) == signf(asked)
			if float(spot[2]) < 0.0:
				ok = ok and at.y > 0.6
			elif float(spot[2]) > 0.0:
				ok = ok and at.y < 0.4
			shots += 1
			on_net += int(hit)
			wrong += int(not ok)
			said += "  (%.2f across, %.2f up%s%s)" % [at.x, at.y, "" if hit else ", missed the net", "" if ok else ", WRONG PLACE"]
			await _wait(0.15)
		print(said)
	print("%d shots, %d on net, %d in the wrong place" % [shots, on_net, wrong])
	get_tree().quit()
