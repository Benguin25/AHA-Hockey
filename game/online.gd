class_name Online
extends RefCounted
## The way into an online game: waiting for friends or joining one, and the
## words the menu shows while that happens. Once a match runs, Main talks to the link.

signal changed
## Our end of a friend's game, before anything is heard from it. There may be many while we try to get back in.
signal join_made(made: JoinLink)

## Tests stay on this PC: no router, no other addresses.
static var only_this_pc: bool = false

var host: HostLink
var join: JoinLink
## What the menu shows.
var status: String = ""
var invite: String = ""
## The invite was copied, so somebody may be on his way.
var invited: bool = false
## He was in the lobby and went away again.
var left: bool = false
var player_name: String = GameSettings.NO_NAME
## The created player you bring along, or null.
var star: CreatedPlayer
## The team whose jersey you wear in the lobby.
var club: int = 0
var _opener: PortOpener
## The code in our own invite.
var _code: int = 0
var _tuning: NetTuning
## The way into the last game we were in, with what gets us our own place back in it.
var _way: Invite
var _ticket: int = 0
## Trying to get back into a game: until when, and the next try. 0 if we are not.
var _back_until: int = 0
var _next_try: int = 0
var _back_to: String = ""
## Host: friends he called with their codes, by code, and whom he calls again until when.
var _called: Dictionary[int, Invite] = {}
var _recalls: Dictionary[int, int] = {}
var _next_call: int = 0


func _init(tuning: NetTuning) -> void:
	_tuning = tuning


func link() -> Link:
	return host if host != null else join


## Null-safe: is anybody else there right now?
func connected() -> bool:
	return link() != null and link().connected


## Everybody is in and has pressed READY.
func can_start() -> bool:
	return host != null and host.can_start()


func setup() -> LobbySetup:
	return link().setup if link() != null else null


## Everybody else, or those of them who are not ready.
func friend_name(only_waiting: bool = false) -> String:
	var names := PackedStringArray()
	if link() != null:
		for who: Person in link().others():
			if who.name != "" and not (only_waiting and who.stage == Link.Stage.READY):
				names.append(who.name)
	return Link.list_names(names) if not names.is_empty() else "Your friend"


func status_here() -> String:
	return link().myself.status()


## How far the first of the others is, or the invite while nobody is in.
func status_there() -> String:
	var others: Array[Person] = link().others()
	if connected() and not others.is_empty():
		return others[0].status()
	if host != null and not host.guests.is_empty() or join != null and join.net.state == Transport.State.OPEN and not left:
		return "JOINING"
	return "LEFT" if left else "INVITED" if invited else "OPEN"


func mark_invited() -> void:
	invited = true
	left = false
	changed.emit()


## Back from a game, still connected.
func back_to_lobby() -> void:
	link().set_stage(Link.Stage.LOBBY)
	_say_where_we_are()


func _say_where_we_are() -> void:
	if not connected():
		changed.emit()
	elif setup() != null and setup().step == LobbySetup.Step.SIDES and not link().myself.seated:
		_tell("Go left or right to pick a side.")
	elif not link().fits():
		_tell("Too many people on one side. Somebody has to switch.")
	elif host != null:
		_tell(_say_as_host())
	elif join.host_person().stage in [Link.Stage.PLAYING, Link.Stage.RESULTS]:
		_tell("%s is in a game. You can play in the next one." % join.host_person().title())
	elif join.myself.stage == Link.Stage.READY:
		_tell("Waiting for %s to start." % join.host_person().title())
	else:
		_tell("Press Ready when you are set.")


func _say_as_host() -> String:
	var sides: bool = setup() != null and setup().step == LobbySetup.Step.SIDES
	var nowhere := PackedStringArray()
	for who: Person in host.others():
		if not who.seated:
			nowhere.append(who.title())
	if sides and not nowhere.is_empty():
		return "%s still %s to pick a side." % [Link.list_names(nowhere), "has" if nowhere.size() == 1 else "have"]
	if not host.all_ready():
		return "Waiting for %s to press Ready." % friend_name(true)
	return "%s. Press Start." % ("Everybody is ready" if host.others().size() > 1 else friend_name() + " is ready")


