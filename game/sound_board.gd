class_name SoundBoard
extends Node
## Turns sim events into sound. Everything in assets/audio comes from real recordings
## (tools/cut_sounds.py) or is made (tools/make_sounds.py). Every team has its own goal horn
## (tools/make_horns.py), loaded when it is first needed. Things on the ice are heard from where they happen.

const FOLDER := "res://assets/audio/"
## Sounds with three takes each.
const TAKES: Array[String] = ["pass", "catch", "shot", "slap", "stick", "boards", "glass", "hit", "hit_big", "stop", "stride", "punch", "splat"]
const SINGLE: Array[String] = ["post", "net", "pad", "glove", "whistle", "drop", "buzzer", "cheer", "ooh", "groan",
	"claps", "click", "back", "move", "shatter", "clatter", "sweep", "second", "end_horn", "bell", "boo", "power_ready", "power", "mega",
	"siren", "reverse", "engine", "hose", "cannon"]
## These come from the stands and follow the crowd slider.
const STANDS: Array[String] = ["cheer", "ooh", "groan", "claps", "boo"]
const VOICES: int = 24
## Milliseconds in which the end of a period and of the game share one horn.
const HORN_AGAIN: int = 15000
## Ticks in the last second of a period, in the one before it, and so on.
const TICKS: Array[int] = [4, 3, 2, 1, 1]
const TICK_LOUD: float = 0.6
## The same sound again sooner than this is skipped, so a puck scraping along
## the boards does not machine-gun.
const REPEAT_GAP: float = 0.07
const CROWD_QUIET: float = -20.0
const CROWD_LOUD: float = -11.0
const ROAR_LOUD: float = -9.0
const SILENT: float = -60.0
## Decibels for the sound setting from 1 to 10. 5 is the usual one, and each step up from it is a big one.
const STEPS: Array[float] = [-32.0, -26.5, -21.5, -17.5, -14.0, -10.0, -6.0, -2.0, 2.0, 6.0]
const GLIDE_LOUD: float = -21.0
## Seconds until the stands are quiet behind a menu, or loud again.
const HUSH_TIME: float = 0.6

var _sounds: Dictionary[String, Array] = {}
var _voices: Array[AudioStreamPlayer] = []
var _on_ice: Array[AudioStreamPlayer3D] = []
var _next: int = 0
var _next_on_ice: int = 0
var _last_played: Dictionary[String, float] = {}
var _last_take: Dictionary[String, int] = {}
var _crowd: AudioStreamPlayer
var _roar: AudioStreamPlayer
var _glide: AudioStreamPlayer
## 0 calm to 1 on their feet.
var _excitement: float = 0.0
var _hold: float = 0.0
## 1 in the arena, 0 behind a menu.
var _near: float = 1.0
## Nobody watches on the pond: no crowd, no horns.
var outdoors: bool = false
## How loud the player wants the crowd, 0 to 1.
var crowd_level: float = 0.7:
	set(value):
		crowd_level = value
		var bus: int = AudioServer.get_bus_index(&"Crowd")
		if bus >= 0:
			AudioServer.set_bus_mute(bus, value <= 0.0)
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value / 0.7, 0.001)))


## Which tick of the last seconds it is, or 0, and when the horn went.
var _tick: int = 0
var _horn_at: int = -HORN_AGAIN


func _ready() -> void:
	# Horn, cheer and a big hit at once must not crackle.
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	if AudioServer.get_bus_index(&"Crowd") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Crowd")
	for sound: String in TAKES:
		_sounds[sound] = []
		for i: int in 3:
			_sounds[sound].append(load("%s%s_%d.wav" % [FOLDER, sound, i + 1]) as AudioStream)
	for sound: String in SINGLE:
		_sounds[sound] = [load(FOLDER + sound + ".wav") as AudioStream]
	for i: int in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
		var placed := AudioStreamPlayer3D.new()
		# Only left and right come from the distance. Loudness is ours to set.
		placed.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		placed.panning_strength = 0.7
		add_child(placed)
		_on_ice.append(placed)
	_crowd = _loop("crowd", CROWD_QUIET, &"Crowd")
	_roar = _loop("roar", SILENT, &"Crowd")
	_glide = _loop("glide", SILENT, &"Master")


