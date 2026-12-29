class_name SkaterMoves
extends RefCounted
## Every authored move, as keys on parts of a SkaterPose: [seconds, value].
## Parts a move does not mention carry on skating underneath it. All of them
## are for a right-handed shot, blade on his right.


class Move:
	extends RefCounted
	var length: float
	var fade_in: float
	var fade_out: float
	## How much the move turns towards what it is aimed at.
	var aimed: float
	var parts: Dictionary[StringName, Array]

	func _init(p_length: float, p_in: float, p_out: float, p_aimed: float, p_parts: Dictionary[StringName, Array]) -> void:
		length = p_length
		fade_in = p_in
		fade_out = p_out
		aimed = p_aimed
		parts = p_parts

	func weight(time: float) -> float:
		if time < 0.0 or time >= length:
			return 0.0
		var rise: float = smoothstep(0.0, fade_in, time) if fade_in > 0.0 else 1.0
		return rise * (1.0 - smoothstep(length - fade_out, length, time))

	## Lays the move over a pose. Aim is an angle, right is positive.
	func lay_over(pose: SkaterPose, time: float, strength: float, aim: float = 0.0) -> void:
		var w: float = weight(time) * strength
		if w <= 0.0:
			return
		for part: StringName in parts:
			var value: Variant = at(parts[part], time)
			if part == &"tip":
				value = (value as Vector3).rotated(Vector3.UP, -aim * aimed)
			elif part == &"chest":
				value = (value as Vector3) + Vector3(0, -aim * aimed * 0.6, 0)
			pose.pull(part, value, w)

	static func at(keys: Array, time: float) -> Variant:
		var i: int = 0
		while i < keys.size() - 1 and time >= float(keys[i + 1][0]):
			i += 1
		if i >= keys.size() - 1 or time <= float(keys[0][0]):
			return keys[mini(i, keys.size() - 1)][1]
		var from: float = keys[i][0]
		var span: float = float(keys[i + 1][0]) - from
		var w: float = (time - from) / span
		var a: Variant = keys[i][1]
		var b: Variant = keys[i + 1][1]
		var before: Array = keys[maxi(i - 1, 0)]
		var after: Array = keys[mini(i + 2, keys.size() - 1)]
		var t0: float = float(before[0]) - from
		var t3: float = float(after[0]) - from
		if i == 0:
			t0 = -span
		if i + 2 >= keys.size():
			t3 = span * 2.0
		if a is Vector3:
			return (a as Vector3).cubic_interpolate_in_time(b as Vector3, before[1] as Vector3, after[1] as Vector3, w, span, t0, t3)
		return cubic_interpolate_in_time(float(a), float(b), float(before[1]), float(after[1]), w, span, t0, t3)


## How high he is off the ice on his way over the boards, by how far he is behind them.
static func at_height(past: float) -> float:
	const WAY: Array[Vector2] = [Vector2(0.50, 0.20), Vector2(0.34, 0.24), Vector2(0.18, 0.56), Vector2(0.02, 0.70), Vector2(-0.10, 0.62), Vector2(-0.22, 0.32), Vector2(-0.34, 0.0)]
	if past >= WAY[0].x:
		return WAY[0].y
	for i: int in WAY.size() - 1:
		if past > WAY[i + 1].x:
			var before: float = WAY[maxi(i - 1, 0)].y
			var after: float = WAY[mini(i + 2, WAY.size() - 1)].y
			return maxf(cubic_interpolate(WAY[i].y, WAY[i + 1].y, before, after, inverse_lerp(WAY[i].x, WAY[i + 1].x, past)), 0.0)
	return 0.0


static var _made: Dictionary[StringName, Move] = {}


static func get_move(title: StringName) -> Move:
	if _made.is_empty():
		_make()
	return _made[title]


