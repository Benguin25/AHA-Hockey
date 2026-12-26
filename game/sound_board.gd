class_name SoundBoard
extends Node
## Turns sim events into sound. Everything in assets/audio is made by
## tools/make_sounds.py.

const FOLDER := "res://assets/audio/"
const NAMES: Array[String] = [
	"pass", "catch", "shot", "slap", "stick", "boards", "glass", "post", "net", "pad", "glove",
	"hit", "hit_big", "stop", "stride", "whistle", "drop", "horn", "buzzer", "cheer", "ooh", "groan", "click"]
const VOICES: int = 20
## The same sound again sooner than this is skipped, so a puck scraping along
## the boards does not machine-gun.
const REPEAT_GAP: float = 0.07
const CROWD_QUIET: float = -23.0
const CROWD_LOUD: float = -14.0

var _sounds: Dictionary[String, AudioStream] = {}
var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0
var _last_played: Dictionary[String, float] = {}
var _crowd: AudioStreamPlayer
## 0 calm to 1 on their feet.
var _excitement: float = 0.0


func _ready() -> void:
	# Horn, cheer and a big hit at once must not crackle.
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for sound: String in NAMES:
		_sounds[sound] = load(FOLDER + sound + ".wav") as AudioStream
	for i: int in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	_crowd = AudioStreamPlayer.new()
	add_child(_crowd)
	var hum: AudioStreamWAV = load(FOLDER + "crowd.wav") as AudioStreamWAV
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_begin = 0
	hum.loop_end = int(hum.get_length() * hum.mix_rate)
	_crowd.stream = hum
	_crowd.volume_db = CROWD_QUIET
	_crowd.play()


## 0 is silent, 1 is full.
static func set_volume(level: float) -> void:
	AudioServer.set_bus_mute(0, level <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(level, 0.001)))


## The crowd gets louder as the puck gets close to a net.
func follow_play(sim: MatchSim, dt: float) -> void:
	var depth: float = absf(sim.puck.pos.z) / sim.rink.goal_line_z()
	var target: float = smoothstep(0.55, 1.0, depth) * 0.6 if sim.phase == MatchSim.Phase.PLAY else 0.15
	_excitement = lerpf(_excitement, target, 1.0 - exp(-1.5 * dt))
	_crowd.volume_db = lerpf(CROWD_QUIET, CROWD_LOUD, clampf(_excitement, 0.0, 1.0))


## Loudness is 0 to 1.
func play(sound: String, loudness: float = 1.0, pitch_spread: float = 0.05) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if loudness < 0.03 or now - _last_played.get(sound, -1.0) < REPEAT_GAP:
		return
	_last_played[sound] = now
	var voice: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _sounds[sound]
	voice.volume_db = linear_to_db(clampf(loudness, 0.0, 1.0))
	voice.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	voice.play()


func on_event(e: SimEvent, our_team: int) -> void:
	match e.type:
		SimEvent.PASS:
			play("pass", 0.55)
		SimEvent.PASS_DONE:
			play("catch", 0.6)
		SimEvent.PICKUP:
			play("catch", 0.3)
		SimEvent.SHOT:
			play("shot" if e.detail == "wrist" else "slap", 0.75 if e.detail == "wrist" else 0.95)
		SimEvent.BOARDS:
			play("boards", _by_power(e.power, 1.5, 20.0) * 0.8)
		SimEvent.GLASS:
			play("glass", _by_power(e.power, 1.5, 20.0) * 0.8)
		SimEvent.POST:
			play("post", 0.35 + _by_power(e.power, 2.0, 20.0) * 0.6, 0.03)
			_react("ooh", 0.5)
		SimEvent.NET:
			play("net", _by_power(e.power, 1.0, 15.0) * 0.7)
		SimEvent.SAVE, SimEvent.GOALIE_TOUCH:
			play("glove" if e.detail == "glove" else "pad", 0.2 + _by_power(e.power, 1.0, 22.0) * 0.7)
			if e.type == SimEvent.SAVE and e.power > 15.0:
				_react("ooh", 0.35)
		SimEvent.HIT:
			play("hit_big" if e.detail == "down" else "hit", 0.95 if e.detail == "down" else 0.7)
			if e.detail == "down":
				_react("ooh", 0.5)
		SimEvent.BUMP:
			play("hit", _by_power(e.power, 3.0, 11.0) * 0.55)
		SimEvent.POKE, SimEvent.STICK_LIFT:
			play("stick", 0.6 if e.detail == "won" else 0.35)
		SimEvent.HARD_STOP:
			play("stop", _by_power(e.power, 2.0, 10.0) * 0.4)
		SimEvent.FREEZE, SimEvent.WHISTLE:
			play("whistle", 0.6, 0.01)
		SimEvent.FACEOFF_DROP:
			play("drop", 0.8)
		SimEvent.FACEOFF_WON:
			play("stick", 0.6)
		SimEvent.GOAL:
			_excitement = 1.0
			if e.team == our_team:
				play("horn", 0.8, 0.0)
				play("cheer", 0.9)
			else:
				play("buzzer", 0.4, 0.0)
				play("groan", 0.9)
		SimEvent.PERIOD_END:
			play("buzzer", 0.8, 0.0)


func _react(sound: String, loudness: float) -> void:
	play(sound, loudness, 0.08)
	_excitement = minf(_excitement + 0.3, 1.0)


static func _by_power(power: float, low: float, high: float) -> float:
	return clampf(inverse_lerp(low, high, power), 0.0, 1.0)