func _loop(sound: String, loudness: float, bus: StringName) -> AudioStreamPlayer:
	var stream: AudioStreamWAV = load(FOLDER + sound + ".wav") as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = loudness
	player.bus = bus
	add_child(player)
	player.play()
	return player


## 0 is silent, 1 is full.
## The sound setting, 0 to 10, as a share of full.
static func gain_of(setting: int) -> float:
	return db_to_linear(STEPS[setting - 1]) if setting > 0 else 0.0


static func set_volume(level: float) -> void:
	AudioServer.set_bus_mute(0, level <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(level, 0.001)))


## The crowd builds as the puck gets close to a net, and your blades are heard as you skate.
## Nobody hears the crowd behind a menu.
func follow_play(sim: MatchSim, you: SkaterState, in_menu: bool, dt: float) -> void:
	var playing: bool = sim.phase == MatchSim.Phase.PLAY
	_count_down(sim, playing and not in_menu and you != null)
	var depth: float = absf(sim.puck.pos.z) / sim.rink.goal_line_z()
	var target: float = smoothstep(0.5, 1.0, depth) * 0.6 if playing else 0.12
	if _tick > 0:
		target = maxf(target, 0.55)
	_hold = maxf(_hold - dt, 0.0)
	if _hold == 0.0:
		_excitement = lerpf(_excitement, target, 1.0 - exp(-(1.8 if target > _excitement else 0.7) * dt))
	_near = move_toward(_near, 0.0 if in_menu or outdoors else 1.0, dt / HUSH_TIME)
	var near: float = linear_to_db(maxf(_near, 0.001))
	_crowd.volume_db = lerpf(CROWD_QUIET, CROWD_LOUD, clampf(_excitement, 0.0, 1.0)) + near
	_roar.volume_db = near + linear_to_db(maxf(smoothstep(0.25, 1.0, _excitement) * db_to_linear(ROAR_LOUD), db_to_linear(SILENT)))
	var speed: float = clampf(you.vel.length() / 11.0, 0.0, 1.0) if you != null else 0.0
	var edge: float = clampf(absf(angle_difference(you.vel.angle(), you.facing)) * 1.4, 0.0, 1.0) if speed > 0.1 else 0.0
	_glide.volume_db = linear_to_db(maxf(speed * (0.55 + 0.75 * edge) * db_to_linear(GLIDE_LOUD), db_to_linear(SILENT)))
	_glide.pitch_scale = 0.75 + 0.5 * speed


## Ticks for the last seconds of a period, always the same one, but quicker and quicker.
func _count_down(sim: MatchSim, on: bool) -> void:
	var now: int = tick_of(sim.last_second(), sim.clock) if on else 0
	if now != _tick and now > 0:
		play("second", TICK_LOUD, 0.0)
	_tick = now


## Every tick has a number of its own. 0 outside the last seconds.
static func tick_of(second: int, clock: float) -> int:
	if second <= 0:
		return 0
	var many: int = TICKS[mini(second, TICKS.size()) - 1]
	return second * 10 + mini(floori((second - clock) * many), many - 1)


## No blades and no play. For when the game stops behind a menu.
func hush() -> void:
	_glide.volume_db = SILENT


## Gets a team's goal horn ready, so the first goal does not have to wait for the disk.
func learn_horn(kit: TeamData) -> void:
	if kit.rink.horn not in _sounds:
		_sounds[kit.rink.horn] = [load(kit.rink.horn) as AudioStream]


