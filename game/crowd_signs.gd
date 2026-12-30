class_name CrowdSigns
extends Node3D
## Giant dumb signs held up in the stands. For show only.

const MOST: int = 34
const WORDS: Array[String] = ["I CAN'T SEE\nEITHER", "HI MOM", "I'M ONLY HERE\nFOR THE NACHOS", "HONK IF YOU'RE\nA GOALIE", "MY WIFE THINKS\nI'M AT WORK", "REF, YOUR FLY\nIS OPEN",
	"I ATE 9\nHOT DOGS", "THIS SIGN\nCOST $4", "WRONG ARENA\nSORRY", "WHERE IS\nTHE BALL?", "FREE HUGS\n(NOT YOU)", "GOALIES ARE\nWEIRD", "I PAID\nFOR THIS", "WHICH TEAM\nIS OURS?", "FIGHT\nSOMEBODY",
	"MARRY ME\nZAMBONI GUY", "I LOST\nMY SEAT", "SHOOT THE\nPUCK, DUMMY", "DAD, COME\nHOME", "BLOCKING\nROW 12", "IS THIS\nTHE BALLET?", "JUST SIGN\nTHINGS", "SEND SNACKS", "I'M WITH\nTHE GOON", "PUCK MAGNET", "NOT A\nREAL FAN", "%s\nOR WHATEVER", "GO %s\nI GUESS", "%s\nATE MY LUNCH"]
const SIZES := Vector2(1.5, 3.4)
const HELD: float = 1.95
## Rows further up than this have no sign: nobody could read it.
const HIGHEST: float = 9.0

var _all: Array[Node3D] = []
var _homes: Array[Vector3] = []


func hand_out(seats: Array[Transform3D], chaos: float, home: TeamData, away: TeamData) -> void:
	for old: Node3D in _all:
		old.queue_free()
	_all.clear()
	_homes.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var font: Font = load(RoofView.FONT) as Font
	var stick := Materials.flat(Color(0.55, 0.38, 0.20), 0.9)
	var left: Array[String] = WORDS.duplicate()
	var low: Array[Transform3D] = seats.filter(func(at: Transform3D) -> bool: return at.origin.y < HIGHEST and at.origin.y > 1.6)
	for i: int in roundi(MOST * chaos):
		if low.is_empty():
			return
		if left.is_empty():
			left = WORDS.duplicate()
		var words: String = left.pop_at(rng.randi_range(0, left.size() - 1))
		if "%s" in words:
			words = words % (home if rng.randf() < 0.6 or words.begins_with("GO") else away).nickname.to_upper()
		var seat: Transform3D = low[rng.randi_range(0, low.size() - 1)]
		if _homes.any(func(at: Vector3) -> bool: return at.distance_to(seat.origin) < 5.0):
			continue
		var one := Node3D.new()
		add_child(one)
		one.transform = Transform3D(seat.basis.orthonormalized(), seat.origin + Vector3.UP * HELD)
		var wide: float = rng.randf_range(SIZES.x, SIZES.y)
		var high: float = wide * 0.62
		var paper: Color = [Color(0.97, 0.96, 0.92), Color(1.0, 0.92, 0.35), Color(0.98, 0.60, 0.72), Color(0.62, 0.88, 1.0), home.brand_colour][rng.randi_range(0, 4)]
		var ink: Color = Color(0.05, 0.05, 0.08) if paper.get_luminance() > 0.35 else Color.WHITE
		# Seats look along -z at the ice.
		var card: MeshInstance3D = Materials.add(one, Materials.box(Vector3(wide, high, 0.03)), Materials.flat(paper, 0.95), Vector3(0, high * 0.5, 0))
		var pole: MeshInstance3D = Materials.add(one, Materials.cylinder(0.025, 1.1, 8), stick, Vector3(0, -0.45, 0.03))
		var print := Label3D.new()
		print.text = words
		print.font = font
		print.font_size = 96
		print.outline_size = 0
		print.modulate = ink
		print.line_spacing = -18
		var longest: int = 1
		for line: String in words.split("\n"):
			longest = maxi(longest, line.length())
		print.pixel_size = minf(wide * 0.92 / (longest * 44.0), high * 0.86 / (words.get_slice_count("\n") * 92.0))
		print.position = Vector3(0, high * 0.5, -0.02)
		print.rotation.y = PI
		one.add_child(print)
		for piece: GeometryInstance3D in [card, pole, print]:
			piece.layers = ArenaView.STANDS_LAYER
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_all.append(one)
		_homes.append(one.position)


## Up and down, and more when it is loud.
func wave(clock: float, noise: float) -> void:
	for i: int in _all.size():
		var mine: float = clock * (1.6 + (i % 5) * 0.3) + i * 1.7
		_all[i].position = _homes[i] + Vector3.UP * (0.06 + 0.35 * clampf(noise, 0.0, 1.0)) * sin(mine * (1.0 + clampf(noise, 0.0, 1.0)))
		_all[i].rotation.z = 0.07 * sin(mine * 0.8)
