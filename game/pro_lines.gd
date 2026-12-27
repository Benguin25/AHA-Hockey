class_name ProLines
extends RefCounted
## Puts a team's men on four lines of forwards and three of defense, by what each
## spot asks for.

enum Position { CENTRE, WING, DEFENSE }

const WORDS: Array[String] = ["Centre", "Wing", "Defense"]
## How many lines of forwards, and how many of defense.
const FORWARDS: int = 4
const BACKS: int = 3
## Which position each spot on the ice is, for three and for five a side.
const SPOTS: Dictionary[int, Array] = {3: [0, 1, 2], 5: [0, 1, 1, 2, 2]}
## Who stays on when there are fewer in overtime.
const SHORT: Dictionary[int, PackedInt32Array] = {3: [0, 1, 2], 5: [0, 3, 1, 4, 2]}


## The match as Be a Pro plays it.
static func fit(config: MatchConfig) -> MatchConfig:
	config.short_order = SHORT[config.skaters_team_0]
	return config


static func spot_of(position: int, size: int) -> int:
	return SPOTS[size].find(position)


static func fit_for(all: PackedInt32Array, position: int) -> float:
	match position:
		Position.CENTRE:
			return all[Skills.Skater.PASSING] + all[Skills.Skater.HANDS] + all[Skills.Skater.SPEED] * 0.5
		Position.WING:
			return all[Skills.Skater.SHOOTING] + all[Skills.Skater.SPEED] + all[Skills.Skater.HANDS] * 0.5
	return all[Skills.Skater.CHECKING] + all[Skills.Skater.STEALING] + all[Skills.Skater.SPEED] * 0.5


static func lines_of(position: int) -> int:
	return BACKS if position == Position.DEFENSE else FORWARDS


## The forwards and the defense of a team, the best men on the first line. The pro has his
## own line and spot whatever the others are like. Pass -1 for a team without him.
static func draw_up(skills: Array[PackedInt32Array], backs: PackedInt32Array, size: int, pro: int = -1, line: int = 0, position: int = 0) -> Array[Shifts.Unit]:
	var units: Array[Shifts.Unit] = []
	for back: bool in [false, true]:
		var free: Array[int] = []
		for man: int in skills.size():
			if man != pro and (man in backs) == back:
				free.append(man)
		var spots := PackedInt32Array()
		for spot: int in size:
			if (SPOTS[size][spot] == Position.DEFENSE) == back:
				spots.append(spot)
		var u := Shifts.Unit.new(spots)
		for i: int in lines_of(SPOTS[size][spots[0]]):
			var men := PackedInt32Array()
			for spot: int in spots:
				men.append(pro if pro >= 0 and i == line and spot == spot_of(position, size) else _best(skills, free, SPOTS[size][spot]))
			u.add_line(men)
		units.append(u)
	return units


static func _best(skills: Array[PackedInt32Array], free: Array[int], position: int) -> int:
	var best: int = free[0]
	for man: int in free:
		if fit_for(skills[man], position) > fit_for(skills[best], position):
			best = man
	free.erase(best)
	return best
