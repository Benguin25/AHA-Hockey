extends Node3D
## Every pose of a fan with joints, from the front and the side, into screenshots/fans.png.


func _ready() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/shaders/fan.gdshader") as Shader
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.35, 0.38, 0.42)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.45
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, PI + 0.5, 0)
	sun.light_energy = 1.4
	add_child(sun)
	for row: int in 2:
		for pose: int in 7:
			var fan := MovingFan.new()
			add_child(fan)
			fan.build(["Man", "Woman", "Big"][pose % 3], Color(0.6 + pose * 0.05, 0.2 + pose * 0.1, 0.3 + pose * 0.02, 0.1 + pose * 0.1), paint, Transform3D(Basis(Vector3.UP, -1.2 if row else 0.0), Vector3(3.6 - pose * 1.2, 1.9 - row * 1.9, 0)))
			fan.plan = [[-9.0, pose], [-8.0, pose]]
			fan.watches = Vector3(fan.position.x, fan.position.y + 1.4, -6)
			for i: int in 60:
				fan.move(1.0, 0.03)
	var eye := Camera3D.new()
	add_child(eye)
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 4.2
	eye.look_at_from_position(Vector3(0, 1.95, -6), Vector3(0, 1.8, 0))
	eye.make_current()
	for i: int in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://screenshots/fans.png")
	get_tree().quit()
