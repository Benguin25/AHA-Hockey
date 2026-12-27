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


## In a career his goals and assists are known, and the story has to show just those.
func test_story_fits_what_the_pro_did() -> void:
	var him := CreatedPlayer.new()
	him.name = "TESTY"
	var pro: ProCareer = ProCareer.begin(him, ProLines.Position.WING, 5, 82, 8)
	pro.sim_game()
	var points: int = 0
	for i: int in 60:
		pro.cards.clear()
		if pro.closed or pro.season.next_game() == null:
			break
		var game: Season.Game = pro.season.next_game()
		var sides: League.Matchup = pro.matchup()
		var his := SimStory.Pro.new()
		his.side = 0 if game.clubs.x == pro.club else 1
		his.man = pro.place_on(sides.squad(0))
		pro.player.skills.fill(95)
		pro.sim_game()
		his.goals = pro.last["goals"]
		his.assists = pro.last["assists"]
		var kits: Array[TeamData] = [sides.squad(his.side), sides.squad(1 - his.side)]
		var goals: int = 0
		var assists: int = 0
		var score := Vector2i.ZERO
		for it: SimStory.Moment in SimStory.of(game, 0, kits, his).moments:
			if it.kind == SimStory.Kind.GOAL:
				score[it.side] += 1
				goals += int(it.who == him.name)
				assists += it.helpers.count(him.name)
				check(it.who not in it.helpers, "he helped himself")
		check(score == game.score, "%s goals told, %s scored" % [score, game.score])
		check(goals == his.goals and assists == his.assists, "%d and %d told, %d and %d counted" % [goals, assists, his.goals, his.assists])
		points += goals + assists
	check(points > 5, "he never did anything, so this tested nothing")


func test_clock_counts_down() -> void:
	check(SimStory.clock_words(0.0) == "20:00", SimStory.clock_words(0.0))
	check(SimStory.clock_words(20.5) == "19:30", SimStory.clock_words(20.5))
	check(SimStory.clock_words(61.0) == "4:00", SimStory.clock_words(61.0))
	check(SimStory.period_words(45.0) == "3rd period", SimStory.period_words(45.0))
	check(SimStory.period_words(60.5) == "Overtime", SimStory.period_words(60.5))
