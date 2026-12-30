extends SceneTree
## How much there is to call in a game: godot --headless --path . -s res://tools/ref_games.gd -- skate|ask match|five games first_seed

const Tests := preload("res://tests/test_whistle.gd")


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var style: Whistle.Style = Whistle.Style.ASK if args[0] == "ask" else Whistle.Style.SKATE
	var kinds: Dictionary[String, int] = {}
	var count: int = int(args[2])
	var goals: int = 0
	var downs: int = 0
	var asked: int = 0
	var real: int = 0
	for i: int in count:
		var sim: MatchSim = Tests.game(style, true, int(args[3]) + i, args[1])
		while sim.phase != MatchSim.Phase.OVER:
			var input := RefInput.new()
			if sim.whistle.body != null:
				# He stays near the play, like somebody who watches it.
				var way: Vector2 = sim.puck.flat_pos() + Vector2(5.0, 3.0) - sim.whistle.body.pos
				input.skate.move = (way * 0.3).limit_length(1.0)
			sim.tick(Tests.nobody(sim), input)
			for e: SimEvent in sim.events:
				if e.type == SimEvent.REF_MISSED:
					kinds[e.detail] = kinds.get(e.detail, 0) + 1
				downs += int(e.type == SimEvent.REF_DOWN)
				if e.type == SimEvent.REF_ASK:
					asked += 1
					real += int(sim.whistle.about.real)
		goals += sim.score[0] + sim.score[1]
	print("%s %s: per game %.1f goals, knocked over %.1f, asked %.1f of which real %.1f, to call: %s" % [args[0], args[1], goals / float(count), downs / float(count), asked / float(count), real / float(count),
		", ".join(kinds.keys().map(func(k: String) -> String: return "%s %.1f" % [k, kinds[k] / float(count)]))])
	quit()
