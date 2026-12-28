class_name Jukebox
extends Node
## The music. Behind the menus a playlist in a new order every time. In the arena a loud
## piece of a song whenever play stops, gone the moment the puck drops.

## A new song has begun behind the menus.
signal song_changed(song: Song)

const MENU_LOUD: float = -4.0
const ARENA_LOUD: float = -4.0
const GOAL_LOUD: float = -3.0
## Seconds until the music has faded in or out behind the menus, and at the drop of the puck.
const FADE: float = 0.7
const DROP_FADE: float = 0.12
## Seconds after each before the song starts. The horn or the crowd goes first.
const AFTER_WHISTLE: float = 0.7
const AFTER_PERIOD: float = 1.6
const AFTER_OUR_GOAL: float = 4.2
const AFTER_THEIR_GOAL: float = 4.5
const NEVER: float = -1.0

var book: SongBook
var now: Song
## 0 to 1.
var level: float = 0.7:
	set(value):
		level = value
		var bus: int = AudioServer.get_bus_index(&"Music")
		if bus >= 0:
			AudioServer.set_bus_mute(bus, value <= 0.0)
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value / 0.7, 0.001)))

var _menu: AudioStreamPlayer
var _arena: AudioStreamPlayer
var _menu_order: Shuffle
var _arena_order: Shuffle
var _menu_gain: float = 0.0
var _arena_gain: float = 0.0
var _arena_loud: float = ARENA_LOUD
## Seconds until the arena's next song, or NEVER, and whether it is the goal song.
var _wait: float = NEVER
var _wait_goal: bool = false
var _cut: bool = false
var _on: bool = false
## Held on to, so that no whistle has to wait for the disk.
var _kept: Array[AudioStream] = []


func _ready() -> void:
	_add_bus(&"Music", &"Master")
	if AudioServer.get_bus_index(&"Arena") < 0:
		_add_bus(&"Arena", &"Music")
		# It comes out of the speakers under the roof.
		var hall := AudioEffectReverb.new()
		hall.room_size = 0.75
		hall.damping = 0.6
		hall.wet = 0.16
		hall.dry = 0.9
		AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Arena"), hall)
	book = SongBook.read()
	_menu_order = Shuffle.new(book.menu.size())
	_arena_order = Shuffle.new(book.stoppage.size())
	for song: Song in book.stoppage:
		_kept.append(song.stream())
	_kept.append(book.goal.stream())
	_menu = AudioStreamPlayer.new()
	_menu.bus = &"Music"
	_menu.finished.connect(skip)
	add_child(_menu)
	_arena = AudioStreamPlayer.new()
	_arena.bus = &"Arena"
	_arena.finished.connect(func() -> void: _wait = 0.0)
	add_child(_arena)


static func _add_bus(title: StringName, into: StringName) -> void:
	if AudioServer.get_bus_index(title) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, title)
	AudioServer.set_bus_send(AudioServer.bus_count - 1, into)


## The next song behind the menus.
func skip() -> void:
	now = book.menu[_menu_order.next()]
	_menu.stream = now.stream()
	_menu.play()
	song_changed.emit(now)


## Once every drawn frame. dt is in real seconds, also in slow motion. sim is null without
## a real match, such as in a practice.
func follow(sim: MatchSim, in_menu: bool, dt: float) -> void:
	if in_menu and now == null:
		skip()
	_menu_gain = move_toward(_menu_gain, 1.0 if in_menu else 0.0, dt / FADE)
	_menu.stream_paused = _menu_gain <= 0.0
	_menu.volume_db = MENU_LOUD + linear_to_db(maxf(_menu_gain, 0.001))
	if sim == null or sim.phase == MatchSim.Phase.PLAY or sim.phase == MatchSim.Phase.FIGHT:
		_wait = NEVER
		_cut = true
	# A pause stops the arena's song where it is, and it goes on from there.
	_arena.stream_paused = in_menu and not _cut
	if _arena.stream_paused:
		return
	if _wait >= 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_blast()
	if _cut:
		_arena_gain = move_toward(_arena_gain, 0.0, dt / DROP_FADE)
		if _arena_gain <= 0.0 and _on:
			_stop()
	_arena.volume_db = _arena_loud + linear_to_db(maxf(_arena_gain, 0.001))


## A match is about to begin: music while they line up.
func open_match() -> void:
	silence()
	_ask(0.4)


## No arena music, at once.
func silence() -> void:
	_wait = NEVER
	_cut = true
	_arena_gain = 0.0
	_stop()


func _stop() -> void:
	_on = false
	_arena.stop()


func on_event(e: SimEvent, our_team: int) -> void:
	match e.type:
		SimEvent.FREEZE, SimEvent.WHISTLE:
			if not is_blasting():
				_ask(AFTER_WHISTLE)
		SimEvent.PERIOD_END:
			_ask(AFTER_PERIOD)
		SimEvent.GOAL:
			_ask(AFTER_OUR_GOAL if e.team == our_team else AFTER_THEIR_GOAL, e.team == our_team)


## The arena has a song on.
func is_blasting() -> bool:
	return _on and not _cut


func _ask(seconds: float, goal_song: bool = false) -> void:
	# A whistle right after a goal does not take the goal's song away.
	if _wait >= 0.0 and _wait_goal and not goal_song:
		return
	_wait = maxf(seconds, 0.001)
	_wait_goal = goal_song


func _blast() -> void:
	_wait = NEVER
	_cut = false
	var song: Song = book.goal if _wait_goal else book.stoppage[_arena_order.next()]
	_arena_loud = GOAL_LOUD if _wait_goal else ARENA_LOUD
	_wait_goal = false
	_arena_gain = 1.0
	_arena.stream = song.stream()
	_on = true
	# The tests have no tree to play in.
	if _arena.is_inside_tree():
		_arena.play(song.starts[randi() % song.starts.size()] if not song.starts.is_empty() else 0.0)
