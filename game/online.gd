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
var _opener: PortOpener
var _tuning: NetTuning


func _init(tuning: NetTuning) -> void:
	_tuning = tuning


func link() -> Link:
	return host if host != null else join


## Null-safe: is a friend there right now?
func connected() -> bool:
	return link() != null and link().connected


func open_host() -> void:
	close()
	host = HostLink.new(BadNet.new(EnetTransport.new(), _tuning), _tuning)
	var error: Error = host.open(Link.PORT, "127.0.0.1" if only_this_pc else "*")
	if error != OK:
		host = null
		_tell("Could not start hosting. Is another copy of the game already hosting?")
		return
	host.code = Crypto.new().generate_random_bytes(4).decode_u32(0)
	host.friend_joined.connect(func() -> void: _tell("Your friend is here. Press START GAME."))
	if only_this_pc:
		_write_invite(["127.0.0.1"])
		return
	_opener = PortOpener.new()
	_opener.open(Link.PORT)
	_tell("Asking your router to let your friend in...")


## Joins with the text of an invite.
func open_join(words: String) -> void:
	close()
	var found: Invite = Invite.from_text(words)
	if found == null:
		_tell("That is not a whole invite. Copy all of it, then press PASTE INVITE again.")
		return
	join = JoinLink.new(BadNet.new(EnetTransport.new(), _tuning), _tuning)
	join.code = found.code
	join.friend_joined.connect(func() -> void: _tell("Connected. Waiting for your friend to start the game."))
	join.failed.connect(_fail)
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


func close() -> void:
	if link() != null:
		link().leave()
	host = null
	join = null
	invite = ""
	if _opener != null:
		_opener.close()
		_opener = null
	_tell("")


func _write_invite(addresses: PackedStringArray) -> void:
	var ticket := Invite.new()
	ticket.addresses = addresses
	ticket.port = Link.PORT
	ticket.code = host.code
	invite = ticket.to_text() if not addresses.is_empty() else ""
	if host.connected:
		return
	var tailscale: bool = false
	for address: String in Invite.own_addresses():
		tailscale = tailscale or Invite.is_tailscale(address)
	if addresses.is_empty():
		_tell("This PC does not seem to be connected to a network.")
	elif _opener != null and _opener.address != "":
		_tell("Ready. Your router is open. Copy the invite and send it to your friend.")
	elif tailscale:
		_tell("Ready over Tailscale. Your friend needs it running too. Copy the invite and send it.")
	elif only_this_pc:
		_tell("Ready, on this PC only. Copy the invite.")
	else:
		_tell("Your router would not open. This invite only works inside your house.\nTo play from two houses, both of you need Tailscale running (free, tailscale.com). Then host again.")


func _fail(why: String) -> void:
	if join != null:
		join.leave()
	join = null
	_tell(why)


func _tell(words: String) -> void:
	status = words
	changed.emit()
