extends TestCase
## The sweater follows the man and never flies off him.


func _skate(cloth: Cloth, from: Vector3, vel: Vector3, frames: int, dt: float = 1.0 / 60.0) -> Vector3:
	var paint := ShaderMaterial.new()
	for i: int in frames:
		from += vel * dt
		cloth.step(paint, from, Basis.IDENTITY, dt)
	return from


func test_hangs_behind_at_speed_and_settles() -> void:
	var cloth := Cloth.new()
	var at: Vector3 = _skate(cloth, Vector3.ZERO, Vector3(0, 0, -9), 180)
	check(cloth.still_off().z > 0.02, "it does not trail: %s" % cloth.still_off())
	_skate(cloth, at, Vector3.ZERO, 1)
	at = _skate(cloth, at, Vector3.ZERO, 5)
	check(cloth.still_off().z < 0.0, "it does not swing on past him: %s" % cloth.still_off())
	_skate(cloth, at, Vector3.ZERO, 180)
	check(cloth.still_off().length() < 0.002, "it never came to rest: %s" % cloth.still_off())


func test_stays_on_him() -> void:
	var cloth := Cloth.new()
	var at := Vector3.ZERO
	for i: int in 200:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * 1.9) * 15.0
		at = _skate(cloth, at, way, 3, [1.0 / 240.0, 1.0 / 60.0, 1.0 / 15.0][i % 3])
		check(cloth.still_off().is_finite() and cloth.still_off().length() <= Cloth.FURTHEST + 0.0001, "it is off him: %s" % cloth.still_off())


func test_put_somewhere_else() -> void:
	var cloth := Cloth.new()
	_skate(cloth, Vector3.ZERO, Vector3(5, 0, 0), 60)
	_skate(cloth, Vector3(20, 0, 9), Vector3.ZERO, 1)
	check(cloth.still_off() == Vector3.ZERO, "it flew across the rink with him")
