class_name MatchConfig
extends Resource
## Who is on the ice. Team size is data: nothing else may assume a number.

enum LateHits { FREE, HUGE, ALL }
## A match, one against one with turns on offense, or only the shootout.
enum Mode { GAME, DUEL, SHOOTOUT }

@export var mode: Mode = Mode.GAME
## Goals that win it, without a clock. 0 plays periods.
@export var first_to: int
## In a duel: turns each before sudden death, and seconds a turn can last.
@export var turns: int
@export var turn_seconds: float
## Coaches who can take the goalie off for one more skater.
@export var benches: bool = true

@export var skaters_team_0: int
@export var skaters_team_1: int
## Gap between skaters lined up on the same team at the start.
@export var line_spacing: float
## How far behind centre each team starts.
@export var start_back: float
@export var goalies: bool
## Skaters on each roster. The ones not on the ice wait in case somebody gets hurt.
@export var dressed: int = 18
## 0 periods is practice: no clock, no faceoffs.
@export var periods: int
@export var period_seconds: float
## Overtime is this many times the period length. 0 turns it off.
@export var overtime_factor: float

## Where each man stands for a faceoff after the centre, in order: metres to the
## side, and back from the dot. Empty spreads them in one line.
@export var faceoff_spots: PackedVector2Array

## The rink it is played on, and how the AI plays with this many players.
@export_file("*.tres") var rink_file: String = "res://tuning/rink.tres"
@export_file("*.tres") var ai_file: String = "res://tuning/ai.tres"

## Which spots stay on the ice when there are fewer, best first. Empty: in order.
@export var short_order: PackedInt32Array

@export_group("Rules")
@export var offside: bool
@export var icing: bool
@export var fights: bool = true
## How many fouls the referee sees: 0 calls nothing, 1 calls everything.
@export_range(0, 1, 0.05) var ref_strictness: float
## A team never has fewer skaters than this. More penalties than that wait their turn.
@export var min_skaters: int
## Seconds a minor lasts. 0 is a share of the period instead.
@export var penalty_seconds: float
## Shooting it straight over the glass from your own zone is a penalty.
@export var glass_penalty: bool
## Hitting somebody after the whistle: never a penalty, only a really big hit, or always.
@export var late_hits: LateHits = LateHits.HUGE
## Hits, goals, saves and dekes earn powerups: see Powers.
@export var powerups: bool
## How much goofy stuff goes on, 0 to 1: see Goofy.
@export_range(0, 1, 0.05) var chaos: float
## Skaters each in overtime. 0 keeps everyone on.
@export var overtime_skaters: int
## Shots each before sudden death. 0 leaves a tie a tie.
@export var shootout_rounds: int