## A name from the lists above, or the file of a horn. Loudness is 0 to 1. With a place, it comes from there.
func play(sound: String, loudness: float = 1.0, pitch_spread: float = 0.05, at := Vector3.INF, slower: float = 1.0) -> void:
	if outdoors and sound in STANDS:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if loudness < 0.03 or now - _last_played.get(sound, -1.0) < REPEAT_GAP:
		return
	_last_played[sound] = now
	if sound not in _sounds:
		_sounds[sound] = [load(sound) as AudioStream]
	# Never the same take twice running.
	var takes: Array = _sounds[sound]
	var take: int = (_last_take.get(sound, 0) + randi_range(1, maxi(takes.size() - 1, 1))) % takes.size()
	_last_take[sound] = take
	var volume: float = linear_to_db(clampf(loudness, 0.0, 1.0))
	var pitch: float = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread) * slower
	if at.is_finite():
		var placed: AudioStreamPlayer3D = _on_ice[_next_on_ice]
		_next_on_ice = (_next_on_ice + 1) % VOICES
		placed.stream = takes[take]
		placed.position = at
		placed.volume_db = volume
		placed.pitch_scale = pitch
		placed.play()
		return
	var voice: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = takes[take]
	voice.bus = &"Crowd" if sound in STANDS else &"Master"
	voice.volume_db = volume
	voice.pitch_scale = pitch
	voice.play()


## The same moment again, slow and quiet. No crowd: they saw it already.
func on_replay(e: SimEvent) -> void:
	match e.type:
		SimEvent.SHOT:
			play("shot" if e.detail == "wrist" else "slap", 0.4, 0.04, e.pos, 0.7)
		SimEvent.HIT:
			play("hit_big" if e.flattened() else "hit", 0.75, 0.04, e.pos, 0.6)
		SimEvent.GLASS_BREAK:
			play("shatter", 0.75, 0.04, e.pos, 0.6)
		SimEvent.POST:
			play("post", 0.5, 0.02, e.pos, 0.8)
		SimEvent.GOAL, SimEvent.GOALIE_DOWN:
			play("net", 0.7, 0.04, e.pos, 0.7)