func open_host() -> void:
	close()
	host = HostLink.new(BadNet.new(EnetTransport.new(), _tuning), _tuning)
	var error: Error = host.open(Link.PORT, "127.0.0.1" if only_this_pc else "*")
	if error != OK:
		host = null
		_tell("Could not start hosting. Is another copy of the game already hosting?")
		return
	_code = Link.new_code()
	host.code = _code
	host.out_of_reach.connect(_on_out_of_reach)
	host.name_here = player_name
	host.myself.club = club
	host.lobby_changed.connect(_say_where_we_are)
	host.friend_joined.connect(func(_who: Person) -> void:
		left = false
		_say_where_we_are())
	host.friend_back.connect(func(who: Person) -> void:
		left = false
		_recalls.erase(who.door))
	host.friend_left.connect(func(who: Person, why: String) -> void:
		left = true
		if host.myself.in_match and who.door != 0 and why != "left" and _called.has(who.door):
			# Only we can call him, so he waits for that.
			_recalls[who.door] = Time.get_ticks_msec() + roundi(_tuning.return_seconds * 1000.0)
		if who.name != "":
			_tell("%s %s. The same invite still works." % [who.name, why]))
	if only_this_pc:
		_write_invite(["127.0.0.1"])
		return
	_opener = PortOpener.new()
	_opener.open(Link.PORT)
	_tell("Asking your router to let your friend in...")


## The host's router stays shut: he calls a friend with that friend's code. One at a time.
func call_friend(words: String) -> void:
	if host == null or host.calling:
		return
	var found: Invite = Invite.from_text(words)
	if found == null:
		_tell("That is not a whole friend code. Copy all of it, then paste it again.")
	elif not found.from_friend:
		_tell("That is an invite, not a friend code. To join with it, go back and choose Join a friend.")
	else:
		if host.call_friend(BadNet.new(EnetTransport.new(), _tuning), found.addresses, found.port, found.code) != OK:
			_on_out_of_reach()
			return
		_called[found.code] = found
		_tell("Calling your friend's game...")


## Our own invite works all the while.
func _on_out_of_reach() -> void:
	if not _recalls.is_empty():
		return
	if host.refused != "":
		_tell(host.refused)
	else:
		_tell("Could not reach your friend with that code. Ask for a new one, and check that his game is still waiting.")


## The friend's half of it: his router opens, and the host calls him.
func open_door() -> void:
	close()
	join = _new_join()
	if join.open_door(Link.FRIEND_PORT, "127.0.0.1" if only_this_pc else "*") != OK:
		_fail("Could not wait for the host. Is another copy of the game already waiting?")
		return
	join.code = Link.new_code()
	if only_this_pc:
		_write_invite(["127.0.0.1"])
		return
	_opener = PortOpener.new()
	_opener.open(Link.FRIEND_PORT)
	_way = null
	_tell("Asking your router to let the host in...")


func _new_join() -> JoinLink:
	var made := JoinLink.new(BadNet.new(EnetTransport.new(), _tuning), _tuning)
	made.name_here = player_name
	made.myself.club = club
	made.star = star
	made.lobby_changed.connect(_say_where_we_are)
	made.friend_joined.connect(func(_who: Person) -> void: _say_where_we_are())
	made.failed.connect(_fail)
	join_made.emit(made)
	return made


## Joins with the text of an invite.
func open_join(words: String) -> void:
	close()
	var found: Invite = Invite.from_text(words)
	if found == null:
		_tell("That is not a whole invite. Copy all of it, then paste it again.")
		return
	if found.from_friend:
		_tell("That is a friend code. The one who hosts pastes it, under Host a game.")
		return
	join = _new_join()
	join.code = found.code
	if _way != null and _way.code == found.code:
		join.myself.ticket = _ticket
	_way = found
	if join.open(found.addresses, found.port) != OK:
		_fail("Could not reach your friend's game.")
		return
	_tell("Looking for your friend's game...")


func poll() -> void:
	if _opener != null and not _opener.done and _opener.poll():
		var all := PackedStringArray()
		if _opener.address != "":
			all.append(_opener.address)
		all.append_array(Invite.own_addresses())
		_write_invite(all)
	if link() != null:
		link().poll(Time.get_ticks_msec())
	if returning():
		_try_again()
	if host != null and not _recalls.is_empty():
		_call_again()


## Our connection broke, and we are on our way back into the same game.
func returning() -> bool:
	return _back_until > 0


