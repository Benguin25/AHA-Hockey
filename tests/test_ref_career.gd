extends "res://tests/test_case.gd"
## Your way up as a referee, and down again.


func _game(career: RefCareer, percent: int) -> RefCareer.News:
	var done := RefCareer.Done.new()
	done.clubs = career.job().clubs
	done.percent = percent
	return career.finish(done)


func test_good_games_take_you_to_the_final() -> void:
	var career: RefCareer = RefCareer.begin(Whistle.Style.SKATE, true, 3)
	var seen: Array[int] = []
	for i: int in 40:
		if career.step not in seen:
			seen.append(career.step)
		if _game(career, 90) == RefCareer.News.FINAL:
			break
	check(seen.size() == RefCareer.STEPS.size() and seen.max() == RefCareer.STEPS.size() - 1, "every step once: %s" % str(seen))
	check(career.finals == 1 and career.step == RefCareer.HOME_STEP, "after the final he is back in the league")


func test_bad_games_drop_you_then_fire_you() -> void:
	var career: RefCareer = RefCareer.begin(Whistle.Style.ASK, false, 3)
	career.step = 2
	var news: Array[RefCareer.News] = []
	for i: int in career.tuning.bad_to_fire:
		news.append(_game(career, 10))
	check(RefCareer.News.DOWN in news and career.step < 2, "he drops down")
	check(news[-1] == RefCareer.News.FIRED and career.fired, "and is fired")
	career = RefCareer.begin(Whistle.Style.ASK, false, 3)
	for i: int in 30:
		check(_game(career, 60) == RefCareer.News.NOTHING, "an ordinary game changes nothing")


func test_the_next_game_stays_the_same() -> void:
	var career: RefCareer = RefCareer.begin(Whistle.Style.SKATE, true, 8)
	for i: int in 20:
		var job: RefCareer.Job = career.job()
		check(job.clubs == career.job().clubs and job.clubs.x != job.clubs.y, "one game, two teams")
		_game(career, 90)


func test_it_is_kept() -> void:
	var file: String = "user://test_ref.cfg"
	var career: RefCareer = RefCareer.begin(Whistle.Style.ASK, false, 8)
	_game(career, 90)
	_game(career, 20)
	career.write(file)
	var back: RefCareer = RefCareer.read(file)
	check(back != null and back.style == career.style and back.lines == career.lines and back.step == career.step and back.strikes == 1, "the career")
	check(back != null and back.games.size() == 2 and back.games[1].percent == 20 and back.job().clubs == career.job().clubs, "and its games")
	var broken := ConfigFile.new()
	broken.load(file)
	broken.set_value("career", "step", 99)
	broken.save(file)
	check(RefCareer.read(file) == null, "a step that is not there")
	DirAccess.remove_absolute(file)
