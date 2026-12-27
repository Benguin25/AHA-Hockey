class_name Online
extends RefCounted
## The way into an online game: waiting for a friend or joining one, and the
## words the menu shows while that happens. Once a match runs, Main talks to the link.

signal changed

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
var player_name: String = "PLAYER"
## The created player you bring along, or null.
var star: CreatedPlayer
var _opener: PortOpener
## The code in our own invite.
var _code: int = 0
var _tuning: NetTuning


func _init(tuning: NetTuning) -> void:
	_tuning = tuning


func link() -> Link:
	return host if host != null else join


## Null-safe: is a friend there right now?
func connected() -> bool:
	return link() != null and link().connected


## The friend is in and has pressed READY.
func can_start() -> bool:
	return host != null and host.connected and host.stage_there == Link.Stage.READY


func setup() -> LobbySetup:
	return link().setup if link() != null else null


func friend_name() -> String:
	return link().name_there if link() != null and link().name_there != "" else "Your friend"


## READY, NOT READY, LOADING, PLAYING, PAUSED or AFTER GAME.
func status_here() -> String:
	var l: Link = link()
	# The host decides when it starts, so he is always ready.
	return _status(l.stage_here, host != null, l.paused_here, l.playing())


func status_there() -> String:
	var l: Link = link()
	if l.connected:
		if l.name_there == "":
			return "JOINING"
		return _status(l.stage_there, host == null, l.paused_there, l.ready_there)
	if l.net.state == Transport.State.OPEN and not left:
		return "JOINING"
	return "LEFT" if left else "INVITED" if invited else "OPEN"


static func _status(stage: Link.Stage, is_host: bool, paused: bool, going: bool) -> String:
	match stage:
		Link.Stage.READY:
			return "READY"
		Link.Stage.PLAYING:
			return "PAUSED" if paused else "PLAYING" if going else "LOADING"
		Link.Stage.RESULTS:
			return "AFTER GAME"
	return "READY" if is_host else "NOT READY"


func mark_invited() -> void:
	invited = true
	left = false
	changed.emit()


## Back from a game, both still connected.
func back_to_lobby() -> void:
	link().set_stage(Link.Stage.LOBBY)
	_say_where_we_are()


func _say_where_we_are() -> void:
	if not connected():
		changed.emit()
	elif host != null:
		_tell("%s is ready.\nPress Start." % friend_name() if can_start() else "Waiting for %s to press Ready." % friend_name())
	elif join.stage_here == Link.Stage.READY:
		_tell("Waiting for %s to start the game." % friend_name())
	else:
		_tell("Press Ready when you are set.")


func open_host() -> void:
	close()
	host = HostLink.new(BadNet.new(EnetTransport.new(), _tuning), _tuning)
	var error: Error = host.open(Link.PORT, "127.0.0.1" if only_this_pc else "*")
	if error != OK:
		host = null
		_tell("Could not start hosting. Is another copy of the game already hosting?")
		return
	_code = _new_code()
	host.code = _code
	host.out_of_reach.connect(_on_out_of_reach)
	host.name_here = player_name
	host.lobby_changed.connect(_say_where_we_are)
	host.friend_joined.connect(func() -> void:
		left = false
		_say_where_we_are())
	host.friend_left.connect(func(_why: String) -> void:
		left = true
		if not host.calling:
			_tell("%s left. The same invite still works." % friend_name()))
	if only_this_pc:
		_write_invite(["127.0.0.1"])
		return
	_opener = PortOpener.new()
	_opener.open(Link.PORT)
	_tell("Asking your router to let your friend in...")


static func _new_code() -> int:
	return Crypto.new().generate_random_bytes(4).decode_u32(0)


## The host's router stays shut: he calls his friend with the friend's code.
func call_friend(words: String) -> void:
	if host == null or host.connected:
		return
	var found: Invite = Invite.from_text(words)
	if found == null:
		_tell("That is not a whole friend code. Copy all of it, then paste it again.")
	elif not found.from_friend:
		_tell("That is an invite, not a friend code. To join with it, go back and choose Join a friend.")
	else:
		host.code = found.code
		if host.call_friend(found.addresses, found.port) != OK:
			_on_out_of_reach()
			return
		_tell("Calling your friend's game...")


## Back to waiting for him, on our own invite.
func _on_out_of_reach() -> void:
	host.calling = false
	host.code = _code
	if host.open(Link.PORT, "127.0.0.1" if only_this_pc else "*") != OK:
		_tell("Could not start hosting again. Go back and choose Host a game.")
	elif host.refused != "":
		_tell(host.refused)
	elif left:
		_tell("%s left. Paste a new friend code to play again." % friend_name())
	else:
		_tell("Could not reach your friend with that code. Ask for a new one, and check that his game is still waiting.")


## The friend's half of it: his router opens, and the host calls him.
func open_door() -> void:
	close()
	join = _new_join()
	if join.open_door(Link.FRIEND_PORT, "127.0.0.1" if only_this_pc else "*") != OK:
		_fail("Could not wait for the host. Is another copy of the game already waiting?")
		return
	join.code = _new_code()
	if only_this_pc:
		_write_invite(["127.0.0.1"])
		return
	_opener = PortOpener.new()
	_opener.open(Link.FRIEND_PORT)
	_tell("Asking your router to let the host in...")


func _new_join() -> JoinLink:
	var made := JoinLink.new(BadNet.new(EnetTransport.new(), _tuning), _tuning)
	made.name_here = player_name
	made.star = star
	made.lobby_changed.connect(_say_where_we_are)
	made.friend_joined.connect(_say_where_we_are)
	made.failed.connect(_fail)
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


## Words are left on the screen, to say why.
func close(words: String = "") -> void:
	if link() != null:
		link().leave()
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
		_tell("Your router would not open, but you can still host. Your friend chooses Join a friend,\nthen Make a friend code, and sends it to you. Copy it and paste it below.")


func _fail(why: String) -> void:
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
