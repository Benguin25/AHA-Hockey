class_name RuleSlider
extends Resource
## One of the sliders in the menu, from 0 to 100, such as how often the glass breaks.
## 50 leaves the value in sim.tres as it is.

const MOST: int = 100

## What it is called in the settings file. Never change it.
@export var key: String
@export var words: String
@export var help: String
## Which part of the settings screen it is on: see SettingsPage.
@export var section: StringName
## The picture behind it, in assets/menu.
@export var picture: String
## At 0 this never happens, so the screen says "Off".
@export var stops: bool = false
## What it does: a name from SimTuning, and what that value is multiplied by, evenly
## spread from 0 to 100. In between it goes from one to the next in a straight line.
@export var factors: Dictionary[StringName, PackedFloat32Array]


func factor(value: StringName, at: int) -> float:
	var all: PackedFloat32Array = factors[value]
	var place: float = clampf(at / float(MOST), 0.0, 1.0) * (all.size() - 1)
	var below: int = mini(floori(place), all.size() - 2)
	return lerpf(all[below], all[below + 1], place - below)


func shown(at: int) -> String:
	return "Off" if stops and at == 0 else str(at)
