class_name TestCase
extends RefCounted
## Base for test files. Every method starting with "test_" is run.

const SIM_TUNING := "res://tuning/sim.tres"
const RINK := "res://tuning/rink.tres"
const SOLO := "res://tests/solo.tres"
const PRACTICE := "res://tuning/practice.tres"

var failures: Array[String] = []


func check(ok: bool, message: String) -> void:
	if not ok and failures.size() < 5:
		failures.append(message)


func tuning() -> SimTuning:
	return (load(SIM_TUNING) as SimTuning).duplicate() as SimTuning


func rink() -> RinkSpec:
	return load(RINK) as RinkSpec


func new_sim(seed_value: int = 1) -> MatchSim:
	return MatchSim.new(rink(), tuning(), load(SOLO) as MatchConfig, seed_value)


func one(input: SkaterInput) -> Array[SkaterInput]:
	var inputs: Array[SkaterInput] = [input]
	return inputs


## Three skaters against goalies, all driven by the inputs you pass in.
func practice_sim(seed_value: int = 1) -> MatchSim:
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var levels: Array[AiLevel] = [pro, pro]
	return MatchSim.new(rink(), tuning(), load(PRACTICE) as MatchConfig, seed_value, levels,
		load("res://tuning/ai.tres") as AiTuning)


## A whole match on the normal rink. Slots left null are played by Pro AI.
func match_sim(seed_value: int = 1, config: MatchConfig = null, spec: RinkSpec = null) -> MatchSim:
	var pro: AiLevel = load("res://tuning/ai_pro.tres") as AiLevel
	var levels: Array[AiLevel] = [pro, pro]
	return MatchSim.new(spec if spec != null else rink(), tuning(),
		config if config != null else load("res://tuning/match.tres") as MatchConfig, seed_value, levels,
		load("res://tuning/ai.tres") as AiTuning)
