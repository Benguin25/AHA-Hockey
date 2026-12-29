class_name Friend
extends RefCounted
## Somebody you have a code from, or who has yours. Kept on this PC only: see FriendBook.

## GUEST is in somebody else's lobby or game. HOSTING is a game of his own that others can join.
enum Doing { MENU, PLAYING, LOBBY, GUEST, HOSTING }

## From his code. It says who he is, and without it he would not let us in.
var key: int = 0
var name: String = ""
var club: int = 0
var addresses := PackedStringArray()
var port: int = 0
## Played with once, so he stays on the list.
var kept: bool = false

## The line to him, or null while he is offline.
var line: Transport
var met_at: float = 0.0
var doing: Doing = Doing.MENU
## How many are in his lobby or game.
var people: int = 0
## The game we play with him over that line, or null.
var room: Phone.Room
## We invited him, or asked to join him, and he has not answered.
var invited: bool = false
var asked: bool = false
## His line broke in the middle of something, so he is called often until then (ms).
var missed_until: float = 0.0
var next_call: float = 0.0


func _init(p_key: int = 0) -> void:
	key = p_key


func title() -> String:
	return name if name != "" else "Your friend"


func is_on() -> bool:
	return line != null


## He has a lobby or a game with room for one more.
func can_be_joined() -> bool:
	return is_on() and doing in [Doing.LOBBY, Doing.HOSTING] and people < Link.MOST_PEOPLE


## For the list.
func words() -> String:
	if not is_on():
		return "Offline"
	match doing:
		Doing.PLAYING:
			return "In a game"
		Doing.LOBBY:
			return "In a lobby, %d of %d" % [people, Link.MOST_PEOPLE]
		Doing.GUEST:
			return "Playing with friends"
		Doing.HOSTING:
			return "Hosting a game, %d of %d" % [people, Link.MOST_PEOPLE]
	return "In the menu"


func take(invite: Invite) -> void:
	key = invite.code
	addresses = invite.addresses
	port = invite.port