static func _make() -> void:
	# The puck is already gone on the first key, so everything starts at contact.
	_made[&"wrist"] = Move.new(0.62, 0.05, 0.26, 0.9, {
		&"tip": [[0.0, Vector3(0.38, 0.0, -0.95)], [0.07, Vector3(0.12, 0.04, -1.38)], [0.16, Vector3(-0.22, 0.52, -1.42)],
			[0.30, Vector3(-0.38, 0.78, -1.22)], [0.62, Vector3(-0.1, 0.5, -1.1)]],
		&"grip": [[0.0, Vector3(-0.20, -0.16, -0.40)], [0.10, Vector3(-0.30, -0.14, -0.22)], [0.30, Vector3(-0.30, -0.10, -0.24)]],
		&"chest": [[0.0, Vector3(0.75, -0.40, 0.0)], [0.12, Vector3(0.60, 0.38, 0.05)], [0.30, Vector3(0.50, 0.48, 0.05)], [0.62, Vector3(0.6, 0.1, 0)]],
		&"pelvis": [[0.0, Vector3(0.35, -0.30, 0.0)], [0.14, Vector3(0.30, 0.25, 0.05)], [0.62, Vector3(0.35, 0.1, 0)]],
		&"hip": [[0.0, Vector3(0.05, 0.82, 0.14)], [0.14, Vector3(-0.06, 0.84, -0.06)], [0.36, Vector3(-0.05, 0.88, -0.03)], [0.62, Vector3(0, 0.88, 0.1)]],
		&"foot_l": [[0.0, Vector3(-0.16, 0, -0.16)], [0.62, Vector3(-0.14, 0, -0.12)]],
		&"foot_r": [[0.0, Vector3(0.22, 0, 0.16)], [0.12, Vector3(0.28, 0.05, 0.36)], [0.26, Vector3(0.30, 0.24, 0.50)], [0.44, Vector3(0.22, 0.08, 0.2)], [0.62, Vector3(0.17, 0, 0.0)]],
		&"skate_r": [[0.0, Vector3(0, -0.5, 0)], [0.24, Vector3(0.9, -0.5, 0)], [0.5, Vector3(0.1, -0.2, 0)]],
	})
	_made[&"slap"] = Move.new(0.85, 0.04, 0.32, 0.9, {
		&"tip": [[0.0, Vector3(0.46, 0.03, -0.85)], [0.05, Vector3(0.05, 0.05, -1.42)], [0.12, Vector3(-0.55, 0.75, -1.15)],
			[0.24, Vector3(-0.92, 1.45, -0.45)], [0.42, Vector3(-0.90, 1.50, -0.25)], [0.85, Vector3(-0.1, 0.4, -1.1)]],
		&"grip": [[0.0, Vector3(-0.18, -0.20, -0.40)], [0.12, Vector3(-0.28, -0.05, -0.30)], [0.26, Vector3(-0.22, 0.05, -0.32)], [0.85, Vector3(-0.18, -0.2, -0.3)]],
		&"chest": [[0.0, Vector3(0.80, -0.55, -0.05)], [0.12, Vector3(0.72, 0.65, 0.08)], [0.28, Vector3(0.50, 1.0, 0.1)], [0.46, Vector3(0.45, 0.95, 0.08)], [0.85, Vector3(0.6, 0.1, 0)]],
		&"pelvis": [[0.0, Vector3(0.35, -0.45, 0)], [0.16, Vector3(0.30, 0.45, 0.05)], [0.45, Vector3(0.28, 0.5, 0.05)], [0.85, Vector3(0.35, 0.05, 0)]],
		&"hip": [[0.0, Vector3(0.03, 0.78, 0.10)], [0.16, Vector3(-0.10, 0.80, -0.14)], [0.45, Vector3(-0.09, 0.87, -0.10)], [0.85, Vector3(0, 0.88, 0.1)]],
		&"foot_l": [[0.0, Vector3(-0.18, 0, -0.24)], [0.85, Vector3(-0.14, 0, -0.1)]],
		&"skate_l": [[0.0, Vector3(0, 0.15, 0)]],
		&"foot_r": [[0.0, Vector3(0.24, 0, 0.18)], [0.14, Vector3(0.36, 0.10, 0.42)], [0.30, Vector3(0.44, 0.34, 0.52)], [0.52, Vector3(0.30, 0.14, 0.26)], [0.72, Vector3(0.17, 0, 0.05)], [0.85, Vector3(0.17, 0, 0.0)]],
		&"skate_r": [[0.0, Vector3(0, -0.6, 0)], [0.28, Vector3(1.1, -0.6, 0)], [0.66, Vector3(0.0, -0.15, 0)]],
	})
	_made[&"pass"] = Move.new(0.42, 0.06, 0.20, 1.0, {
		&"tip": [[0.0, Vector3(0.38, 0.0, -0.95)], [0.09, Vector3(0.02, 0.02, -1.36)], [0.20, Vector3(-0.18, 0.20, -1.34)], [0.42, Vector3(0.1, 0.08, -1.2)]],
		&"grip": [[0.0, Vector3(-0.20, -0.18, -0.38)], [0.12, Vector3(-0.26, -0.18, -0.22)], [0.42, Vector3(-0.2, -0.2, -0.28)]],
		&"chest": [[0.0, Vector3(0.75, -0.22, 0)], [0.14, Vector3(0.70, 0.28, 0)], [0.42, Vector3(0.7, 0.05, 0)]],
	})
	_made[&"saucer"] = Move.new(0.46, 0.06, 0.22, 1.0, {
		&"tip": [[0.0, Vector3(0.36, 0.0, -0.92)], [0.08, Vector3(0.10, 0.06, -1.30)], [0.18, Vector3(-0.02, 0.48, -1.38)], [0.46, Vector3(0.1, 0.2, -1.2)]],
		&"chest": [[0.0, Vector3(0.85, -0.2, 0)], [0.16, Vector3(0.55, 0.2, 0)], [0.46, Vector3(0.7, 0.05, 0)]],
	})
	# Gives with the puck as it lands on the blade.
	_made[&"receive"] = Move.new(0.30, 0.04, 0.16, 0.0, {
		&"grip": [[0.0, Vector3(-0.18, -0.20, -0.36)], [0.10, Vector3(-0.22, -0.22, -0.14)], [0.30, Vector3(-0.18, -0.2, -0.3)]],
		&"chest": [[0.0, Vector3(0.80, 0.0, 0)], [0.10, Vector3(0.92, -0.18, 0)], [0.30, Vector3(0.75, 0, 0)]],
	})
	# Two quick taps on the ice: here, give it to me.
	_made[&"tap"] = Move.new(0.56, 0.04, 0.16, 0.0, {
		&"tip": [[0.0, Vector3(0.32, 0.02, -1.15)], [0.09, Vector3(0.28, 0.34, -1.16)], [0.18, Vector3(0.30, 0.0, -1.18)], [0.29, Vector3(0.28, 0.32, -1.16)], [0.39, Vector3(0.30, 0.0, -1.18)], [0.56, Vector3(0.32, 0.0, -1.12)]],
		&"chest": [[0.0, Vector3(0.70, 0, 0)], [0.18, Vector3(0.82, 0.06, 0)], [0.56, Vector3(0.72, 0, 0)]],
		&"head": [[0.0, Vector3(-0.08, 0, 0)], [0.56, Vector3(0, 0, 0)]],
	})
	# Down on a bent knee with the hands at the ice, and up again with the stick.
	_made[&"pick_up"] = Move.new(0.62, 0.05, 0.22, 0.0, {
		&"hip": [[0.0, Vector3(0, 0.74, 0.12)], [0.14, Vector3(0, 0.50, 0.16)], [0.26, Vector3(0, 0.52, 0.16)], [0.46, Vector3(0, 0.76, 0.12)], [0.62, Vector3(0, 0.86, 0.12)]],
		&"pelvis": [[0.0, Vector3(0.45, 0, 0)], [0.16, Vector3(0.75, 0, 0)], [0.62, Vector3(0.35, 0, 0)]],
		&"chest": [[0.0, Vector3(0.90, 0, 0)], [0.16, Vector3(1.35, -0.12, 0)], [0.28, Vector3(1.25, -0.08, 0)], [0.62, Vector3(0.70, 0, 0)]],
		&"head": [[0.0, Vector3(0.2, 0, 0)], [0.16, Vector3(0.15, -0.1, 0)], [0.45, Vector3(0, 0, 0)]],
		&"foot_l": [[0.0, Vector3(-0.20, 0, -0.14)], [0.62, Vector3(-0.18, 0, -0.08)]],
		&"foot_r": [[0.0, Vector3(0.20, 0, 0.16)], [0.62, Vector3(0.18, 0, 0.04)]],
		&"grip": [[0.0, Vector3(-0.10, -0.40, -0.34)], [0.16, Vector3(-0.08, -0.52, -0.30)], [0.34, Vector3(-0.14, -0.34, -0.34)], [0.62, Vector3(-0.18, -0.2, -0.3)]],
		&"tip": [[0.0, Vector3(0.45, 0.0, -1.15)], [0.30, Vector3(0.42, 0.0, -1.18)], [0.62, Vector3(0.35, 0.0, -1.10)]],
	})
	_made[&"lift"] = Move.new(0.42, 0.05, 0.18, 0.0, {
		&"tip": [[0.0, Vector3(0.30, 0.05, -1.2)], [0.12, Vector3(0.12, 0.75, -1.25)], [0.24, Vector3(0.05, 0.85, -1.15)], [0.42, Vector3(0.3, 0.1, -1.1)]],
		&"chest": [[0.0, Vector3(0.90, 0.1, 0)], [0.14, Vector3(0.45, 0.25, 0)], [0.42, Vector3(0.7, 0, 0)]],
	})
	# Drives up and through the other man, steps past him, and only then is he skating again.
	_made[&"hit"] = Move.new(0.95, 0.04, 0.40, 0.7, {
		&"chest": [[0.0, Vector3(0.95, 0.75, 0.15)], [0.09, Vector3(0.42, 0.40, 0.06)], [0.24, Vector3(0.30, -0.35, -0.10)], [0.46, Vector3(0.55, -0.28, -0.06)], [0.95, Vector3(0.7, 0, 0)]],
		&"pelvis": [[0.0, Vector3(0.40, 0.45, 0.0)], [0.12, Vector3(0.18, 0.15, 0.0)], [0.30, Vector3(0.15, -0.25, 0.0)], [0.95, Vector3(0.35, 0, 0)]],
		&"head": [[0.0, Vector3(0.10, 0.0, 0.0)], [0.10, Vector3(-0.12, 0.0, 0.0)], [0.40, Vector3(0, 0, 0)]],
		&"hip": [[0.0, Vector3(0.05, 0.72, -0.04)], [0.10, Vector3(0.02, 0.96, -0.20)], [0.28, Vector3(-0.02, 0.93, -0.16)], [0.55, Vector3(0, 0.80, 0.02)], [0.95, Vector3(0, 0.86, 0.12)]],
		&"tip": [[0.0, Vector3(-0.35, 0.55, -0.95)], [0.10, Vector3(-0.60, 0.95, -0.95)], [0.26, Vector3(-0.42, 0.98, -1.05)], [0.52, Vector3(0.0, 0.42, -1.15)], [0.95, Vector3(0.3, 0.05, -1.1)]],
		&"grip": [[0.0, Vector3(-0.02, -0.12, -0.32)], [0.10, Vector3(0.10, -0.02, -0.52)], [0.28, Vector3(0.0, 0.0, -0.46)], [0.55, Vector3(-0.12, -0.14, -0.36)], [0.95, Vector3(-0.18, -0.2, -0.3)]],
		&"foot_l": [[0.0, Vector3(-0.20, 0, 0.10)], [0.12, Vector3(-0.22, 0.03, 0.16)], [0.26, Vector3(-0.22, 0.12, -0.10)], [0.42, Vector3(-0.24, 0, -0.28)], [0.95, Vector3(-0.18, 0, 0.0)]],
		&"foot_r": [[0.0, Vector3(0.24, 0, 0.20)], [0.26, Vector3(0.26, 0, 0.36)], [0.44, Vector3(0.26, 0.06, 0.30)], [0.62, Vector3(0.22, 0, 0.12)], [0.95, Vector3(0.18, 0, 0.0)]],
		&"hands_apart": [[0.0, 0.5], [0.95, 0.45]],
	})
	# Both hands, stick across his back, and shove.
	_made[&"cross"] = Move.new(0.62, 0.05, 0.28, 0.8, {
		&"chest": [[0.0, Vector3(0.45, -0.1, 0)], [0.10, Vector3(0.72, 0.0, 0)], [0.28, Vector3(0.65, 0.0, 0)], [0.62, Vector3(0.7, 0, 0)]],
		&"hip": [[0.0, Vector3(0, 0.84, 0.08)], [0.10, Vector3(0, 0.92, -0.14)], [0.30, Vector3(0, 0.88, 0.0)], [0.62, Vector3(0, 0.86, 0.12)]],
		&"tip": [[0.0, Vector3(0.88, 1.05, -0.42)], [0.10, Vector3(0.84, 1.25, -0.92)], [0.30, Vector3(0.84, 1.15, -0.86)], [0.62, Vector3(0.4, 0.1, -1.1)]],
		&"grip": [[0.0, Vector3(-0.34, -0.22, -0.26)], [0.10, Vector3(-0.36, -0.10, -0.50)], [0.30, Vector3(-0.36, -0.14, -0.46)], [0.62, Vector3(-0.18, -0.2, -0.3)]],
		&"hands_apart": [[0.0, 0.66], [0.62, 0.5]],
	})
	# Up and down on his hands.
	_made[&"slash"] = Move.new(0.48, 0.04, 0.20, 0.0, {
		&"tip": [[0.0, Vector3(0.50, 0.9, -0.95)], [0.07, Vector3(0.45, 1.25, -0.95)], [0.16, Vector3(0.10, 0.45, -1.40)], [0.26, Vector3(0.02, 0.35, -1.35)], [0.48, Vector3(0.3, 0.0, -1.1)]],
		&"chest": [[0.0, Vector3(0.6, -0.25, 0)], [0.16, Vector3(0.95, 0.20, 0)], [0.48, Vector3(0.7, 0, 0)]],
	})
	_made[&"stagger"] = Move.new(0.70, 0.07, 0.30, 0.0, {
		&"chest": [[0.0, Vector3(0.5, 0, 0)], [0.10, Vector3(-0.15, 0.55, 0.35)], [0.28, Vector3(0.95, 0.25, -0.15)], [0.48, Vector3(0.80, -0.1, 0.05)], [0.70, Vector3(0.7, 0, 0)]],
		&"pelvis": [[0.0, Vector3(0.2, 0, 0)], [0.12, Vector3(-0.1, 0.3, 0.15)], [0.30, Vector3(0.5, 0.1, -0.1)], [0.70, Vector3(0.35, 0, 0)]],
		&"head": [[0.0, Vector3(0, 0, 0)], [0.07, Vector3(-0.35, -0.5, 0.3)], [0.22, Vector3(0.4, 0.1, -0.1)], [0.5, Vector3(0, 0, 0)]],
		&"hip": [[0.0, Vector3(0, 0.9, 0.1)], [0.12, Vector3(0.10, 0.90, 0.16)], [0.30, Vector3(-0.05, 0.72, 0.16)], [0.70, Vector3(0, 0.86, 0.12)]],
		&"foot_l": [[0.0, Vector3(-0.2, 0, 0)], [0.14, Vector3(-0.38, 0.18, 0.12)], [0.28, Vector3(-0.42, 0, 0.10)], [0.70, Vector3(-0.2, 0, 0)]],
		&"foot_r": [[0.0, Vector3(0.2, 0, 0)], [0.26, Vector3(0.24, 0, -0.10)], [0.42, Vector3(0.30, 0.10, 0.10)], [0.56, Vector3(0.24, 0, 0.12)], [0.70, Vector3(0.2, 0, 0)]],
		&"tip": [[0.0, Vector3(0.4, 0, -1.0)], [0.12, Vector3(0.05, 1.0, -1.15)], [0.32, Vector3(0.30, 0.35, -1.20)], [0.70, Vector3(0.35, 0, -1.1)]],
		&"free": [[0.0, 0.0], [0.10, 1.0], [0.40, 1.0], [0.62, 0.0]],
		&"palm": [[0.0, Vector3(0.4, -0.2, -0.2)], [0.12, Vector3(0.58, 0.18, -0.05)], [0.34, Vector3(0.50, -0.15, -0.25)], [0.70, Vector3(0.35, -0.3, -0.2)]],
	})
	# Both falls last as long as the sim keeps him down (down_time, 1.5 s), and
	# he is on his skates again as he gets control back.
	_made[&"fall_back"] = Move.new(1.72, 0.05, 0.22, 0.0, {
		&"hip": [[0.0, Vector3(0, 0.9, 0.1)], [0.10, Vector3(0, 0.84, 0.18)], [0.28, Vector3(0, 0.20, 0.34)], [0.36, Vector3(0, 0.25, 0.36)], [0.46, Vector3(0, 0.19, 0.36)],
			[0.80, Vector3(0, 0.19, 0.34)], [1.02, Vector3(-0.05, 0.24, 0.26)], [1.22, Vector3(-0.06, 0.50, 0.14)], [1.42, Vector3(0, 0.74, 0.12)], [1.72, Vector3(0, 0.86, 0.12)]],
		&"pelvis": [[0.0, Vector3(0.2, 0, 0)], [0.12, Vector3(-0.35, 0, 0)], [0.30, Vector3(-1.30, 0.1, 0.05)], [0.46, Vector3(-1.38, 0.12, 0)], [0.80, Vector3(-1.32, 0.12, 0)],
			[1.02, Vector3(-0.55, 0.2, 0.1)], [1.22, Vector3(0.25, 0.1, 0)], [1.72, Vector3(0.35, 0, 0)]],
		&"chest": [[0.0, Vector3(0.5, 0, 0)], [0.09, Vector3(0.1, 0.3, 0)], [0.30, Vector3(-1.05, 0.25, 0.1)], [0.42, Vector3(-1.45, 0.25, 0)], [0.80, Vector3(-1.36, 0.15, 0)],
			[1.00, Vector3(-0.1, 0.35, 0.1)], [1.22, Vector3(0.85, 0.1, 0)], [1.44, Vector3(0.9, 0, 0)], [1.72, Vector3(0.65, 0, 0)]],
		&"head": [[0.0, Vector3(0, 0, 0)], [0.30, Vector3(0.55, 0, 0)], [0.42, Vector3(-0.05, 0.1, 0)], [0.80, Vector3(0.15, 0.2, 0)], [1.0, Vector3(0.1, 0, 0)]],
		&"foot_l": [[0.0, Vector3(-0.17, 0, 0)], [0.14, Vector3(-0.24, 0.30, -0.42)], [0.28, Vector3(-0.30, 0.62, -0.38)], [0.46, Vector3(-0.32, 0.10, -0.46)], [0.80, Vector3(-0.28, 0.02, -0.34)],
			[1.02, Vector3(-0.24, 0.0, -0.22)], [1.22, Vector3(-0.20, 0.0, -0.18)], [1.72, Vector3(-0.17, 0, -0.04)]],
		&"foot_r": [[0.0, Vector3(0.17, 0, 0)], [0.12, Vector3(0.22, 0.22, -0.44)], [0.30, Vector3(0.34, 0.42, -0.46)], [0.48, Vector3(0.36, 0.06, -0.50)], [0.80, Vector3(0.32, 0.04, -0.42)],
			[1.02, Vector3(0.24, 0.05, 0.10)], [1.22, Vector3(0.18, 0.10, 0.46)], [1.42, Vector3(0.18, 0.04, 0.24)], [1.56, Vector3(0.18, 0, 0.04)], [1.72, Vector3(0.17, 0, 0.0)]],
		&"skate_l": [[0.0, Vector3(0, 0, 0)], [0.28, Vector3(-0.9, 0.3, 0)], [0.46, Vector3(-0.5, 0.5, 0)], [0.80, Vector3(-0.1, 0.3, 0)], [1.1, Vector3(0, 0.1, 0)]],
		&"skate_r": [[0.0, Vector3(0, 0, 0)], [0.28, Vector3(-0.9, -0.3, 0)], [0.48, Vector3(-0.9, -0.6, 0)], [0.80, Vector3(-0.5, -0.4, 0)], [1.02, Vector3(0.6, -0.2, 0)], [1.22, Vector3(1.3, 0, 0)], [1.52, Vector3(0, -0.1, 0)]],
		&"tip": [[0.0, Vector3(0.4, 0, -1.0)], [0.14, Vector3(-0.35, 1.15, -0.85)], [0.32, Vector3(-0.95, 0.75, 0.0)], [0.48, Vector3(-1.10, 0.03, 0.05)], [0.80, Vector3(-1.0, 0.0, -0.1)],
			[1.06, Vector3(-0.35, 0.0, -0.95)], [1.30, Vector3(0.20, 0.0, -1.1)], [1.72, Vector3(0.35, 0, -1.1)]],
		&"grip": [[0.0, Vector3(-0.18, -0.2, -0.3)], [0.14, Vector3(-0.38, 0.05, -0.36)], [0.32, Vector3(-0.44, 0.12, 0.02)], [0.48, Vector3(-0.46, -0.02, -0.02)], [0.80, Vector3(-0.44, -0.02, -0.12)],
			[1.06, Vector3(-0.28, -0.20, -0.36)], [1.30, Vector3(-0.2, -0.22, -0.34)], [1.72, Vector3(-0.18, -0.2, -0.3)]],
		&"free": [[0.0, 0.0], [0.08, 1.0], [1.25, 1.0], [1.50, 0.0]],
		&"palm": [[0.0, Vector3(0.4, -0.2, -0.2)], [0.14, Vector3(0.58, 0.10, -0.20)], [0.32, Vector3(0.56, -0.12, 0.14)], [0.80, Vector3(0.50, -0.16, -0.05)],
			[1.02, Vector3(0.40, -0.50, 0.12)], [1.24, Vector3(0.24, -0.38, -0.34)], [1.5, Vector3(0.3, -0.35, -0.3)]],
		&"hands_apart": [[0.0, 0.42]],
	})
	_made[&"fall_front"] = Move.new(1.72, 0.05, 0.22, 0.0, {
		&"hip": [[0.0, Vector3(0, 0.9, 0.1)], [0.12, Vector3(0, 0.74, -0.04)], [0.30, Vector3(0, 0.20, 0.02)], [0.38, Vector3(0, 0.23, 0.0)], [0.48, Vector3(0, 0.18, 0.0)],
			[0.82, Vector3(0, 0.18, 0.02)], [1.05, Vector3(0, 0.48, 0.18)], [1.24, Vector3(-0.03, 0.56, 0.12)], [1.44, Vector3(0, 0.76, 0.12)], [1.72, Vector3(0, 0.86, 0.12)]],
		&"pelvis": [[0.0, Vector3(0.3, 0, 0)], [0.14, Vector3(0.80, 0.1, 0)], [0.32, Vector3(1.45, 0.1, 0)], [0.82, Vector3(1.48, 0.05, 0)], [1.05, Vector3(1.05, 0, 0)], [1.26, Vector3(0.45, 0, 0)], [1.72, Vector3(0.35, 0, 0)]],
		&"chest": [[0.0, Vector3(0.6, 0, 0)], [0.12, Vector3(1.05, 0.15, 0)], [0.32, Vector3(1.38, 0.1, 0)], [0.44, Vector3(1.50, 0.1, 0)], [0.82, Vector3(1.36, 0, 0)], [1.05, Vector3(1.25, 0.05, 0)], [1.26, Vector3(0.95, 0, 0)], [1.72, Vector3(0.65, 0, 0)]],
		&"head": [[0.0, Vector3(0, 0, 0)], [0.25, Vector3(0.0, 0, 0)], [0.44, Vector3(0.45, 0.25, 0)], [0.70, Vector3(0.25, 0.1, 0)], [1.0, Vector3(0, 0, 0)]],
		&"foot_l": [[0.0, Vector3(-0.17, 0, 0)], [0.14, Vector3(-0.20, 0.10, 0.42)], [0.32, Vector3(-0.26, 0.42, 0.66)], [0.48, Vector3(-0.24, 0.10, 0.86)], [0.82, Vector3(-0.22, 0.08, 0.87)],
			[1.05, Vector3(-0.18, 0.06, 0.30)], [1.22, Vector3(-0.18, 0.02, -0.18)], [1.44, Vector3(-0.18, 0, -0.14)], [1.72, Vector3(-0.17, 0, -0.04)]],
		&"foot_r": [[0.0, Vector3(0.17, 0, 0)], [0.12, Vector3(0.20, 0.16, 0.40)], [0.30, Vector3(0.28, 0.55, 0.62)], [0.50, Vector3(0.24, 0.10, 0.86)], [0.82, Vector3(0.22, 0.08, 0.87)],
			[1.05, Vector3(0.20, 0.10, 0.52)], [1.26, Vector3(0.19, 0.10, 0.46)], [1.46, Vector3(0.18, 0.02, 0.16)], [1.58, Vector3(0.17, 0, 0.03)], [1.72, Vector3(0.17, 0, 0.0)]],
		&"skate_l": [[0.0, Vector3(0, 0, 0)], [0.32, Vector3(1.7, 0.2, 0)], [0.82, Vector3(1.5, 0.35, 0)], [1.05, Vector3(1.2, 0.1, 0)], [1.22, Vector3(0, 0.05, 0)]],
		&"skate_r": [[0.0, Vector3(0, 0, 0)], [0.32, Vector3(1.8, -0.2, 0)], [0.82, Vector3(1.5, -0.35, 0)], [1.26, Vector3(1.3, 0, 0)], [1.52, Vector3(0, -0.1, 0)]],
		&"tip": [[0.0, Vector3(0.4, 0, -1.0)], [0.14, Vector3(0.10, 0.20, -1.55)], [0.32, Vector3(-0.20, 0.05, -1.95)], [0.48, Vector3(-0.42, 0.0, -1.98)], [0.82, Vector3(-0.40, 0.0, -1.90)],
			[1.05, Vector3(-0.10, 0.0, -1.60)], [1.30, Vector3(0.20, 0, -1.2)], [1.72, Vector3(0.35, 0, -1.1)]],
		&"grip": [[0.0, Vector3(-0.18, -0.2, -0.3)], [0.14, Vector3(-0.22, -0.20, -0.48)], [0.32, Vector3(-0.26, -0.08, -0.60)], [0.82, Vector3(-0.28, -0.08, -0.56)], [1.05, Vector3(-0.22, -0.42, -0.36)], [1.30, Vector3(-0.2, -0.24, -0.34)], [1.72, Vector3(-0.18, -0.2, -0.3)]],
		&"free": [[0.0, 0.0], [0.08, 1.0], [1.25, 1.0], [1.50, 0.0]],
		&"palm": [[0.0, Vector3(0.4, -0.2, -0.2)], [0.14, Vector3(0.36, -0.22, -0.52)], [0.32, Vector3(0.40, -0.06, -0.54)], [0.82, Vector3(0.38, -0.08, -0.40)], [1.05, Vector3(0.28, -0.52, -0.18)], [1.28, Vector3(0.22, -0.40, -0.36)]],
	})
	# Back over the boards. Not in seconds but in shares of the way: at 0 he stands
	# behind them, at about 0.56 he is on top, at 1 on the ice. at_height lifts him.
	_made[&"climb"] = Move.new(9.0, 0.0, 0.1, 0.0, {
		&"hip": [[0.0, Vector3(0, 0.84, 0.10)], [0.16, Vector3(0, 0.76, 0.26)], [0.34, Vector3(0.0, 0.88, 0.10)], [0.56, Vector3(0.0, 0.58, 0.0)], [0.78, Vector3(0, 0.80, 0.06)], [1.0, Vector3(0, 0.70, 0.12)]],
		&"pelvis": [[0.0, Vector3(0.35, 0, 0)], [0.34, Vector3(0.55, 0.15, 0)], [0.56, Vector3(0.30, 0.40, 0.10)], [0.78, Vector3(0.20, 0.15, 0)], [1.0, Vector3(0.45, 0, 0)]],
		&"chest": [[0.0, Vector3(0.65, 0, 0)], [0.16, Vector3(0.90, 0.05, 0)], [0.34, Vector3(0.95, 0.10, 0)], [0.56, Vector3(0.70, 0.30, 0.08)], [0.78, Vector3(0.45, 0.10, 0)], [1.0, Vector3(0.90, 0, 0)]],
		&"head": [[0.0, Vector3(0, 0, 0)], [0.56, Vector3(0.10, 0, 0)], [1.0, Vector3(0, 0, 0)]],
		&"foot_r": [[0.0, Vector3(0.18, 0, 0.02)], [0.16, Vector3(0.20, 0, 0.06)], [0.36, Vector3(0.42, 0.42, 0.10)], [0.50, Vector3(0.40, 0.46, -0.22)], [0.66, Vector3(0.24, 0.12, -0.42)], [0.84, Vector3(0.18, 0.02, -0.18)], [1.0, Vector3(0.18, 0, -0.06)]],
		&"foot_l": [[0.0, Vector3(-0.18, 0, 0.02)], [0.20, Vector3(-0.18, 0, 0.08)], [0.42, Vector3(-0.20, 0.02, 0.24)], [0.60, Vector3(-0.38, 0.42, 0.22)], [0.74, Vector3(-0.36, 0.42, -0.16)], [0.90, Vector3(-0.22, 0.04, -0.06)], [1.0, Vector3(-0.18, 0, 0.04)]],
		&"skate_r": [[0.0, Vector3(0, 0, 0)], [0.36, Vector3(0.5, -0.4, 0)], [0.66, Vector3(0.3, 0, 0)], [1.0, Vector3(0, -0.1, 0)]],
		&"skate_l": [[0.0, Vector3(0, 0, 0)], [0.42, Vector3(0.6, 0.2, 0)], [0.70, Vector3(0.5, 0.4, 0)], [1.0, Vector3(0, 0.1, 0)]],
		&"grip": [[0.0, Vector3(-0.24, -0.20, -0.34)], [0.18, Vector3(-0.28, -0.28, -0.38)], [0.56, Vector3(-0.30, -0.30, -0.24)], [0.80, Vector3(-0.30, -0.10, -0.32)], [1.0, Vector3(-0.18, -0.2, -0.3)]],
		&"tip": [[0.0, Vector3(-0.15, 0.95, -1.20)], [0.34, Vector3(-0.35, 0.85, -1.25)], [0.56, Vector3(-0.45, 0.55, -1.20)], [0.80, Vector3(-0.10, 0.35, -1.20)], [1.0, Vector3(0.30, 0.02, -1.10)]],
		&"free": [[0.0, 1.0], [0.84, 1.0], [1.0, 0.0]],
		# On top of the boards until he is past them.
		&"palm": [[0.0, Vector3(0.34, -0.28, -0.40)], [0.16, Vector3(0.30, -0.34, -0.36)], [0.34, Vector3(0.28, -0.52, -0.16)], [0.56, Vector3(0.30, -0.52, 0.10)], [0.74, Vector3(0.42, -0.30, 0.22)], [1.0, Vector3(0.34, -0.32, -0.20)]],
	})
	# Celebrations loop until the next faceoff.
	_made[&"cheer_sky"] = Move.new(99.0, 0.22, 0.2, 0.0, {
		&"chest": [[0.0, Vector3(0.3, 0, 0)], [0.25, Vector3(-0.22, 0.1, 0)], [0.8, Vector3(-0.12, -0.12, 0.05)], [1.4, Vector3(-0.22, 0.12, -0.05)], [2.0, Vector3(-0.12, 0, 0)]],
		&"pelvis": [[0.0, Vector3(0.1, 0, 0)]],
		&"head": [[0.0, Vector3(-0.25, 0, 0)]],
		&"hip": [[0.0, Vector3(0, 0.84, 0.08)], [0.25, Vector3(0, 0.98, 0.02)], [0.7, Vector3(0, 0.95, 0.02)], [1.2, Vector3(0, 0.99, 0.02)], [2.0, Vector3(0, 0.96, 0.02)]],
		&"tip": [[0.0, Vector3(0.2, 0.8, -1.2)], [0.25, Vector3(-0.35, 2.85, -0.35)], [0.7, Vector3(-0.55, 2.75, -0.2)], [1.2, Vector3(-0.25, 2.9, -0.4)], [2.0, Vector3(-0.45, 2.8, -0.3)]],
		&"grip": [[0.0, Vector3(-0.2, 0.0, -0.4)], [0.25, Vector3(-0.34, 0.60, -0.12)], [0.7, Vector3(-0.38, 0.52, -0.12)], [1.2, Vector3(-0.32, 0.62, -0.12)]],
		&"free": [[0.0, 1.0]],
		&"palm": [[0.0, Vector3(0.3, 0.0, -0.4)], [0.25, Vector3(0.38, 0.62, -0.10)], [0.7, Vector3(0.44, 0.50, -0.08)], [1.2, Vector3(0.36, 0.64, -0.12)]],
	})
	_made[&"cheer_pump"] = Move.new(99.0, 0.18, 0.2, 0.0, {
		&"chest": [[0.0, Vector3(0.7, -0.2, 0)], [0.22, Vector3(0.95, 0.25, 0.1)], [0.45, Vector3(0.10, -0.25, -0.05)], [0.75, Vector3(0.75, 0.3, 0.1)], [1.0, Vector3(0.05, -0.2, 0)], [1.5, Vector3(0.05, 0, 0)]],
		&"head": [[0.0, Vector3(0, 0, 0)], [0.45, Vector3(-0.2, 0, 0)]],
		&"hip": [[0.0, Vector3(0, 0.80, 0.10)], [0.45, Vector3(0, 0.96, 0.03)], [0.75, Vector3(0, 0.84, 0.08)], [1.0, Vector3(0, 0.97, 0.03)]],
		&"foot_r": [[0.0, Vector3(0.18, 0, 0.0)], [0.22, Vector3(0.18, 0.0, 0.0)], [0.45, Vector3(0.20, 0.34, -0.22)], [0.75, Vector3(0.18, 0.05, 0.0)], [1.0, Vector3(0.20, 0.30, -0.20)], [1.5, Vector3(0.18, 0, 0.0)]],
		&"free": [[0.0, 1.0]],
		&"palm": [[0.0, Vector3(0.42, 0.25, -0.2)], [0.22, Vector3(0.34, -0.42, -0.30)], [0.45, Vector3(0.36, 0.58, -0.22)], [0.75, Vector3(0.34, -0.38, -0.30)], [1.0, Vector3(0.36, 0.60, -0.20)], [1.5, Vector3(0.40, 0.52, -0.15)]],
		&"tip": [[0.0, Vector3(-0.3, 0.5, -1.2)], [1.5, Vector3(-0.55, 1.1, -1.1)]],
		&"grip": [[0.0, Vector3(-0.28, -0.15, -0.36)]],
	})
	_made[&"cheer_wide"] = Move.new(99.0, 0.22, 0.2, 0.0, {
		&"chest": [[0.0, Vector3(0.4, 0, 0)], [0.3, Vector3(-0.25, 0, 0)], [1.0, Vector3(-0.15, 0.25, 0)], [1.7, Vector3(-0.2, -0.25, 0)]],
		&"head": [[0.0, Vector3(-0.2, 0, 0)]],
		&"hip": [[0.0, Vector3(0, 0.86, 0.05)], [0.3, Vector3(0, 0.90, -0.02)]],
		&"tip": [[0.0, Vector3(-0.6, 1.0, -1.0)], [0.3, Vector3(-1.45, 2.05, -0.25)], [1.0, Vector3(-1.50, 1.90, -0.2)], [1.7, Vector3(-1.40, 2.10, -0.3)]],
		&"grip": [[0.0, Vector3(-0.3, 0.0, -0.4)], [0.3, Vector3(-0.60, 0.26, -0.10)]],
		&"free": [[0.0, 1.0]],
		&"palm": [[0.0, Vector3(0.3, 0.0, -0.4)], [0.3, Vector3(0.66, 0.24, -0.08)], [1.0, Vector3(0.66, 0.16, -0.06)], [1.7, Vector3(0.64, 0.30, -0.1)]],
	})
	# Bent over with the stick across his knees.
	_made[&"bent"] = Move.new(99.0, 0.7, 0.2, 0.0, {
		&"chest": [[0.0, Vector3(1.12, 0, 0)]],
		&"pelvis": [[0.0, Vector3(0.75, 0, 0)]],
		&"head": [[0.0, Vector3(0.55, 0.0, 0)]],
		&"hip": [[0.0, Vector3(0, 0.80, 0.26)]],
		&"grip": [[0.0, Vector3(-0.34, -0.40, 0.02)]],
		&"tip": [[0.0, Vector3(0.88, 0.62, -0.42)]],
		&"hands_apart": [[0.0, 0.62]],
		&"foot_l": [[0.0, Vector3(-0.22, 0, 0.02)]],
		&"foot_r": [[0.0, Vector3(0.22, 0, 0.02)]],
	})
	_made[&"slump"] = Move.new(99.0, 0.7, 0.2, 0.0, {
		&"chest": [[0.0, Vector3(1.0, 0, 0)]],
		&"head": [[0.0, Vector3(0.75, 0.1, 0)]],
		&"hip": [[0.0, Vector3(0, 0.90, 0.16)]],
		&"grip": [[0.0, Vector3(-0.20, -0.36, -0.20)]],
	})
