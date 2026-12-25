class_name SkaterBrain
extends RefCounted
## Plays one skater: turns the job from the TeamPlan into a SkaterInput, the
## same struct a human fills in.


func think(sim: MatchSim, s: SkaterState) -> SkaterInput:
	var input := SkaterInput.new()
	var plan: TeamPlan = sim.plans[s.team]
	var goal := Vector2(0.0, sim.rink.goal_line_z() * MatchSim.attack_dir(s.team))
	input.aim = Vector3(goal.x, 0.0, goal.y)
	match plan.jobs.get(s.id, TeamPlan.Job.NONE):
		TeamPlan.Job.CHASE, TeamPlan.Job.RECEIVE:
			_go_to_puck(input, sim, s)
		TeamPlan.Job.SUPPORT, TeamPlan.Job.SAFETY:
			_go(input, sim, s, plan.spots[s.id])
	return input


func _go_to_puck(input: SkaterInput, sim: MatchSim, s: SkaterState) -> void:
	var meet: Vector3 = IceSense.meet_puck(sim, s)
	var at := Vector2(meet.x, meet.z)
	# Skate through it, not up to it, unless it is close.
	var away: Vector2 = at - s.pos
	input.move = away.normalized() if away.length() > 0.3 else away
	input.sprint = away.length() > sim.ai.sprint_distance * 0.5 and s.stamina > sim.ai.sprint_stamina


## Skates to a spot and eases off on the way in.
func _go(input: SkaterInput, sim: MatchSim, s: SkaterState, spot: Vector2) -> void:
	var away: Vector2 = spot - s.pos - s.vel * 0.3
	input.move = (away / sim.ai.arrive_distance).limit_length(1.0)
	input.sprint = away.length() > sim.ai.sprint_distance and s.stamina > sim.ai.sprint_stamina
