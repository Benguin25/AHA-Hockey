class_name Invite
extends RefCounted
## One line of text that holds everything a friend needs to join: every address
## this PC can be reached at, the port and a code only he has.

const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const START := "AHA-"
## The same made by the friend, when the host has to call him.
const FRIEND_START := "AHF-"
const MOST: int = 6

## A friend code instead of an invite.
var from_friend: bool = false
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
	return (FRIEND_START if from_friend else START) + words


## Null if it is not a whole invite.
static func from_text(words: String) -> Invite:
	var clean: String = ""
	var whole: String = words.strip_edges().to_upper()
	var friends: bool = whole.begins_with(FRIEND_START)
	for letter: String in whole.trim_prefix(FRIEND_START if friends else START):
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
	invite.from_friend = friends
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
	var total: int = 7
	for byte: int in raw:
		total = (total * 31 + byte) & 0xff
	return total
