extends TestCase
## The playlist, the songs, and when the arena plays one.


func test_shuffle_plays_all_and_never_one_twice_running() -> void:
	var order := Shuffle.new(6)
	var last: int = -1
	for round: int in 30:
		var seen: Dictionary[int, bool] = {}
		for i: int in 6:
			var which: int = order.next()
			check(which != last, "%d came twice running" % which)
			last = which
			seen[which] = true
		check(seen.size() == 6, "a round played %d of 6 songs" % seen.size())


func test_every_song_loads_and_is_credited() -> void:
	var book: SongBook = SongBook.read()
	check(book.menu.size() >= 8 and book.stoppage.size() >= 4 and book.goal != null, "songs are missing")
	for song: Song in book.all():
		var stream: AudioStream = song.stream()
		check(stream != null and stream.get_length() > 30.0, song.title + " does not load")
		check(song.title != "" and song.artist != "" and song.licence.begins_with("CC BY"), song.file + " has no credit")
		for at: float in song.starts:
			check(at < stream.get_length() - 15.0, song.title + " starts too near its end")


## Seconds of it, at 60 frames each.
func _run(box: Jukebox, sim: MatchSim, seconds: float, in_menu: bool = false) -> void:
	for i: int in roundi(seconds * 60.0):
		box.follow(sim, in_menu, 1.0 / 60.0)


func _event(type: StringName) -> SimEvent:
	return SimEvent.new(type, 0, Vector3.ZERO, 0, 12.0, "", 0, 3)


func test_music_only_while_play_is_stopped() -> void:
	var box := Jukebox.new()
	box._ready()
	var sim: MatchSim = match_sim(3)
	sim.phase = MatchSim.Phase.PLAY
	_run(box, sim, 2.0)
	check(not box.is_blasting(), "music during play")
	sim.phase = MatchSim.Phase.DEAD
	box.on_event(_event(SimEvent.WHISTLE), 0)
	_run(box, sim, Jukebox.AFTER_WHISTLE + 0.1)
	check(box.is_blasting(), "no music after a whistle")
	sim.phase = MatchSim.Phase.PLAY
	_run(box, sim, Jukebox.DROP_FADE + 0.05)
	check(not box.is_blasting(), "music goes on after the puck dropped")
	# A goal by us, and the whistle of the referee right after.
	sim.phase = MatchSim.Phase.DEAD
	box.on_event(_event(SimEvent.GOAL), 0)
	box.on_event(_event(SimEvent.WHISTLE), 0)
	_run(box, sim, Jukebox.AFTER_OUR_GOAL + 0.1)
	check(box.is_blasting() and box._arena.stream == box.book.goal.stream(), "not the goal song after a goal")
	box.free()