func on_event(e: SimEvent, our_team: int) -> void:
	match e.type:
		SimEvent.PASS:
			play("pass", 0.55, 0.05, e.pos)
		SimEvent.CALL:
			play("stick", 0.6, 0.06, e.pos)
		SimEvent.PASS_DONE:
			play("catch", 0.6, 0.05, e.pos)
		SimEvent.PICKUP, SimEvent.GOALIE_HOLD:
			play("catch", 0.3, 0.05, e.pos)
		SimEvent.TOUCH:
			play("stick", 0.25 + _by_power(e.power, 8.0, 30.0) * 0.4, 0.08, e.pos)
		SimEvent.BODY:
			play("pad", 0.15 + _by_power(e.power, 5.0, 25.0) * 0.5, 0.08, e.pos)
		SimEvent.SHOT:
			play("shot" if e.detail == "wrist" else "slap", 0.75 if e.detail == "wrist" else 0.98, 0.04, e.pos)
			if e.detail == "mega":
				play("mega", 1.0, 0.03)
				react("ooh", 0.7)
		SimEvent.POWER_READY:
			if e.team == our_team:
				play("power_ready", 0.6, 0.0)
		SimEvent.POWER:
			play("power", 0.8, 0.02)
		SimEvent.BOARDS:
			play("boards", _by_power(e.power, 1.5, 20.0) * 0.85, 0.06, e.pos)
		SimEvent.GLASS:
			play("glass", _by_power(e.power, 1.5, 20.0) * 0.85, 0.06, e.pos)
		SimEvent.POST:
			play("post", 0.35 + _by_power(e.power, 2.0, 20.0) * 0.6, 0.03, e.pos)
			react("ooh", 0.6)
		SimEvent.NET:
			play("net", _by_power(e.power, 1.0, 15.0) * 0.7, 0.05, e.pos)
		SimEvent.SAVE, SimEvent.GOALIE_TOUCH:
			play("glove" if e.detail == "glove" else "pad", 0.2 + _by_power(e.power, 1.0, 22.0) * 0.7, 0.05, e.pos)
			if e.type == SimEvent.SAVE and e.power > 15.0:
				react("ooh", 0.45)
		SimEvent.HIT:
			play("hit_big" if e.flattened() else "hit", 1.0 if e.flattened() else 0.75, 0.05, e.pos)
			if e.flattened():
				react("ooh", 0.9 if e.detail == "smash" else 0.55)
			if e.detail == "smash":
				play("clatter", 0.5, 0.05, e.pos)
		SimEvent.FIGHT_START:
			react("cheer", 0.7)
		SimEvent.PUNCH:
			if e.detail == "landed":
				play("punch", 0.6 + _by_power(e.power, 0.03, 0.18) * 0.4, 0.08, e.pos)
				react("ooh", 0.35)
			else:
				play("hit", 0.35, 0.1, e.pos)
		SimEvent.FIGHT_OVER:
			play("whistle", 0.8)
			react("cheer" if e.team == our_team else "groan", 0.9)
		SimEvent.GLASS_BREAK:
			play("shatter", 1.0, 0.04, e.pos)
			react("ooh", 0.9)
		SimEvent.OVER_BOARDS:
			play("boards", 0.9, 0.06, e.pos)
			react("ooh", 0.9)
		SimEvent.GOALIE_DOWN:
			play("hit_big", 0.9, 0.05, e.pos)
			play("net", 0.8, 0.05, e.pos)
			react("ooh", 0.8)
		SimEvent.GOOFY:
			if e.detail == Goofy.FAN_DOWN:
				play("hit_big", 1.0, 0.05, e.pos)
				react("ooh", 0.8)
				react("cheer", 0.8)
		SimEvent.STICK_LOST:
			play("clatter", 0.45, 0.08, e.pos)
		SimEvent.STICK_FOUND:
			play("stick", 0.5, 0.05, e.pos)
		SimEvent.INJURY:
			play("groan", 0.6)
		SimEvent.BUMP:
			play("hit", _by_power(e.power, 3.0, 11.0) * 0.55, 0.05, e.pos)
		SimEvent.POKE, SimEvent.STICK_LIFT:
			play("stick", 0.9 if e.detail == "slash" else 0.6 if e.detail == "won" else 0.35, 0.05, e.pos)
		SimEvent.HARD_STOP:
			play("stop", _by_power(e.power, 2.0, 10.0) * 0.45, 0.06, e.pos)
		SimEvent.FREEZE, SimEvent.WHISTLE:
			play("whistle", 0.6, 0.01)
		SimEvent.REF_WRONG:
			# Loudest when it is their own team that pays for it.
			react("boo", 1.0 if e.team != 1 - our_team else 0.55)
		SimEvent.REF_MISSED:
			react("boo", 0.7 if e.team != our_team else 0.35)
		SimEvent.REF_HIT:
			play("hit_big", 1.0, 0.05, e.pos)
			react("ooh", 0.8)
		SimEvent.REF_DOWN:
			play("hit_big", 1.0, 0.05, e.pos)
			react("ooh", 0.9)
			react("cheer", 0.6)
		SimEvent.FACEOFF_DROP:
			play("drop", 0.8, 0.05, e.pos)
		SimEvent.FACEOFF_WON:
			play("stick", 0.6, 0.05, e.pos)
		SimEvent.GOAL:
			if e.team == our_team:
				_excitement = 1.0
				_hold = 4.0
				if not outdoors:
					play(League.team(our_team).rink.horn, 1.0, 0.0)
				play("cheer", 1.0)
			else:
				_excitement = 0.1
				if not outdoors:
					play("buzzer", 0.4, 0.0)
				play("groan", 0.9)
		SimEvent.PERIOD_END:
			play("end_horn", 0.9, 0.0)
			play("cheer", 0.5)
			_horn_at = Time.get_ticks_msec()
		SimEvent.GAME_END:
			# The end of the last period had its own a moment ago.
			if Time.get_ticks_msec() - _horn_at > HORN_AGAIN:
				play("end_horn", 0.9, 0.0)
			play("cheer", 0.8)


func react(sound: String, loudness: float) -> void:
	play(sound, loudness, 0.08)
	_excitement = minf(_excitement + 0.35, 1.0)


static func _by_power(power: float, low: float, high: float) -> float:
	return clampf(inverse_lerp(low, high, power), 0.0, 1.0)
