class_name Mascot
extends OfficialView
## A man in a team's jersey with a huge furry head on.

const SIZE: float = 0.33

var _big_head: Node3D


func build_mascot(kit: TeamData, which: int) -> void:
	build_bare(kit, which, which)
	_big_head = Node3D.new()
	_big_head.top_level = true
	add_child(_big_head)
	var fur := Materials.flat(kit.brand_colour.lerp(Color.WHITE, 0.12), 1.0)
	var pale := Materials.flat(kit.trim_colour.lerp(Color.WHITE, 0.55), 1.0)
	var black := Materials.flat(Color(0.02, 0.02, 0.025), 0.15)
	var white := Materials.flat(Color(0.97, 0.97, 0.95), 0.4)
	var skull: MeshInstance3D = Materials.add(_big_head, Materials.sphere(SIZE), fur, Vector3(0, 0.20, 0))
	skull.scale = Vector3(1.08, 0.98, 1.0)
	var snout: MeshInstance3D = Materials.add(_big_head, Materials.sphere(0.17), pale, Vector3(0, 0.10, -0.27))
	snout.scale = Vector3(1.15, 0.78, 0.9)
	Materials.add(_big_head, Materials.sphere(0.055), black, Vector3(0, 0.17, -0.42))
	# A grin.
	var grin: MeshInstance3D = Materials.add(_big_head, Materials.sphere(0.10), Materials.flat(Color(0.35, 0.03, 0.05), 0.5), Vector3(0, 0.035, -0.35))
	grin.scale = Vector3(1.2, 0.5, 0.75)
	var teeth: MeshInstance3D = Materials.add(_big_head, Materials.box(Vector3(0.12, 0.035, 0.03)), white, Vector3(0, 0.062, -0.415))
	teeth.scale = Vector3.ONE
	for side: float in [-1.0, 1.0]:
		Materials.add(_big_head, Materials.sphere(0.085), white, Vector3(side * 0.13, 0.30, -0.25))
		Materials.add(_big_head, Materials.sphere(0.042), black, Vector3(side * 0.12, 0.30, -0.318))
		var brow: MeshInstance3D = Materials.add(_big_head, Materials.capsule(0.022, 0.17), black, Vector3(side * 0.13, 0.405, -0.275))
		brow.rotation = Vector3(0, 0, PI * 0.5 + side * (0.35 if which == 0 else -0.15))
		if which == 0:
			# Round ears.
			var ear: MeshInstance3D = Materials.add(_big_head, Materials.sphere(0.12), fur, Vector3(side * 0.27, 0.45, 0.02))
			ear.scale = Vector3(1, 1, 0.5)
			var inner: MeshInstance3D = Materials.add(_big_head, Materials.sphere(0.075), pale, Vector3(side * 0.27, 0.45, -0.035))
			inner.scale = Vector3(1, 1, 0.5)
		else:
			# Horns.
			var horn := CylinderMesh.new()
			horn.top_radius = 0.005
			horn.bottom_radius = 0.065
			horn.height = 0.26
			var point: MeshInstance3D = Materials.add(_big_head, horn, white, Vector3(side * 0.22, 0.54, 0.0))
			point.rotation.z = -side * 0.45


## After he is posed.
func wear_head() -> void:
	var head: Transform3D = head_place()
	_big_head.global_transform = Transform3D(head.basis.orthonormalized(), head.origin)
	_big_head.visible = visible
