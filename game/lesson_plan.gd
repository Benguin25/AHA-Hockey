class_name LessonPlan
extends Resource
## Every lesson in order, and the timings they share.

@export var lessons: Array[Lesson]
## Seconds to enjoy it after a lesson is done, and before another try.
@export var done_pause: float
@export var retry_pause: float
## A lost puck comes back after this long.
@export var lost_puck_time: float
## Seconds a tip stays up.
@export var note_time: float
## Seconds to sprint, and to protect the puck.
@export var sprint_time: float
@export var protect_time: float
@export var backwards_time: float
## A deke counts within this many metres of the opponent.
@export var deke_range: float
## By hand it is one when the puck went this many degrees out to both sides.
@export var deke_across: float
## An opponent who follows you stops this far away.
@export var chase_gap: float
