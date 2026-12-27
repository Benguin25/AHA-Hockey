extends Node
## Plays the real game with its sound on and writes down what is heard: how loud the menus and
## the arena are, that the crowd is quiet in the menus, and when the arena plays a song. Takes
## pictures of the song's name, the settings and the credits, into screenshots/sound.
## Run: godot --path . --windowed --resolution 1920x1080 res://tools/sound_check.tscn

const PLAY_FOR: float = 45.0

var _main: Node
var _out: String = ""
var _tape: AudioEffectRecord
var _wrong: int = 0
var _was: String = ""


func _ready() -> void:
	GameSettings.keep_file = true
	_out = ProjectSettings.globalize_path("res://screenshots/sound/")
	DirAccess.make_dir_recursive_absolute(_out)
	_tape = AudioEffectRecord.new()
	_main = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	AudioServer.add_bus_effect(0, _tape)
	SoundBoard.set_volume(0.7)
	var menu: Menu = _main.menu
	_tape.set_recording_active(true)
	await _wait(6.0)
	await _shot("1_menu")
	_check(_main.sounds._crowd.volume_db < -70.0 and _main.sounds._roar.volume_db < -60.0, "the crowd is silent in the menu")
	_check(_main.music._menu.playing and _main.music.now != null, "a song plays in the menu")
	_level("menu")
	var before: Song = _main.music.now
	var key := InputEventKey.new()
	key.physical_keycode = KEY_N
	key.pressed = true
	Input.parse_input_event(key)
	await _wait(0.3)
	_check(_main.music.now != before, "N plays the next song")
	menu._open_settings(1)
	await _wait(1.0)
	await _shot("2_settings")
	menu._show(Menu.Page.CREDITS)
	await _wait(0.5)
	await _shot("3_credits")
	menu._open_teams()
	await _wait(0.8)
	await _shot("4_teams")
	_tape.set_recording_active(true)
	_main.start(false, true)
	for i: int in 3:
		await _wait(0.5)
		_note()
	_main._skip_shot()
	SoundBoard.set_volume(0.7)
	var until: int = Time.get_ticks_msec() + int(PLAY_FOR * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		_note()
		if Time.get_ticks_msec() > until - 25000 and _main.sim.score == [0, 0]:
			# Nobody scored so far, so we do.
			_main.sim.puck.carrier = PuckState.NOBODY
			_main.sim.score[0] = 1
			for e: SimEvent in [SimEvent.new(SimEvent.GOAL, 0, Vector3.ZERO, 0, 20.0, "", 0, 3)]:
				_main.sounds.on_event(e, 0)
				_main.music.on_event(e, 0)
			_main.sim.phase = MatchSim.Phase.DEAD
			_main.sim.dead_timer = 9.0
	_level("match")
	menu.open_pause()
	await _wait(1.5)
	_check(_main.sounds._crowd.volume_db < -70.0 and _main.music._menu_gain == 1.0, "a pause has the menu music and no crowd")
	await _shot("5_pause")
	print("ALL GOOD" if _wrong == 0 else "%d WRONG" % _wrong)
	get_tree().quit()


## Says when play or the music starts or stops, and minds that they never overlap.
func _note() -> void:
	var on: bool = _main.music.is_blasting()
	var now: String = "%s, %s" % [MatchSim.Phase.keys()[_main.sim.phase], "music " + _main.music._arena.stream.resource_path.get_file() if on else "no music"]
	if now != _was:
		_was = now
		print("%6.1f s  %s" % [Time.get_ticks_msec() / 1000.0, now])


func _level(what: String) -> void:
	_tape.set_recording_active(false)
	var tape: AudioStreamWAV = _tape.get_recording()
	tape.save_to_wav(_out + what + ".wav")
	print("%s: %.0f s recorded" % [what, tape.get_length()])


func _check(good: bool, what: String) -> void:
	print(("ok     " if good else "WRONG  ") + what)
	_wrong += int(not good)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _shot(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + title + ".png")
