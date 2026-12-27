class_name RuleSlider
extends Resource
## One of the sliders in the menu, such as how often the glass breaks.

## What it is called in the settings file. Never change it.
@export var key: String
@export var words: String
@export var help: String
## The picture behind it, in assets/menu.
@export var picture: String
## What each position is called.
@export var steps: PackedStringArray
## What it does: a name from SimTuning, and what that value is multiplied by in
## each position.
@export var factors: Dictionary[StringName, PackedFloat32Array]
