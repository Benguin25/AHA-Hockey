class_name NetTuning
extends Resource
## Values for online play. None of them change the rules or the players.

@export_group("Fake bad internet")
## Extra ping, there and back, in milliseconds. Must ship as 0, like the next two.
@export_range(0, 400, 10) var fake_ping: float
@export_range(0, 100, 5) var fake_jitter: float
## Percent of messages that never arrive.
@export_range(0, 20, 0.5) var fake_loss: float

@export_group("Online")
## Ticks between two pictures of the game sent by the host.
@export_range(1, 6, 1) var send_every: float
## Extra ticks the others are shown in the past, on top of what the connection needs.
@export_range(0, 12, 0.5) var view_spare: float
## Input ticks the host keeps in hand against jitter.
@export_range(0, 8, 1) var input_spare: float
## Seconds for a correction of your own skater to melt away.
@export_range(0.02, 0.5, 0.01) var settle_time: float
## Bigger corrections than this (m) jump instead of sliding.
@export_range(0.5, 6, 0.1) var longest_slide: float
## A loose puck this close to you (m) is shown in your time, further than the
## second one in the others' time, and in between it is blended.
@export_range(0, 6, 0.1) var puck_near: float
@export_range(2, 20, 0.5) var puck_far: float
## The same for other players: this close they are shown where they are by now,
## so hits, pokes and passes land where they look like they will.
@export_range(0, 15, 0.5) var skater_near: float
@export_range(2, 30, 0.5) var skater_far: float
## How fast the puck can change between the two, per second.
@export_range(1, 30, 0.5) var puck_blend_rate: float
