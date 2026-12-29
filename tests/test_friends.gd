extends TestCase
## Friends, invites and getting into each other's games, over real connections on this PC.

const BOOK := "user://test_friends.cfg"
var _all: Array[Online] = []


func _one(name: String, book: FriendBook = null) -> Online:
	Online.only_this_pc = true
	var made := Online.new(load("res://tuning/net.tres") as NetTuning, book)
	made.player_name = name
	made.looking = true
	# What the menu does when a friend is to come.
	made.lobby_wanted.connect(func() -> void: _host(made))
	made.poll()
	_all.append(made)
	return made


func _host(one: Online) -> void:
	one.open_host()
	one.host.propose(LobbySetup.new())


func _until(done: Callable, seconds: float = 12.0) -> bool:
	var end: int = Time.get_ticks_msec() + roundi(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		for one: Online in _all:
			one.poll()
		if done.call():
			return true
		OS.delay_msec(4)
	return false


func _done() -> void:
	for one: Online in _all:
		one.quit()
	_all.clear()


## As if his router let nobody in: whoever calls him gets no answer.
func _shut(one: Online) -> void:
	one.phone._door.close()


func _know(a: Online, b: Online) -> Friend:
	return a.phone.friend(b.phone.book.key)


func test_a_code_gets_you_into_his_lobby_and_back_again() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	_host(a)
	for visit: int in 2:
		b.open_join(a.phone.code)
		check(b.way in [Online.Way.CALLING, Online.Way.ENTERING] and b.is_busy(), "nothing shows that it is on its way")
		check(_until(func() -> bool: return b.connected() and a.connected()), "visit %d: not in, '%s'" % [visit, b.status])
		_until(func() -> bool: return b.friend_name() == "ANNA" and a.friend_name() == "BUDDY")
		check(b.way == Online.Way.NONE and a.friend_name() == "BUDDY" and b.friend_name() == "ANNA", "visit %d: %s and %s" % [visit, a.friend_name(), b.friend_name()])
		b.join.set_stage(Link.Stage.READY)
		check(_until(a.can_start), "visit %d: ready did not count" % visit)
		b.close()
		check(_until(func() -> bool: return a.host.others().is_empty(), 3.0), "visit %d: he is still there" % visit)
	check(_know(a, b).kept and _know(b, a).kept, "they are not friends after playing")
	check(_know(b, a).is_on(), "the line went away with the game")
	_done()


func test_his_router_is_closed_so_he_uses_your_code() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	_host(a)
	_shut(a)
	b.open_join(a.phone.code)
	check(_until(func() -> bool: return b.way == Online.Way.OTHER_WAY), "he was not told to send his code: %d" % b.way)
	a.fetch(b.phone.code)
	check(not a.expected().is_empty(), "the host does not see that he is calling")
	check(_until(func() -> bool: return a.connected() and b.connected()), "not in: '%s', '%s'" % [a.status, b.status])
	check(a.host != null and b.join != null, "somebody else hosts now")
	_done()


func test_an_invite_rings_and_can_be_taken_back() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	_host(a)
	a.fetch(b.phone.code)
	check(_until(func() -> bool: return b.ringing.size() == 1), "it does not ring")
	check(not b.ringing[0].asks and b.ringing[0].who.name == "ANNA" and _know(a, b).invited, "wrong invite")
	a.take_back(_know(a, b))
	check(_until(func() -> bool: return b.ringing.is_empty()), "it still rings")
	a.invite(_know(a, b))
	_until(func() -> bool: return b.ringing.size() == 1)
	b.refuse_ring()
	check(_until(func() -> bool: return not _know(a, b).invited), "the host waits for a no forever")
	check(a.status.contains("cannot play"), "the host reads '%s'" % a.status)
	a.invite(_know(a, b))
	_until(func() -> bool: return b.ringing.size() == 1)
	b.accept_ring()
	check(_until(func() -> bool: return a.connected() and b.connected()), "yes did not bring him in")
	check(_until(func() -> bool: return a.expected().is_empty()), "he is in and still expected")
	_done()


func test_somebody_without_a_lobby_is_asked_first() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	b.open_join(a.phone.code)
	check(_until(func() -> bool: return a.ringing.size() == 1 and b.way == Online.Way.ASKING), "she was not asked")
	check(a.ringing[0].asks, "it looks like an invite")
	a.accept_ring()
	check(_until(func() -> bool: return a.connected() and b.connected()), "not in: '%s'" % b.status)
	check(a.host != null, "whoever was asked hosts")
	b.close()
	a.close()
	_until(func() -> bool: return _know(b, a).doing == Friend.Doing.MENU)
	b.join_friend(_know(b, a))
	_until(func() -> bool: return a.ringing.size() == 1)
	b.close()
	check(_until(func() -> bool: return a.ringing.is_empty()), "he gave up and it still rings")
	_done()


## Both use the other's code at the same moment.
func test_two_who_ask_each_other_end_up_in_one_lobby() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	a.open_join(b.phone.code)
	b.open_join(a.phone.code)
	check(_until(func() -> bool: return a.connected() and b.connected(), 20.0), "not together: %d '%s', %d '%s'" % [a.way, a.status, b.way, b.status])
	check((a.host != null) != (b.host != null), "one of them hosts")
	_done()


func test_friends_see_what_you_do() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	_host(a)
	b.open_join(a.phone.code)
	_until(func() -> bool: return a.connected() and b.connected())
	check(_until(func() -> bool: return _know(b, a).people == 2) and not _know(a, b).can_be_joined(), "lobby is not shown")
	check(_until(func() -> bool: return _know(a, b).doing == Friend.Doing.GUEST), "a guest is shown as something else")
	b.close()
	b.playing = true
	check(_until(func() -> bool: return _know(a, b).doing == Friend.Doing.PLAYING), "in a game is not shown")
	b.quit()
	_all.erase(b)
	check(_until(func() -> bool: return not _know(a, b).is_on(), 3.0), "offline is not shown soon")
	_done()


## Nobody opens the Online page, and they still find each other. Unless one of them does not want that.
func test_saved_friends_find_each_other_by_themselves() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	for pair: Array in [[a, b], [b, a]]:
		var one: Online = pair[0]
		var who: Friend = one.phone.know(Invite.from_text((pair[1] as Online).phone.code))
		who.name = "SOMEBODY"
		who.kept = true
		one.always_on = true
		one.looking = false
	check(_until(func() -> bool: return _know(a, b).is_on() and _know(b, a).is_on()), "they did not find each other")
	check(_know(a, b).name == "BUDDY", "an old name stayed")
	b.always_on = false
	check(_until(func() -> bool: return not _know(a, b).is_on()) and not b.phone.on, "he turned it off and is still seen")
	_done()


## He sends his code to somebody and goes to another page while he waits.
func test_a_code_works_after_leaving_the_online_page() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	a.always_on = true
	a.looking = false
	_until(func() -> bool: return false, 0.3)
	b.open_join(a.phone.code)
	check(_until(func() -> bool: return a.ringing.size() == 1), "his code went dead")
	_done()


func test_bad_codes_say_why() -> void:
	var a: Online = _one("ANNA")
	for words: String in ["", "hello", a.phone.code]:
		a.open_join(words)
		check(a.failed and a.status != "" and a.way == Online.Way.NONE, "'%s' says '%s'" % [words, a.status])
	_done()


func test_removed_friends_stay_out_until_you_use_their_code() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	_host(a)
	b.open_join(a.phone.code)
	_until(func() -> bool: return a.connected() and b.connected())
	b.close()
	a.phone.remove(_know(a, b))
	check(a.phone.friends().is_empty(), "still on the list")
	b.open_join(a.phone.code)
	check(not _until(b.connected, 2.0), "he came in anyway")
	a.fetch(b.phone.code)
	check(_until(func() -> bool: return a.connected() and b.connected()), "his code does not bring him back")
	_done()


func test_a_stranger_hears_nothing() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	var wrong: Invite = Invite.from_text(a.phone.code)
	wrong.code ^= 1
	var said: Array[int] = [0]
	b.phone.met.connect(func(_who: Friend) -> void: said[0] += 1)
	b.open_join(wrong.to_text())
	_until(func() -> bool: return said[0] > 0, 1.5)
	check(said[0] == 0 and a.phone.friends().is_empty() and b.phone.friends().is_empty(), "a wrong code got through")
	_done()


func test_nonsense_on_the_line_changes_nothing() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	_host(a)
	b.open_join(a.phone.code)
	_until(func() -> bool: return a.connected() and b.connected())
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i: int in 300:
		var junk := PackedByteArray()
		for k: int in dice.randi_range(0, 30):
			junk.append(dice.randi() & 0xff)
		if not junk.is_empty() and junk[0] in [Phone.Say.OPEN, Phone.Say.SHUT]:
			continue
		_know(b, a).line.send(junk, true)
	_until(func() -> bool: return false, 0.5)
	check(a.connected() and _know(a, b) != null, "nonsense broke it")
	_done()


func test_the_line_breaks_and_comes_back() -> void:
	var a: Online = _one("ANNA")
	var b: Online = _one("BUDDY")
	_host(a)
	b.open_join(a.phone.code)
	_until(func() -> bool: return a.connected() and b.connected())
	_until(func() -> bool: return false, 3.2)
	_know(b, a).line.drop()
	check(_until(func() -> bool: return not _know(b, a).is_on()), "not noticed")
	check(_until(func() -> bool: return _know(b, a).is_on() and _know(a, b).is_on(), 15.0), "nobody called again")
	_done()


func test_the_book_keeps_friends_and_your_own_code() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BOOK))
	var book: FriendBook = FriendBook.open(BOOK)
	check(FriendBook.open(BOOK).key == book.key, "another code the next day")
	var who := Friend.new(77)
	who.name = "BUDDY"
	who.club = 3
	who.addresses = ["127.0.0.1", "127.0.0.2"]
	who.port = 24900
	book.friends.append(who)
	check(FriendBook.open(BOOK).friends.is_empty(), "kept before they played")
	book.keep(who)
	var again: Friend = FriendBook.open(BOOK).find(77)
	check(again != null and again.name == "BUDDY" and again.club == 3 and again.addresses == who.addresses and again.port == 24900, "he changed in the book")
	book.remove(who)
	var last: FriendBook = FriendBook.open(BOOK)
	check(last.friends.is_empty() and 77 in last.removed, "removed did not last")
	var broken := FileAccess.open(BOOK, FileAccess.WRITE)
	broken.store_string("[you]\nkey=\"what\"\n[friend_0]\nname=5\ncode=\"AHA-NO\"\nclub=\"x\"\n")
	broken.close()
	check(FriendBook.open(BOOK).friends.is_empty(), "a broken book brought somebody")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BOOK))
