class_name RefInput
extends RefCounted
## One tick of what a person who is the referee does. A keyboard, a controller or a test fills it in.

## Skates like everybody else: only move, sprint and backward count.
var skate := SkaterInput.new()
var whistle: bool = false
## Which of Whistle.choices he picks, 1 for the first. 0 is none.
var choice: int = 0
