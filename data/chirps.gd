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


## Always the same for one hit, so everybody in an online game reads the same thing.
static func line_for(huge: bool, tick: int) -> String:
	var lines: Array[String] = HUGE if huge else BIG
	return lines[absi(hash(tick)) % lines.size()]


## Not everybody has something to say after every hit.
static func speaks(huge: bool, tick: int) -> bool:
	return huge or absi(hash(tick * 7 + 3)) % 3 == 0
