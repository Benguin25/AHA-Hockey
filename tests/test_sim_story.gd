extends TestCase
## The made-up story of a skipped game has to fit its real score.


func test_story_fits_the_score() -> void:
	# Held on to, or every story loads them again.
	var clubs: Array[TeamData] = []
	for i: int in League.size():
		clubs.append(League.club(i))
	var season: Season = Season.begin(3, 82, 11)
	season.sim_games(200)
	for game: Season.Game in season.games.slice(0, 400):
		var story: SimStory = SimStory.of(game, season.year)
		var score := Vector2i.ZERO
		var last: float = 0.0
		for it: SimStory.Moment in story.moments:
			check(it.at >= last and it.at > 0.0, "moments out of order")
			last = it.at
			check(it.who != "", "nobody did it")
			if it.kind == SimStory.Kind.GOAL:
				score[it.side] += 1
				check(it.who not in it.helpers, "he helped himself")
				check(it.at <= SimStory.FULL or game.late, "an overtime goal in a normal game")
		check(score == game.score, "%s goals told, %s scored" % [score, game.score])
		check(story.ends > SimStory.FULL == game.late, "overtime is wrong")
		if game.late:
			check(story.moments.back().at == story.ends and game.clubs[story.moments.back().side] == game.winner(), "overtime did not end with the winner")
		check(SimStory.of(game, season.year).moments[0].who == story.moments[0].who, "told differently the second time")


func test_clock_counts_down() -> void:
	check(SimStory.clock_words(0.0) == "20:00", SimStory.clock_words(0.0))
	check(SimStory.clock_words(20.5) == "19:30", SimStory.clock_words(20.5))
	check(SimStory.clock_words(61.0) == "4:00", SimStory.clock_words(61.0))
	check(SimStory.period_words(45.0) == "3rd period", SimStory.period_words(45.0))
	check(SimStory.period_words(60.5) == "Overtime", SimStory.period_words(60.5))
