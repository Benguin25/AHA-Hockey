class_name RoofView
extends Node3D
## What hangs over the ice: the scoreboard, the lamps and the roof beams. The
## play camera never sees it. The intro, goal and menu shots do.

const BOARD_BOTTOM: float = 12.0
const BOARD_SIZE := Vector3(7.4, 4.2, 7.4)
const ROOF: float = 25.5
const LAMPS_AT: float = 21.0
const FACE := Vector2i(1024, 580)
## The banners: how many in a row on each side, how big, and where they hang.
const BANNERS: int = 7
const BANNER := Vector2(2.6, 5.2)
const BANNERS_FROM_MIDDLE: float = 13.5
const FONT := "res://assets/fonts/BarlowCondensed-ExtraBold.ttf"
const NUMBERS := "res://assets/fonts/SairaCondensed-ExtraBold.ttf"

var _page: SubViewport
var _scores: Array[Label] = []
var _clock: Label
var _period: Label
var _shown: String = ""
var _board: Node3D


## Teams in the order of the sim, so the scores end up under the right one.
func build(rink: RinkSpec, teams: Array[TeamData], home: TeamData) -> void:
	_build_face(teams)
	_board = Node3D.new()
	_board.position.y = BOARD_BOTTOM + BOARD_SIZE.y * 0.5
	add_child(_board)
	var shell: StandardMaterial3D = Materials.flat(Color(0.03, 0.032, 0.04), 0.5)
	Materials.add(_board, Materials.box(BOARD_SIZE), shell)
	Materials.add(_board, Materials.box(Vector3(BOARD_SIZE.x + 0.5, 0.35, BOARD_SIZE.z + 0.5)), shell, Vector3(0, BOARD_SIZE.y * 0.5, 0))
	Materials.add(_board, Materials.cylinder(3.3, 1.0, 40), shell, Vector3(0, -BOARD_SIZE.y * 0.5 - 0.5, 0))
	var screen := StandardMaterial3D.new()
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen.albedo_texture = _page.get_texture()
	screen.albedo_color = Color(1.25, 1.25, 1.25)
	var glow: StandardMaterial3D = Materials.flat(home.accent_colour)
	glow.emission_enabled = true
	glow.emission = home.accent_colour
	glow.emission_energy_multiplier = 1.6
	Materials.add(_board, Materials.cylinder(3.34, 0.12, 40), glow, Vector3(0, -BOARD_SIZE.y * 0.5 - 0.9, 0))
	for i: int in 4:
		var face := QuadMesh.new()
		face.size = Vector2(BOARD_SIZE.x - 0.4, BOARD_SIZE.y - 0.35)
		var node: MeshInstance3D = Materials.add(_board, face, screen)
		node.rotation.y = i * PI * 0.5
		node.position = node.basis.z * (BOARD_SIZE.z * 0.5 + 0.02)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var wire: MeshInstance3D = Materials.add(self, Materials.cylinder(0.04, 1.0, 6), shell)
		Materials.span(wire, Vector3(corner.x * 3.2, BOARD_BOTTOM + BOARD_SIZE.y, corner.y * 3.2), Vector3(corner.x * 2.2, ROOF, corner.y * 2.2))
	_build_roof(rink)
	_build_banners(rink, home)
	for node: Node in find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_roof(rink: RinkSpec) -> void:
	var steel: StandardMaterial3D = Materials.flat(Color(0.05, 0.055, 0.065), 0.7)
	var lid: StandardMaterial3D = Materials.flat(Color(0.012, 0.013, 0.017), 1.0)
	Materials.add(self, Materials.box(Vector3(90, 0.3, 125)), lid, Vector3(0, ROOF + 2.2, 0))
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = Color(5.0, 4.9, 4.7)
	var reach: float = rink.half_length() + 18.0
	var z: float = -reach
	while z <= reach:
		for y: float in [ROOF, ROOF + 1.8]:
			Materials.add(self, Materials.box(Vector3(80, 0.16, 0.16)), steel, Vector3(0, y, z))
		for i: int in 20:
			var x: float = -38.0 + i * 4.0
			var strut: MeshInstance3D = Materials.add(self, Materials.cylinder(0.05, 1.0, 5), steel)
			Materials.span(strut, Vector3(x, ROOF, z), Vector3(x + 2.0, ROOF + 1.8, z))
		z += 13.0
	# The same banks of lamps the ice mirrors.
	for row: int in range(-2, 2):
		var x: float = (row + 0.5) * 9.5
		Materials.add(self, Materials.box(Vector3(0.2, 0.2, reach * 2.0)), steel, Vector3(x, LAMPS_AT + 1.1, 0))
		for bank: int in range(-3, 3):
			var at := Vector3(x, LAMPS_AT, (bank + 0.5) * 13.0)
			for k: int in 3:
				Materials.add(self, Materials.box(Vector3(0.6, 0.12, 2.1)), lit, at + Vector3((k - 1) * 1.25, 0, 0))
				Materials.add(self, Materials.box(Vector3(0.75, 0.4, 2.3)), steel, at + Vector3((k - 1) * 1.25, 0.28, 0))


