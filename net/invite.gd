class_name Invite
extends RefCounted
## Your code: one line of text with every address this PC can be reached at, the port
## and the number that says who you are. The same one for everybody, to join you or to invite you.

const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const START := "AHA-"
const MOST: int = 6

var addresses := PackedStringArray()
var port: int = 0
var code: int = 0


func to_text() -> String:
	var raw := PackedByteArray()
	raw.append(mini(addresses.size(), MOST))
	raw.append_array([port >> 8, port & 0xff, code >> 24 & 0xff, code >> 16 & 0xff, code >> 8 & 0xff, code & 0xff])
	for i: int in mini(addresses.size(), MOST):
		for part: String in addresses[i].split("."):
			raw.append(int(part))
	raw.append(_sum(raw))
	var words: String = ""
	var held: int = 0
	var bits: int = 0
	for byte: int in raw:
		held = (held << 8 | byte) & 0xffff
		bits += 8
		while bits >= 5:
			bits -= 5
			words += LETTERS[held >> bits & 31]
	if bits > 0:
		words += LETTERS[held << (5 - bits) & 31]
	return START + words


## Null if it is not a whole code.
## Takes the code alone, or a whole message with a code somewhere in it.
static func from_text(words: String) -> Invite:
	var whole: String = words.strip_edges().to_upper()
	var found: Invite = _read(whole.trim_prefix(START))
	var at: int = whole.find(START)
	while found == null and at >= 0:
		var rest: String = whole.substr(at + START.length())
		var end: int = 0
		while end < rest.length() and rest[end] in LETTERS:
			end += 1
		found = _read(rest.left(end))
		at = whole.find(START, at + 1)
	return found


static func _read(words: String) -> Invite:
	var clean: String = ""
	for letter: String in words:
		if letter in LETTERS:
			clean += letter
		elif letter not in " -\n\r\t":
			return null
	var raw := PackedByteArray()
	var held: int = 0
	var bits: int = 0
	for letter: String in clean:
		held = (held << 5 | LETTERS.find(letter)) & 0xffff
		bits += 5
		if bits >= 8:
			bits -= 8
			raw.append(held >> bits & 0xff)
	if raw.size() < 8 or raw[0] < 1 or raw[0] > MOST or raw.size() != 8 + raw[0] * 4:
		return null
	if raw[-1] != _sum(raw.slice(0, -1)):
		return null
	var invite := Invite.new()
	invite.port = raw[1] << 8 | raw[2]
	invite.code = raw[3] << 24 | raw[4] << 16 | raw[5] << 8 | raw[6]
	for i: int in raw[0]:
		var at: int = 7 + i * 4
		invite.addresses.append("%d.%d.%d.%d" % [raw[at], raw[at + 1], raw[at + 2], raw[at + 3]])
	return invite


## Addresses of this PC that a friend might reach: Tailscale first, then the house.
static func own_addresses() -> PackedStringArray:
	var far := PackedStringArray()
	var near := PackedStringArray()
	for address: String in IP.get_local_addresses():
		if not address.is_valid_ip_address() or ":" in address:
			continue
		if is_tailscale(address):
			far.append(address)
		elif is_private(address):
			near.append(address)
	return far + near


## Tailscale gives every PC an address from this block. Some internet providers
## use the same block, which is why it is only looked for on this PC itself.
static func is_tailscale(address: String) -> bool:
	var parts: PackedStringArray = address.split(".")
	return parts.size() == 4 and parts[0] == "100" and int(parts[1]) >= 64 and int(parts[1]) < 128


static func is_private(address: String) -> bool:
	var parts: PackedStringArray = address.split(".")
	if parts.size() != 4:
		return false
	return (parts[0] == "10" or (parts[0] == "192" and parts[1] == "168")
		or (parts[0] == "172" and int(parts[1]) >= 16 and int(parts[1]) < 32))


static func _sum(raw: PackedByteArray) -> int:
	# Another number than before 0.36, whose invites mean something else.
	var total: int = 11
	for byte: int in raw:
		total = (total * 31 + byte) & 0xff
	return total
