class_name ProStories
extends RefCounted
## What happens to your pro between games. Each has a few answers, and an answer moves the
## coach, the teammates or the fans, or gives points. "when" is: any, won, lost, hot (good
## grades), cold (bad ones), benched (last line) or star (first line).

const ALL: Array[Dictionary] = [
	{"id": "mascot", "when": "any", "title": "The mascot challenges you", "text": "The team mascot says he can beat you in a dance-off at centre ice. He has been practising.", "answers": [
		["Dance your heart out", "You lose, badly, to a man in a foam head. The fans adore you.", {"fans": 6, "coach": -2}],
		["Decline politely", "The mascot looks sad. It's hard to tell, the face doesn't move.", {"coach": 2, "fans": -2}],
		["Check him into the boards", "The crowd gasps, then roars. HR would like a word.", {"fans": 3, "mates": 3, "coach": -4}]]},
	{"id": "reporter_diet", "when": "any", "title": "Question from the press", "text": "\"What's the secret to your game?\" asks a reporter holding a sandwich.", "answers": [
		["\"Hard work and good teammates\"", "The most hockey answer ever given. The room loves it.", {"mates": 4}],
		["\"That sandwich\"", "The sandwich shop calls. You are now the face of the Number 6.", {"fans": 5}],
		["\"The coach's system\"", "The coach prints the article and puts it on the fridge.", {"coach": 4, "mates": -2}]]},
	{"id": "skates", "when": "any", "title": "Someone filled your skates with pudding", "text": "It's butterscotch. The whole room is pretending to tie their laces.", "answers": [
		["Laugh and eat some", "\"He's one of us,\" somebody whispers.", {"mates": 6}],
		["Plan your revenge", "Two days later, every stick in the room is glued to the ceiling.", {"mates": 4, "coach": -3}],
		["Tell the coach", "The coach nods. The room goes very quiet.", {"coach": 3, "mates": -6}]]},
	{"id": "early", "when": "any", "title": "5 a.m. ice time", "text": "The rink manager offers you the ice before sunrise. It's cold and the zamboni guy sings.", "answers": [
		["Take it", "You work on your shot to the sound of zamboni opera.", {"points": 4, "mates": -1}],
		["Bring the team", "Half of them come. One of them is asleep standing up.", {"mates": 4, "points": 2}],
		["Sleep in", "Best sleep of your life.", {"fans": 1}]]},
	{"id": "lost_bus", "when": "lost", "title": "A quiet bus ride", "text": "Nobody has said a word since the loss. Somebody's stomach growls.", "answers": [
		["Give a speech", "You run out of speech halfway through, but they get the idea.", {"mates": 4, "coach": 2}],
		["Buy everyone tacos", "Morale is restored for $84.", {"mates": 6}],
		["Watch video of the game", "You find three mistakes, two of them yours.", {"points": 3, "coach": 2}]]},
	{"id": "lost_blame", "when": "lost", "title": "\"Whose fault was that?\"", "text": "The reporter's microphone is so close you could bite it.", "answers": [
		["\"Mine\"", "The room respects it. So does the coach.", {"coach": 4, "mates": 3, "fans": -2}],
		["\"The puck's\"", "It trends for two days.", {"fans": 6, "coach": -3}],
		["\"Ask our goalie\"", "Your goalie reads the paper. Your goalie is bigger than you.", {"mates": -7, "fans": 2}]]},
	{"id": "won_party", "when": "won", "title": "Big win, big night", "text": "The boys are going for wings. Curfew is in an hour.", "answers": [
		["Go for wings", "You eat 41 of them. They put your photo on the wall.", {"mates": 5, "coach": -3}],
		["Go home and stretch", "The coach hears about it. The coach hears about everything.", {"coach": 4, "mates": -2}],
		["Bring the wings to the rink", "Everybody wins, except the carpet.", {"mates": 3, "coach": 1}]]},
	{"id": "won_quote", "when": "won", "title": "The other team is talking", "text": "Their captain says your win was \"lucky\" and your haircut \"worse than the score\".", "answers": [
		["Say nothing", "Classy. Boring, but classy.", {"coach": 3}],
		["\"Our luck scores a lot\"", "It's on a T-shirt by Friday.", {"fans": 6, "coach": -2}],
		["Get the same haircut for everyone", "The team photo is a disaster, and you all love it.", {"mates": 6, "fans": 2, "coach": -2}]]},
	{"id": "hot_cereal", "when": "hot", "title": "Your own cereal", "text": "A company wants your face on a box. It's called Puck O's and it tastes like cardboard.", "answers": [
		["Sign", "Kids everywhere are chewing sadly and cheering for you.", {"fans": 8, "mates": -2}],
		["Only if the whole team is on it", "The box is very crowded. The room is very happy.", {"mates": 6, "fans": 3}],
		["Stay focused", "\"That's what I like to hear,\" says the coach, eating Puck O's.", {"coach": 4, "points": 2}]]},
	{"id": "hot_song", "when": "hot", "title": "The fans wrote you a song", "text": "It has nine verses and rhymes your name with \"garbage can\". It's a compliment, apparently.", "answers": [
		["Sing along", "You don't know the words. Nobody does. It's perfect.", {"fans": 7}],
		["Throw them your stick", "They catch it. Now you need a stick.", {"fans": 5, "coach": -1}],
		["Point at your linemates", "They blush under their visors.", {"mates": 5, "fans": 2}]]},
	{"id": "cold_stick", "when": "cold", "title": "Is it the stick?", "text": "Nothing is going in. The equipment man offers you a \"magic\" stick from the back room.", "answers": [
		["Take the magic stick", "It smells of fish. You believe in it anyway.", {"points": 3, "fans": 2}],
		["Stay late and work on it", "Two hundred pucks later, your hands hurt and your shot doesn't.", {"points": 5, "mates": -1}],
		["Ask the veterans for help", "They show you tricks, and one card game you lose.", {"mates": 5, "points": 2}]]},
	{"id": "cold_coach", "when": "cold", "title": "The coach wants to see you", "text": "The office has one chair. He's in it.", "answers": [
		["\"I'll be better\"", "He nods for eleven seconds. You count them.", {"coach": 5}],
		["\"Give me more ice\"", "\"Earn it,\" he says, and points at the door with a pen.", {"coach": -3, "points": 2}],
		["Bring him a coffee", "It's the right order. How did you know?", {"coach": 4, "mates": -2}]]},
	{"id": "benched_swap", "when": "benched", "title": "Stuck on the last line", "text": "A teammate says you should tell the press you deserve more ice.", "answers": [
		["Tell the press", "The headline is bigger than your ice time.", {"fans": 5, "coach": -6}],
		["Tell the coach", "He writes something down. It might be a grocery list.", {"coach": 2}],
		["Outwork everybody", "You're the last one off the ice all week.", {"points": 4, "coach": 3, "mates": -1}]]},
	{"id": "benched_job", "when": "benched", "title": "The water bottles", "text": "The water boy is off sick. Everybody is looking at the rookie.", "answers": [
		["Do it with style", "You toss them behind your back. Two of them land.", {"mates": 5, "fans": 1}],
		["Refuse", "It's a dry practice. Everybody remembers it.", {"mates": -5}],
		["Do it and take notes", "From the bench you see everything the defense does wrong.", {"points": 3, "mates": 2}]]},
	{"id": "star_letter", "when": "star", "title": "A letter from a small fan", "text": "\"Dear player, you are my third favourite. How do I get good?\"", "answers": [
		["Write back", "Four pages, with diagrams. You're now their second favourite.", {"fans": 5}],
		["Invite them to practice", "They beat your goalie glove side. Twice.", {"fans": 7, "mates": -1}],
		["Find out who's first", "It's the zamboni guy. Fair enough.", {"mates": 3, "fans": 2}]]},
	{"id": "star_captain", "when": "star", "title": "The veterans want a word", "text": "\"You're one of the leaders now,\" they say. \"Leaders pay for dinner.\"", "answers": [
		["Pay for dinner", "Somebody orders lobster for the table. And for the next table.", {"mates": 7}],
		["Split it", "There's an argument over who had the extra fries.", {"mates": 1, "coach": 1}],
		["Cook for them", "Three people get sick, but it's the thought that counts.", {"mates": 4, "fans": 3, "coach": -2}]]},
	{"id": "goose", "when": "any", "title": "There's a goose on the ice", "text": "Practice has stopped. It hisses at the coach. Nobody knows how it got in.", "answers": [
		["Guide it out gently", "You and the goose share a look. It leaves.", {"coach": 4, "fans": 2}],
		["Pass it the puck", "It gets the puck past two defenders.", {"mates": 4, "fans": 4, "coach": -2}],
		["Back away", "Smart. The coach was not so smart.", {"mates": 2, "coach": -1}]]},
	{"id": "podcast", "when": "any", "title": "Your teammate's podcast", "text": "He has eleven listeners, and nine are his family. He wants you on it.", "answers": [
		["Tell your best story", "Now it has forty thousand listeners. He cries on air.", {"fans": 6, "mates": 4, "coach": -2}],
		["Talk about defense for an hour", "The coach is one of the eleven listeners.", {"coach": 5, "fans": -3}],
		["\"I'm busy that day\"", "\"I didn't say which day,\" he says.", {"mates": -4, "points": 2}]]},
	{"id": "lucky_socks", "when": "won", "title": "The lucky socks", "text": "You haven't washed them since the win. The room has noticed. The street has noticed.", "answers": [
		["Keep wearing them", "You can't argue with results. People try, from a distance.", {"fans": 4, "mates": -3}],
		["Wash them", "You're a hero in the locker room.", {"mates": 5}],
		["Auction them for charity", "Somebody pays real money. Nobody asks why.", {"fans": 6, "mates": 1}]]},
	{"id": "video_game", "when": "any", "title": "You're in a video game", "text": "Your speed rating is 61. The developers would like to hear your thoughts.", "answers": [
		["Demand a race", "You win against a developer. He's 58 and in sandals.", {"fans": 5}],
		["Use it as fuel", "You do sprints until the lights go out.", {"points": 5}],
		["Play as your goalie instead", "He's touched. He's also a 90.", {"mates": 5}]]},
]


## Everything that fits how it is going and has not come up lately.
static func fitting(moods: Array[String], seen: Array[String]) -> Array[Dictionary]:
	var fits: Array[Dictionary] = ALL.filter(func(story: Dictionary) -> bool: return story["when"] in moods and story["id"] not in seen)
	return fits if not fits.is_empty() else ALL.filter(func(story: Dictionary) -> bool: return story["when"] in moods)
