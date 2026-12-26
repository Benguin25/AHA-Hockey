extends SceneTree
## Plays AI hockey without drawing it and measures the animation: skates that
## slide sideways, blades off the ice, hands off the stick and parts that jump.
## Run: godot --headless --path . -s res://tools/check_animation.gd

const SECONDS: int = 150


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var levels: Array[AiLevel] = [pro, pro]
	var t: SimTuning = load("res://tuning/sim.tres") as SimTuning
	var sim := MatchSim.new(load("res://tuning/rink.tres") as RinkSpec, t, load("res://tuning/match.tres") as MatchConfig,
		7, levels, load("res://tuning/ai.tres") as AiTuning)
	var holder := Node3D.new()
	root.add_child(holder)
	var views: Array[SkaterView] = []
	var before: Array[SkaterState] = []
	for s: SkaterState in sim.skaters:
		var view := SkaterView.new()
		holder.add_child(view)
		view.build(SkaterView.team_data(s.team), sim.roster_spot(s.id), s.id)
		views.append(view)
		before.append(SkaterState.new())
	var scene := SkaterView.Scene.new()
	scene.rink = sim.rink
	var none: Array[SkaterInput] = []
	none.resize(sim.skaters.size())
	var on_ice: int = 0
	var slid: int = 0
	var slide_total: float = 0.0
	var under: int = 0
	var frames: int = 0
	var jumps: Dictionary[String, int] = {}
	var last: Array[Dictionary] = []
	for view: SkaterView in views:
		last.append({})
	for tick: int in SECONDS * 60:
		for i: int in views.size():
			before[i].copy_from(sim.skaters[i])
		sim.tick(none)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.FACEOFF_SET:
				for i: int in views.size():
					before[i].copy_from(sim.skaters[i])
					last[i] = {}
			SkaterView.act(e, sim, views)
		scene.puck = sim.puck.pos
		scene.puck_vel = sim.puck.vel
		scene.carrier = sim.puck.carrier
		scene.fight = sim.fight
		scene.faceoff = sim.phase == MatchSim.Phase.FACEOFF
		for i: int in views.size():
			var view: SkaterView = views[i]
			var s: SkaterState = sim.skaters[i]
			view.show_state(before[i], s, 1.0, t, 1.0 / 60.0, scene)
			frames += 1
			var now: Dictionary = view.joints()
			if not last[i].is_empty():
				for k: int in 2:
					var word: String = "foot_L" if k == 0 else "foot_R"
					var skate: Transform3D = now[word]
					var sole: Vector3 = skate * Vector3(0, -0.15, -0.03)
					var old: Transform3D = last[i][word]
					var gone: Vector3 = (sole - old * Vector3(0, -0.15, -0.03)) * 60.0
					if sole.y < -0.05:
						under += 1
					if sole.y < 0.02 and not s.stopping and not s.down and s.stun_left == 0.0:
						on_ice += 1
						var across: float = absf(gone.dot(skate.basis.x.normalized()))
						slide_total += across
						slid += int(across > 2.0)
				for joint: String in now:
					var a: Vector3 = (now[joint] as Transform3D).origin - view.global_position
					var b: Vector3 = (last[i][joint] as Transform3D).origin - (last[i]["body"] as Transform3D).origin
					var limit: float = 0.42 if joint.begins_with("hand") or joint == "blade" else 0.20
					if a.distance_to(b) > limit:
						var what: String = joint + " " + view.doing()
						jumps[what] = jumps.get(what, 0) + 1
						if OS.get_cmdline_user_args().has("why") and what.ends_with("skating"):
							print("why ", joint, " ", a.distance_to(b), " vel ", before[i].vel, s.vel, " turn ", rad_to_deg(angle_difference(before[i].facing, s.facing)), " stick ", rad_to_deg(s.stick_angle - before[i].stick_angle), " poke ", s.poke_left, " deke ", s.deke_left, " back ", s.backskating, " phase ", sim.phase)
			now["body"] = view.global_transform
			last[i] = now
	print("%d frames. Sideways slide of a skate on the ice: %.2f m/s average, over 2 m/s in %.1f%% of frames" % [
		frames, slide_total / on_ice, 100.0 * slid / on_ice])
	print("skate under the ice: %d. Jumps in one frame: %s" % [under, jumps])
	quit()
