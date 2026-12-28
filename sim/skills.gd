class_name Skills
extends RefCounted
## What makes one player better than another. Every number goes from LEAST to MOST.
## Someone right in the middle plays exactly as the tuning says; how much a better
## or worse one differs is in the tuning too (skill_...).

enum Skater { SPEED, SHOOTING, PASSING, HANDS, CHECKING, STEALING }
enum Goalie { REFLEXES, POSITION, GLOVE }
const NAMES: Array[String] = ["Speed", "Shooting", "Passing", "Hands", "Checking", "Stealing"]
const GOALIE_NAMES: Array[String] = ["Reflexes", "Position", "Glove"]
const LEAST: int = 40
const MOST: int = 99
## Speed helps at both ends.
const OFFENSE: Array[int] = [Skater.SPEED, Skater.SHOOTING, Skater.PASSING, Skater.HANDS]
const DEFENSE: Array[int] = [Skater.SPEED, Skater.CHECKING, Skater.STEALING]


## The average of some of them.
static func sum_up(all: PackedInt32Array, which: Array[int]) -> int:
	var sum: float = 0.0
	for i: int in which:
		sum += all[i]
	return roundi(sum / which.size())


static func offense(all: PackedInt32Array) -> int:
	return sum_up(all, OFFENSE)


static func defense(all: PackedInt32Array) -> int:
	return sum_up(all, DEFENSE)


static func good(all: PackedInt32Array, count: int) -> bool:
	for value: int in all:
		if value < LEAST or value > MOST:
			return false
	return all.size() == count


## How far from the middle he is: 0 for average or nobody in particular, 1 for as good as it gets.
static func edge(all: PackedInt32Array, which: int, t: SimTuning) -> float:
	return 0.0 if all.is_empty() else (all[which] - t.skill_middle) / t.skill_span


## The computer's goalie, a little better or worse than his level says.
## The help is for every goalie alike (AiTuning.goalie_help).
static func goalie_level(level: AiLevel, all: PackedInt32Array, t: SimTuning, help: float = 0.0) -> AiLevel:
	help += t.goalie_skill - 1.0
	if all.is_empty() and is_zero_approx(help):
		return level
	var made: AiLevel = level.duplicate() as AiLevel
	var quick: float = edge(all, Goalie.REFLEXES, t) * t.skill_goalie + help
	var place: float = edge(all, Goalie.POSITION, t) * t.skill_goalie + help
	var glove: float = edge(all, Goalie.GLOVE, t) * t.skill_goalie + help
	made.goalie_reaction *= 1.0 - quick
	made.goalie_screen_delay *= 1.0 - quick
	made.goalie_speed *= 1.0 + quick
	made.goalie_position_error *= 1.0 - place
	made.goalie_read_error *= 1.0 - place
	made.goalie_hand_speed *= 1.0 + glove
	return made