## The host's game went on without us. Unless he closed it, we keep knocking.
func go_back(why: String) -> void:
	var by_door: bool = join != null and join.waiting
	if join == null or join.told_bye or join.myself.ticket == 0 or _way == null and not by_door:
		close(why)
		return
	_ticket = join.myself.ticket
	_back_to = join.host_person().title()
	_back_until = Time.get_ticks_msec() + roundi(_tuning.return_seconds * 1000.0)
	if by_door:
		# The host calls us again, at the same door with the same code.
		var same_code: int = join.code
		join.leave()
		join = _new_join()
		join.code = same_code
		join.myself.ticket = _ticket
		if join.open_door(Link.FRIEND_PORT, "127.0.0.1" if only_this_pc else "*") != OK:
			close(why)
			return
	else:
		join.leave()
		join = null
		_next_try = 0
	_tell(_back_words())


func try_now() -> void:
	_next_try = 0


func _back_words() -> String:
	return "The connection broke, but the game is still on. Getting back into %s's game...\nThe computer plays for you until then." % _back_to if _back_to != "Your friend" else "The connection broke, but the game is still on. Getting back in..."


func _try_again() -> void:
	var now: int = Time.get_ticks_msec()
	if connected():
		_back_until = 0
		_say_where_we_are()
	elif now > _back_until:
		close("Could not get back in. If the game is still on, the same invite gets you your place back." if _way != null else "Could not get back in.")
	elif (join == null or not join.waiting) and now >= _next_try:
		_next_try = now + roundi(_tuning.return_every * 1000.0)
		if join != null:
			join.leave()
		join = _new_join()
		join.code = _way.code
		join.myself.ticket = _ticket
		join.open(_way.addresses, _way.port)
		changed.emit()


func _call_again() -> void:
	var now: int = Time.get_ticks_msec()
	if now < _next_call:
		return
	_next_call = now + roundi(_tuning.return_every * 1000.0)
	var door: int = _recalls.keys()[0]
	var until: int = _recalls[door]
	# To the end of the line, so they all get their turn.
	_recalls.erase(door)
	if now < until and host.myself.in_match:
		_recalls[door] = until
		host.call_friend(BadNet.new(EnetTransport.new(), _tuning), _called[door].addresses, _called[door].port, door)


## Words are left on the screen, to say why.
func close(words: String = "") -> void:
	if join != null and join.myself.in_match and not join.waiting:
		# Should he come back with the same invite, he gets his place.
		_ticket = join.myself.ticket
	if link() != null:
		link().leave()
	_back_until = 0
	_called.clear()
	_recalls.clear()
	host = null
	join = null
	invite = ""
	invited = false
	left = false
	if _opener != null:
		_opener.close()
		_opener = null
	_tell(words)


func _write_invite(addresses: PackedStringArray) -> void:
	var ticket := Invite.new()
	ticket.addresses = addresses
	ticket.from_friend = host == null
	ticket.port = Link.PORT if host != null else Link.FRIEND_PORT
	ticket.code = _code if host != null else join.code
	invite = ticket.to_text() if not addresses.is_empty() else ""
	if link().connected:
		return
	var tailscale: bool = false
	for address: String in Invite.own_addresses():
		tailscale = tailscale or Invite.is_tailscale(address)
	if addresses.is_empty():
		_tell("This PC does not seem to be connected to a network.")
	elif host == null:
		if (_opener != null and _opener.address != "") or tailscale or only_this_pc:
			_tell("Ready. Copy the friend code and send it to the host. Then wait here.")
		else:
			_tell("Your router would not open either. This code only works inside your house.\nTo play from two houses, both of you need Tailscale running (free, tailscale.com). Then try again.")
	elif _opener != null and _opener.address != "":
		_tell("Ready. Your router is open. Copy the invite and send it to your friend.")
	elif tailscale:
		_tell("Ready over Tailscale. Your friend needs it running too. Copy the invite and send it.")
	elif only_this_pc:
		_tell("Ready, on this PC only. Copy the invite.")
	else:
		_tell("Your router would not open, but you can still host. Your friend chooses Join a friend,\nthen Make a friend code, and sends it to you. Copy it, then press Paste friend code.")


func _fail(why: String) -> void:
	if returning():
		# Nobody answers yet. The next try is on its way, unless he said no.
		if why != Link.NOBODY:
			close.call_deferred(why)
		return
	if join != null:
		join.leave()
	join = null
	invite = ""
	if _opener != null:
		_opener.close()
		_opener = null
	_tell(why)


func _tell(words: String) -> void:
	status = words
	changed.emit()
