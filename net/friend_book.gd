class_name FriendBook
extends RefCounted
## Your own code and your friends, in a file on this PC. It holds home addresses,
## so it is never sent anywhere and never part of the game's files.

const FILE := "user://friends.cfg"
const MOST: int = 40

## What everybody needs to know to reach you. Stays the same, so an old code still works.
var key: int = Link.new_code()
var friends: Array[Friend] = []
## Removed. They stay out until you use their code again.
var removed: Array[int] = []
## Tests and tools keep theirs in memory.
var path: String = ""


static func open(from: String = FILE) -> FriendBook:
	var book := FriendBook.new()
	if GameSettings.keep_file and from == FILE:
		return book
	book.path = from
	var file := ConfigFile.new()
	if file.load(from) != OK:
		book.save()
		return book
	var kept: Variant = file.get_value("you", "key", 0)
	if kept is int and int(kept) > 0 and int(kept) <= 0xffffffff:
		book.key = kept
	var out: Variant = file.get_value("you", "removed", [])
	if out is Array:
		for one: Variant in out as Array:
			if one is int:
				book.removed.append(int(one))
	for section: String in file.get_sections():
		if not section.begins_with("friend_") or book.friends.size() >= MOST:
			continue
		var found: Invite = Invite.from_text(str(file.get_value(section, "code", "")))
		if found == null or found.code == book.key or book.find(found.code) != null:
			continue
		var who := Friend.new()
		who.take(found)
		who.name = GameSettings.clean_name(str(file.get_value(section, "name", "")))
		var club: Variant = file.get_value(section, "club", 0)
		who.club = clampi(int(club), 0, League.size() - 1) if club is int else 0
		who.kept = true
		book.friends.append(who)
	return book


func find(which: int) -> Friend:
	for who: Friend in friends:
		if who.key == which:
			return who
	return null


func kept_count() -> int:
	return friends.filter(func(who: Friend) -> bool: return who.kept).size()


## He stays on the list from now on.
func keep(who: Friend) -> void:
	who.kept = true
	save()


func remove(who: Friend) -> void:
	friends.erase(who)
	if who.key not in removed:
		removed.append(who.key)
	save()


func save() -> void:
	if path == "":
		return
	var file := ConfigFile.new()
	file.set_value("you", "key", key)
	file.set_value("you", "removed", removed)
	var count: int = 0
	for who: Friend in friends:
		if not who.kept or who.addresses.is_empty():
			continue
		var section: String = "friend_%d" % count
		count += 1
		var invite := Invite.new()
		invite.addresses = who.addresses
		invite.port = who.port
		invite.code = who.key
		file.set_value(section, "name", who.name)
		file.set_value(section, "club", who.club)
		file.set_value(section, "code", invite.to_text())
	file.save(path)
