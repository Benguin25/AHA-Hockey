class_name PadTuning
extends Resource
## How a controller's sticks are read. Values live in tuning/pad.tres.

## Closer to the middle than this is nothing at all.
@export_range(0, 0.5, 0.01) var dead: float
## The right stick counts as pushed this far out, and as let go this close to the middle.
@export_range(0.3, 0.95, 0.01) var push: float
@export_range(0.05, 0.6, 0.01) var rest: float
## Pulled back and then let go for this many seconds: no shot after all.
@export_range(0.02, 1, 0.01) var change_of_mind: float
## Pulled back, a push this far forward shoots.
@export_range(0, 0.9, 0.01) var forward: float
## A flick is held this many ticks, so nothing misses it.
@export_range(1, 10, 1) var flick_ticks: int
## Backwards let go of within this many seconds is a spin instead.
@export_range(0.05, 0.6, 0.01) var spin_tap: float
## A pass goes to a teammate this many degrees off where the left stick points.
@export_range(5, 90, 1) var pass_angle: float
## And this many metres that way if there is nobody.
@export_range(3, 30, 0.5) var pass_reach: float
## The left stick this far out points at the very corner of the net.
@export_range(0.4, 1, 0.01) var corner: float
## The right stick this far out to a side carries the puck as far as his arms go.
@export_range(0.4, 1, 0.01) var carry: float
## In the menus: held down, it moves on after this long, and then this often.
@export_range(0.1, 1, 0.01) var repeat_after: float
@export_range(0.02, 0.5, 0.01) var repeat_every: float
