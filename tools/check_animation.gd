extends SceneTree
## Plays AI hockey without drawing it and measures the animation: skates that
## slide sideways, blades off the ice, hands off the stick or on top of each other,
## and parts that jump.
## Run: godot --headless --path . -s res://tools/check_animation.gd -- [five] [goals] [why]
## "goals" lets one in every ten seconds, to see the celebrations.

const SECONDS: int = 150
## Closer together than this on the stick, one glove is inside the other.
const GLOVES_TOUCH: float = 0.17
## The shaft may miss the hole through a closed glove by this much.
const LOOSE: float = 0.03


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var levels: Array[AiLevel] = [pro, pro]
	var t: SimTuning = load("res://tuning/sim.tres") as SimTuning
	if OS.get_cmdline_user_args().has("thin"):
		# The bodies as they were before they took up more room.
		t.lean_room = 0.0
		t.down_room = 0.0
	var config: MatchConfig = load("res://tuning/match_5.tres" if OS.get_cmdline_user_args().has("five") else "res://tuning/match.tres") as MatchConfig
	var sim := MatchSim.new(load(config.rink_file) as RinkSpec, t, config, 7, levels, load(config.ai_file) as AiTuning)
	if not OS.get_cmdline_user_args().has("right"):
		sim.set_lefties([PackedInt32Array([0, 2]), PackedInt32Array([1])] as Array[PackedInt32Array])
	var holder := Node3D.new()
	root.add_child(holder)
	var views: Array[SkaterView] = []
	var before: Array[SkaterState] = []
	for s: SkaterState in sim.skaters:
		var view: SkaterView = SkaterView.stand_in(holder)
		view.build(League.team(s.team), sim.roster_spot(s.id), s.id)
		views.append(view)
		before.append(SkaterState.new())
	var scene := SkaterView.Scene.new()
	scene.rink = sim.rink
	var none: Array[SkaterInput] = []
	none.resize(sim.skaters.size())
	var on_ice: int = 0
	var slid: int = 0
	var slide_total: float = 0.0
	var slides: Dictionary[String, int] = {}
	var under: int = 0
	var frames: int = 0
	var inside: int = 0
	var when_inside: Dictionary[String, int] = {}
	## Frames where his stick goes through him, and how deep, by what he was doing.
	var poked: Dictionary[String, int] = {}
	var where: Dictionary[StringName, int] = {}
	var deepest: Dictionary[String, float] = {}
	## Frames with both hands on the stick, those with the gloves in each other, and
	## those with a glove beside the shaft. The last two by what he was doing.
	var held: Dictionary[String, int] = {}
	var bunched: Dictionary[String, int] = {}
	var missed: Dictionary[String, int] = {}
	var apart: Array[float] = []
	## Frames where the blade is bent more than 30 degrees at its neck or off the shaft, by what he was doing.
	var bent: Dictionary[String, int] = {}
	var worst_bend: float = 0.0
	var worst_low_bend: float = 0.0
	## Raised sticks whose toe points at the ice, arms in his own belly, sticks in
	## another man and sticks through the boards or the glass.
	var hanging: Dictionary[String, int] = {}
	var arms_in: Dictionary[String, int] = {}
	var stabbed: Dictionary[String, int] = {}
	var walled: Dictionary[String, int] = {}
	var puck_off: float = 0.0
	var carried: int = 0
	var jumps: Dictionary[String, int] = {}
	var last: Array[Dictionary] = []
	for view: SkaterView in views:
		last.append({})
	for tick: int in SECONDS * 60:
		for i: int in views.size():
			before[i].copy_from(sim.skaters[i])
		sim.tick(none)
		if OS.get_cmdline_user_args().has("goals") and sim.phase == MatchSim.Phase.PLAY and tick % 600 == 599:
			sim.puck.last_touch = tick / 600 % sim.skaters.size()
			sim._score_goal(1 if sim.skaters[sim.puck.last_touch].team == 1 else -1)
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
		scene.see(sim.skaters)
		scene.faceoff = sim.phase == MatchSim.Phase.FACEOFF
		for i: int in views.size():
			var view: SkaterView = views[i]
			var s: SkaterState = sim.skaters[i]
			view.show_state(before[i], s, 1.0, t, 1.0 / 60.0, scene)
			frames += 1
			var deep: float = StickRoom.depth(view._rig, view._shaft.transform) if view._shaft.visible else 0.0
			if deep > 0.02:
				var move: String = view.doing().get_slice(" at ", 0) + (" limp" if view._doll != null else " down" if s.down else "")
				where[StickRoom.worst_part] = where.get(StickRoom.worst_part, 0) + 1
				poked[move] = poked.get(move, 0) + 1
				deepest[move] = maxf(deepest.get(move, 0.0), snappedf(deep, 0.01))
			var off: Vector2 = view.blade_off()
			worst_bend = maxf(worst_bend, off.x)
			if view._blade.position.y < 0.05:
				worst_low_bend = maxf(worst_low_bend, off.x)
			if view._shaft.visible and (off.x > deg_to_rad(30.0) or off.y > 0.02):
				var how: String = view.doing().get_slice(" at ", 0) + (" clip" if view._clips.playing() else "") + (" low" if view._blade.position.y < 0.05 else " high")
				bent[how] = bent.get(how, 0) + 1
			if s.place == SkaterState.Place.ICE and view._shaft.visible:
				var act: String = view.doing().get_slice(" at ", 0) + (" limp" if view._doll != null else "")
				var up: Vector3 = view._shaft.transform.basis.y.normalized()
				var toe: Vector3 = -view._blade.transform.basis.z.normalized()
				# How the toe turns away from the line of the shaft, up or down.
				if view._doll == null and view._dropped.is_empty() and view._lying.is_empty() and view._blade.position.y > 0.5 and (toe - up * toe.dot(up)).y < -0.15:
					hanging[act] = hanging.get(act, 0) + 1
				if StickRoom.arm_depth(view._rig) > 0.03:
					arms_in[act] = arms_in.get(act, 0) + 1
				var low_end: Vector3 = view.global_transform * view._shaft.position
				var high_end: Vector3 = view.global_transform * (view._shaft.transform * Vector3.UP)
				var blade_end: Vector3 = view.global_transform * (view._blade.transform * Vector3(0, 0, -0.28))
				if maxf(sim.rink.boards_distance(Vector2(blade_end.x, blade_end.z)), sim.rink.boards_distance(Vector2(low_end.x, low_end.z))) > 0.02:
					walled[act] = walled.get(act, 0) + 1
				for k: int in views.size():
					if k != i and sim.skaters[k].place == SkaterState.Place.ICE and sim.skaters[k].pos.distance_to(s.pos) < 2.4 \
							and StickRoom.depth_in(views[k]._rig, views[k].global_transform, low_end, high_end) > 0.04:
						stabbed[act] = stabbed.get(act, 0) + 1
			if view.both_hands():
				var doing: String = view.doing().get_slice(" at ", 0)
				var top: Vector2 = view.hand_on_shaft(0)
				var low: Vector2 = view.hand_on_shaft(1)
				held[doing] = held.get(doing, 0) + 1
				apart.append(top.x - low.x)
				if top.x - low.x < GLOVES_TOUCH:
					bunched[doing] = bunched.get(doing, 0) + 1
				if maxf(top.y, low.y) > LOOSE:
					missed[doing] = missed.get(doing, 0) + 1
			var now: Dictionary = view.joints()
			if before[i].place != s.place or before[i].pos.distance_to(s.pos) > 1.0:
				# Sent somewhere else altogether.
				last[i] = {}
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
						if across > 2.0:
							var turning: float = absf(rad_to_deg(angle_difference(before[i].facing, s.facing)))
							var kind: String = "%s%s%s%s" % [view.doing().get_slice(" at ", 0), " back" if s.backskating else "", " slow" if s.vel.length() < 4.0 else " mid" if s.vel.length() < 8.0 else " fast", " turning" if turning > 2.0 else ""]
							slides[kind] = slides.get(kind, 0) + 1
						slid += int(across > 2.0)
				for joint: String in now:
					var a: Vector3 = (now[joint] as Transform3D).origin - view.global_position
					var b: Vector3 = (last[i][joint] as Transform3D).origin - (last[i]["body"] as Transform3D).origin
					var limit: float = 0.42 if joint.begins_with("hand") or joint == "blade" else 0.20
					if a.distance_to(b) > limit:
						var what: String = joint + " " + view.doing()
						jumps[what] = jumps.get(what, 0) + 1
						if OS.get_cmdline_user_args().has("why") and what.ends_with("skating"):
							print("why ", joint, " ", tick, " id ", i, " ", a.distance_to(b), " vel ", before[i].vel, s.vel, " turn ", rad_to_deg(angle_difference(before[i].facing, s.facing)), " stick ", rad_to_deg(s.stick_angle - before[i].stick_angle), " poke ", s.poke_left, " deke ", s.deke_left, " back ", s.backskating, " phase ", sim.phase)
			now["body"] = view.global_transform
			last[i] = now
		var pairs: int = _overlaps(sim, last)
		inside += pairs
		if pairs > 0:
			var when: String = MatchSim.Phase.keys()[sim.phase]
			when_inside[when] = when_inside.get(when, 0) + pairs
		if sim.puck.carrier >= 0 and sim.phase == MatchSim.Phase.PLAY:
			carried += 1
			var blade: Vector3 = (last[sim.puck.carrier]["blade"] as Transform3D).origin
			var drawn: Vector3 = sim.puck.pos + views[sim.puck.carrier].puck_sway
			puck_off += Vector2(blade.x - drawn.x, blade.z - drawn.z).length()
	print("%d frames. Sideways slide of a skate on the ice: %.2f m/s average, over 2 m/s in %.1f%% of frames" % [
		frames, slide_total / on_ice, 100.0 * slid / on_ice])
	print("where they slide: ", slides)
	print("skate under the ice: %d. Jumps in one frame: %s" % [under, jumps])
	print("stick through his own body: ", poked, " deepest ", deepest, " at ", where)
	print("blade bent off the shaft: ", bent, ", worst %.0f degrees, %.0f with the blade on the ice" % [rad_to_deg(worst_bend), rad_to_deg(worst_low_bend)])
	print("toe hangs down in the air: ", hanging, "\n  arm in his belly: ", arms_in, "\n  stick in another man: ", stabbed, "\n  stick through the boards: ", walled)
	apart.sort()
	print("both hands on the stick: ", held, "\n  gloves in each other: ", bunched, "\n  a glove beside the shaft: ", missed)
	print("  between the hands: %.2f m in the worst 1%%, %.2f m in the worst 10%%, %.2f m usually" % [apart[apart.size() / 100], apart[apart.size() / 10], apart[apart.size() / 2]])
	print("two bodies in one place: %d frames of %d, %s. The puck is drawn %.2f m from the heel of the blade" % [inside, SECONDS * 60, when_inside, puck_off / maxi(carried, 1)])
	quit()


## Pairs whose heads or hips are nearer than bodies can be.
func _overlaps(sim: MatchSim, now: Array[Dictionary]) -> int:
	var count: int = 0
	for a: SkaterState in sim.active:
		for b: SkaterState in sim.active:
			if b.id <= a.id or sim.phase == MatchSim.Phase.FIGHT or not now[a.id].has("head") or not now[b.id].has("head"):
				continue
			for one: String in ["head", "hips"]:
				for other: String in ["head", "hips"]:
					var gap: Vector3 = (now[a.id][one] as Transform3D).origin - (now[b.id][other] as Transform3D).origin
					if gap.length() < 0.32:
						count += 1
	return count
