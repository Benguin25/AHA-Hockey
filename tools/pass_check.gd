extends SceneTree
## How many passes stay on the stick of the man they are for, with everybody skating about and
## nobody in the way: godot --headless --path . -s res://tools/pass_check.gd -- tries way [sim.value=x ...]
## Ways: 0 a pass, 1 a saucer, 2 and 3 the same to a man who skates away from it.


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var tries: int = int(args[0])
	var way: int = int(args[1])
	var saucer: bool = way % 2 == 1
	var ends: Dictionary[String, int] = {}
	for i: int in tries:
		var how: String = _try(i, saucer, way >= 2, args.slice(2))
		ends[how] = ends.get(how, 0) + 1
	var words: Array[String] = []
	for how: String in ends:
		words.append("%s %.0f%%" % [how, 100.0 * ends[how] / tries])
	words.sort()
	print("%s%s: %s" % ["saucer" if saucer else "pass", " from behind" if way >= 2 else "", ", ".join(words)])
	quit()


func _try(number: int, saucer: bool, behind: bool, tweaks: PackedStringArray) -> String:
	var t: SimTuning = (load("res://tuning/sim.tres") as SimTuning).duplicate() as SimTuning
	for tweak: String in tweaks:
		t.set(tweak.get_slice("=", 0).trim_prefix("sim."), float(tweak.get_slice("=", 1)))
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var sim := MatchSim.new(load("res://tuning/rink.tres") as RinkSpec, t, load("res://tuning/practice.tres") as MatchConfig, number, [pro, pro] as Array[AiLevel], load("res://tuning/ai.tres") as AiTuning)
	var dice := RandomNumberGenerator.new()
	dice.seed = number
	var inputs: Array[SkaterInput] = []
	for s: SkaterState in sim.skaters:
		inputs.append(SkaterInput.new())
		s.pos = Vector2(20.0, 28.0)
	var a: SkaterState = sim.skaters[0]
	var b: SkaterState = sim.skaters[1]
	a.pos = Vector2(dice.randf_range(-7.0, 7.0), dice.randf_range(-6.0, 6.0))
	b.pos = a.pos + Vector2.from_angle(dice.randf_range(0.0, TAU)) * dice.randf_range(5.0, 13.0)
	b.pos = b.pos.clamp(Vector2(-11.0, -18.0), Vector2(11.0, 18.0))
	sim.skaters[2].pos = Vector2(-11.0, 25.0) if b.pos.y < 0.0 else Vector2(-11.0, -25.0)
	b.facing = dice.randf_range(-PI, PI)
	if behind:
		# He skates away and looks where he goes, as somebody with a controller does.
		b.facing = (b.pos - a.pos).angle() + dice.randf_range(-0.7, 0.7)
		b.vel = b.facing_dir() * dice.randf_range(0.0, 7.0)
	inputs[1].move = b.facing_dir() * dice.randf_range(0.0, 1.0)
	inputs[0].call_puck = true
	a.facing = (b.pos - a.pos).angle()
	inputs[0].aim = Vector3(b.pos.x, 0.0, b.pos.y)
	sim.tick(inputs)
	inputs[0].call_puck = false
	for i: int in 30:
		inputs[0].aim = Vector3(b.pos.x, 0.0, b.pos.y)
		sim.tick(inputs)
	inputs[0].saucer = saucer
	inputs[0].pass_puck = not saucer
	for i: int in 27 if behind else dice.randi_range(1, 27):
		inputs[0].aim = Vector3(b.pos.x, 0.0, b.pos.y)
		sim.tick(inputs)
	inputs[0].saucer = false
	inputs[0].pass_puck = false
	var touched: String = "past him"
	for i: int in 120:
		var ahead: Vector2 = b.pos + b.facing_dir() * 8.0
		inputs[1].aim = Vector3(ahead.x, 0.0, ahead.y) if behind else Vector3(a.pos.x, 0.0, a.pos.y)
		sim.tick(inputs)
		for e: SimEvent in sim.events:
			if e.type == SimEvent.PASS_DONE and e.other == 1:
				# It only counts if he still has it a moment later.
				for later: int in 20:
					sim.tick(inputs)
				if sim.puck.carrier != 1:
					return "lost right after the catch"
				return "caught" if touched == "past him" else "caught after " + touched
			if e.skater == 1 and e.type in [SimEvent.TOUCH, SimEvent.BODY] and touched == "past him":
				touched = "off his " + ("body" if e.type == SimEvent.BODY else "stick")
	return touched
