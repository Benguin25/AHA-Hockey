class_name SkaterPose
extends RefCounted
## One moment of a skater's body, in his own space: -z forward, +x right, y = 0
## the ice. Turns are Vector3(lean forward, turn left, tip left), in radians.
## Skating writes one of these every frame and moves are laid over it.

var hip := Vector3(0, 0.95, 0.12)
var pelvis := Vector3.ZERO
var chest := Vector3.ZERO
var head := Vector3.ZERO
## Under each skate. y is how far it is off the ice.
var foot_l := Vector3(-0.17, 0, 0)
var foot_r := Vector3(0.17, 0, 0)
var skate_l := Vector3.ZERO
var skate_r := Vector3.ZERO
## Which way each knee bends.
var knee_l := Vector3(-0.3, 0, -1)
var knee_r := Vector3(0.3, 0, -1)
## The middle of the blade.
var tip := Vector3(0.35, 0, -1.1)
## Top hand, from the chest, not leaning with it.
var grip := Vector3(-0.18, -0.20, -0.30)
## Between the hands on the shaft.
var hands_apart: float = 0.42
## 0 both hands on the stick, 1 the lower hand is off it.
var free: float = 0.0
## Where that hand is, from the chest, not leaning with it.
var palm := Vector3(0.40, -0.32, -0.10)


static func turned(turn: Vector3) -> Basis:
	return Basis(Vector3.UP, turn.y) * Basis(Vector3.BACK, turn.z) * Basis(Vector3.RIGHT, -turn.x)


## Moves one part of the body towards a value.
func pull(part: StringName, value: Variant, weight: float) -> void:
	if part == &"free" or part == &"hands_apart":
		set(part, lerpf(float(get(part)), float(value), weight))
	else:
		set(part, (get(part) as Vector3).lerp(value as Vector3, weight))
