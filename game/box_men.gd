class_name BoxMen
extends Node3D
## The men sitting out their five minutes after a fight. Other men have their spots
## on the ice, so these are only here to be seen.


class Sitter:
	extends RefCounted
	var skater: int
	var team: int
	var man: int
	var face: int
	var left: float
	var rig: PlayerRig
	var place: Node3D


var _men: Array[Sitter] = []
var _clock: float = 0.0


## Seconds of play until he is out again.
func sit(s: SkaterState, face: int, seconds: float) -> void:
	var m := Sitter.new()
	m.skater = s.id
	m.team = s.team
	m.man = s.man
	m.face = face
	m.left = seconds
	_men.append(m)


## Once a tick.
func step(sim: MatchSim) -> void:
	for m: Sitter in _men.duplicate():
		if sim.phase == MatchSim.Phase.PLAY:
			m.left -= MatchSim.DT
		# He sits down once somebody else has his spot, and is back when he has it again.
		var gone: bool = sim.skaters[m.skater].man != m.man
		if gone and m.place == null:
			_seat(m, sim)
		elif not gone and m.place != null:
			m.place.queue_free()
			_men.erase(m)


func _seat(m: Sitter, sim: MatchSim) -> void:
	m.place = Node3D.new()
	add_child(m.place)
	m.rig = PlayerRig.new(m.place, "res://assets/models/skater.glb", League.team(m.team), m.man, m.face)
	var beside: int = 0
	for other: Sitter in _men:
		beside += int(other != m and other.team == m.team and other.place != null)
	# Penalties fill the box from the gate, these from the far end.
	var spot: Vector2 = Referee.box_spot(sim, m.team) - Vector2(0.0, 0.9 * (beside + 1) * -MatchSim.attack_dir(m.team))
	m.place.position = Vector3(spot.x, 0.0, spot.y)
	m.place.rotation.y = -PI * 0.5 * sim.rink.bench_side


func show_state(dt: float) -> void:
	_clock += dt
	for m: Sitter in _men:
		if m.place != null:
			BenchView.pose_seated(m.rig, _clock, m.skater * 2.1, 0.0)
