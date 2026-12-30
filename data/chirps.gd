class_name Chirps
extends RefCounted
## What somebody says to the man he has just flattened. Short: it has to fit in a bubble.

const HUGE: Array[String] = [
	"Tell your mom I said hi!", "Do you need a map?", "Somebody call his dentist!", "Goodnight, princess!", "The ice is cold, eh?",
	"That was for free!", "Welcome to my office!", "Did you drop something?", "Timber!", "Put it on my tab!",
	"I barely touched you!", "Check your pockets!", "You forgot your knees!", "Nap time!", "Keep your head up, buddy!",
	"Was that your spine?", "Want the number of that bus?", "Boop!", "Look, a bird!", "My grandma stays standing!"]
const BIG: Array[String] = [
	"Excuse me!", "Mine!", "Move it!", "Oops. Sorry!", "Wrong way, pal!", "Get up!", "Beep beep!", "Next!", "Too slow!", "Nice pass!",
	"Stay down!", "Hi there!", "Coming through!", "You're in my spot!", "Did that hurt?"]


## To the referee.
const REF: Array[String] = [
	"Are you blind?!", "Buy some glasses, ref!", "That's never a penalty!", "My dog calls it better!", "Did you swallow your whistle?", "What game are you watching?!",
	"Go back to the beer league!", "Who paid you?!", "I didn't even touch him!", "Call it both ways!", "Oh, come ON!", "Your mom says you need glasses!",
	"I want your manager!", "Zebra, please!", "You're ruining a good game!"]


## What your own four say until you change them, in the order of the celly buttons: left, up, down, right.
const YOURS: Array[String] = ["Pass it!", "Let's go!", "My bad!", "Too slow!"]
## More of them, for whoever has no keyboard.
const IDEAS: PackedStringArray = ["Nice pass!", "What a save!", "Shoot it!", "I'm open!", "Get off the ice!", "Drop the gloves!", "Go home, bud!", "Beauty!", "Wake up!", "Is that all?", "Your goalie is a sieve!", "Too easy!", "Good game!", "Hit somebody!"]
## The longest one that fits in the bubble.
const LETTERS: int = 32


## Whatever somebody typed, or sent, as one line. It may be empty.
static func clean(words: String) -> String:
	var kept: String = ""
	for letter: String in words:
		if letter.unicode_at(0) >= 32 and letter.unicode_at(0) != 127:
			kept += letter
	return kept.strip_edges().left(LETTERS).strip_edges()


static func to_the_ref(tick: int) -> String:
	return REF[absi(hash(tick)) % REF.size()]


## Always the same for one hit, so everybody in an online game reads the same thing.
static func line_for(huge: bool, tick: int) -> String:
	var lines: Array[String] = HUGE if huge else BIG
	return lines[absi(hash(tick)) % lines.size()]


## Not everybody has something to say after every hit.
static func speaks(huge: bool, tick: int) -> bool:
	return huge or absi(hash(tick * 7 + 3)) % 3 == 0