## The outline of a banner, across and down from its top left corner, 0 to 1.
static func _cut(shape: RinkLook.Banner) -> PackedVector2Array:
	match shape:
		RinkLook.Banner.POINTED:
			return PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.68), Vector2(0.5, 1), Vector2(0, 0.68)])
		RinkLook.Banner.SWALLOWTAIL:
			return PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0.5, 0.78), Vector2(0, 1)])
		RinkLook.Banner.SHIELD:
			return PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.55), Vector2(0.88, 0.76), Vector2(0.5, 1), Vector2(0.12, 0.76), Vector2(0, 0.55)])
		RinkLook.Banner.ROUND:
			var round_foot := PackedVector2Array([Vector2(0, 0), Vector2(1, 0)])
			for i: int in 9:
				var turn: float = PI * i / 8.0
				round_foot.append(Vector2(0.5 + 0.5 * cos(turn), 0.74 + 0.26 * sin(turn)))
			return round_foot
	return PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])


## Two rows of the home team's cloth under the roof, all in one mesh.
func _build_banners(rink: RinkSpec, home: TeamData) -> void:
	var look: RinkLook = home.rink
	var outline: PackedVector2Array = _cut(look.banner)
	var parts: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for i: int in BANNERS:
			var z: float = (i - (BANNERS - 1) * 0.5) * rink.length / BANNERS
			tool.set_color(Color((i + (1 if side > 0.0 else 0)) * 0.125, 0, 0))
			for at: int in parts:
				tool.set_uv(outline[at])
				tool.set_normal(Vector3(0, 0, 1))
				tool.add_vertex(Vector3(side * BANNERS_FROM_MIDDLE + (outline[at].x - 0.5) * BANNER.x, ROOF - 0.2 - outline[at].y * BANNER.y, z))
	var cloth := ShaderMaterial.new()
	cloth.shader = load("res://game/shaders/banner.gdshader") as Shader
	cloth.set_shader_parameter("one", look.banner_one)
	cloth.set_shader_parameter("two", look.banner_two)
	cloth.set_shader_parameter("pattern", look.pattern)
	cloth.set_shader_parameter("crest", home.crest)
	cloth.set_shader_parameter("tall", BANNER.y / BANNER.x)
	Materials.add(self, tool.commit(), cloth)


func _build_face(teams: Array[TeamData]) -> void:
	_page = SubViewport.new()
	_page.size = FACE
	_page.disable_3d = true
	_page.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_page)
	var back := ColorRect.new()
	back.color = Color(0.008, 0.012, 0.024)
	back.size = FACE
	_page.add_child(back)
	for i: int in 2:
		var kit: TeamData = teams[i]
		var x: float = 0.0 if i == 0 else FACE.x * 0.66
		var wide: float = FACE.x * 0.34
		var plate := ColorRect.new()
		plate.color = kit.brand_colour
		plate.position = Vector2(x, 0)
		plate.size = Vector2(wide, 118)
		_page.add_child(plate)
		_text(kit.nickname.to_upper(), FONT, 74, Rect2(x, 4, wide, 108))
		var badge := TextureRect.new()
		badge.texture = kit.crest
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.position = Vector2(x + wide * 0.5 - 80, 128)
		badge.size = Vector2(160, 160)
		_page.add_child(badge)
		_scores.append(_text("0", NUMBERS, 270, Rect2(x, 268, wide, 300)))
	_period = _text("1ST", FONT, 82, Rect2(FACE.x * 0.34, 70, FACE.x * 0.32, 110), Color(0.55, 0.75, 1.0))
	_clock = _text("20:00", NUMBERS, 150, Rect2(FACE.x * 0.34, 190, FACE.x * 0.32, 190), Color(1.0, 0.85, 0.45))


func _text(words: String, font: String, size: int, box: Rect2, colour := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = words
	label.position = box.position - Vector2(0, size * 0.085 if font == NUMBERS else 0.0)
	label.size = box.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", load(font) as Font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	_page.add_child(label)
	return label


## Redraws the screens only when something on them has changed.
func show_score(sim: MatchSim, clock: String, period: String) -> void:
	var now: String = "%d %d %s %s" % [sim.score[0], sim.score[1], clock, period]
	if now == _shown:
		return
	_shown = now
	for i: int in 2:
		_scores[i].text = str(sim.score[i])
	_clock.text = clock
	_period.text = period
	_page.render_target_update_mode = SubViewport.UPDATE_ONCE


## The play camera flies through where the scoreboard hangs, so it is only
## there for the other shots.
func show_board(on: bool) -> void:
	_board.visible = on
