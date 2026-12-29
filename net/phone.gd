class_name Phone
extends RefCounted
## One lasting line to every friend whose game is open. Either of the two may have made it, so
## it is enough that one router lets the other in. Who is online, invites and the game itself
## all go over that line, and who hosts has nothing to do with who called.

## Somebody came or went, or does something else now.
signal changed
## A line to him is up.
signal met(who: Friend)
## He invites us to his lobby, or asks to join us. And he thought better of it.
signal rang(who: Friend, asks: bool)
signal hung_up(who: Friend)
signal answered(who: Friend, yes: bool)
## We called him because the player wanted to, and nobody answered. The words say more, if anything is known.
signal unreachable(who: Friend, why: String)
## Our own code is ready.
signal ready

enum Say { HELLO, WELCOME, REFUSE, DOING, INVITE, ASK, TAKE_BACK, ANSWER, OPEN, SHUT, GAME }
const MAGIC: int = 0x41484150
## Different PCs in one house need different ports at the same router.
const SPREAD: int = 500
const PORTS_TRIED: int = 12
## How long one call rings, and how often a friend is called: usually, and when he just dropped out.
const RING_MSEC: float = 7000.0
const CALL_EVERY: float = 15000.0
const CALL_SOON: float = 1500.0
const CALLS_AT_ONCE: int = 3
## Whoever connects has this long to say who he is.
const HELLO_MSEC: float = 4000.0
const GOODBYE_MSEC: float = 1500.0
## A line this new is not replaced by another one from the same friend.
const NEW_LINE_MSEC: float = 3000.0


## A game with one friend, over the line there is.
class Room:
	extends Transport
	var who: Friend
	var number: int = 0
	var _phone: WeakRef
	var _inbox: Array[PackedByteArray] = []

	func _init(phone: Phone, p_who: Friend, p_number: int) -> void:
		_phone = weakref(phone)
		who = p_who
		number = p_number
		state = State.OPEN

	func send(data: PackedByteArray, reliable: bool) -> void:
		if state != State.OPEN or who.line == null:
			return
		var whole := PackedByteArray([Say.GAME, number])
		whole.append_array(data)
		who.line.send(whole, reliable)

	func receive() -> Array[PackedByteArray]:
		var got: Array[PackedByteArray] = _inbox
		_inbox = []
		return got

	func poll(now: float) -> void:
		var phone: Phone = _phone.get_ref() as Phone
		if phone != null:
			phone.pump(now)

	func drop() -> void:
		if state != State.OPEN:
			return
		state = State.CLOSED
		_inbox.clear()
		if who.room == self:
			who.room = null
		if who.line != null:
			who.line.send(PackedByteArray([Say.SHUT, number]), true)

	func close() -> void:
		drop()

	func ping() -> float:
		return who.line.ping() if who.line != null else 0.0

	func wobble() -> float:
		return who.line.wobble() if who.line != null else 0.0


## Where the host's friends come in.
class Hall:
	extends Transport
	var _phone: WeakRef
	var _came: Array[Transport] = []

	func _init(phone: Phone) -> void:
		_phone = weakref(phone)

	func host(_port: int, _bind: String = "*") -> Error:
		var phone: Phone = _phone.get_ref() as Phone
		if phone == null:
			return ERR_UNAVAILABLE
		phone._hall = self
		state = State.OPENING
		return OK

	func arrivals() -> Array[Transport]:
		var got: Array[Transport] = _came
		_came = []
		return got

	func poll(now: float) -> void:
		var phone: Phone = _phone.get_ref() as Phone
		if phone != null:
			phone.pump(now)

	func close() -> void:
		for one: Transport in _came:
			one.drop()
		_came.clear()
		state = State.CLOSED
		var phone: Phone = _phone.get_ref() as Phone
		if phone != null and phone._hall == self:
			phone._hall = null


## A call on its way out.
class Call:
	extends RefCounted
	var who: Friend
	var net := EnetTransport.new()
	var until: float = 0.0
	var said: bool = false
	## The player waits for it, so he hears when it does not work.
	var wanted: bool = false


## Somebody who came in and has not said who he is.
class Caller:
	extends RefCounted
	var net: Transport
	var until: float = 0.0


var book: FriendBook
## Shown to friends.
var name: String = ""
var club: int = 0
## Seconds somebody whose game broke off is called back.
var return_seconds: float = 120.0
var on: bool = false
## Our own code, or empty while it is being made or if there is no network.
var code: String = ""
## Friends from outside can get in here.
var is_open: bool = false
var _port: int = 0
var _bind: String = "*"
var _only_here: bool = false
var _door: EnetTransport
var _hall: Hall
var _calls: Array[Call] = []
var _callers: Array[Caller] = []
## Lines we hung up, until the goodbye is through.
var _leaving: Array[Caller] = []
## Everything but the game waits here until poll, where it is safe to act on it.
var _letters: Array[Array] = []
var _doing: Friend.Doing = Friend.Doing.MENU
var _people: int = 1
var _rooms: int = 0
var _now: float = 0.0
var _opener: PortOpener
var _asking: bool = false
var _ask_again_at: float = INF


func _init(p_book: FriendBook) -> void:
	book = p_book


## Only on this PC, for tests: no router and no other addresses.
func start(only_here: bool = false) -> void:
	if on:
		return
	on = true
	_only_here = only_here
	_bind = "127.0.0.1" if only_here else "*"
	_door = EnetTransport.new()
	for i: int in PORTS_TRIED:
		_port = Link.PORT + (book.key + i) % SPREAD
		if _door.host(_port, _bind) == OK:
			break
	if _door.state == Transport.State.CLOSED:
		_door = null
	for who: Friend in book.friends:
		who.next_call = 0.0
	if _door == null or only_here:
		_write_code()
	else:
		_ask_router()


## The router may take seconds to answer. Only when the game closes do we wait for it.
func stop(closing: bool = false) -> void:
	if closing:
		PortOpener.finish_late()
	if not on:
		return
	on = false
	if _hall != null:
		_hall.close()
	for who: Friend in book.friends:
		if who.room != null:
			who.room.drop()
		if who.line != null:
			_hang_up(who)
	for call: Call in _calls:
		call.net.close()
	_calls.clear()
	for caller: Caller in _callers + _leaving:
		caller.net.close()
	_callers.clear()
	_leaving.clear()
	_letters.clear()
	if _door != null:
		_door.close()
		_door = null
	if _opener != null:
		if closing:
			_opener.close()
		else:
			_opener.close_later()
		_opener = null
	_ask_again_at = INF
	_asking = false
	code = ""
	is_open = false


# ---- our own code ----

## The code is on its way.
func is_making() -> bool:
	return on and _asking and code == ""


func _ask_router() -> void:
	_asking = true
	_ask_again_at = INF
	_opener = PortOpener.new() if _opener == null else _opener
	_opener.open(_port)


## A router that said no is asked again when the player comes to look.
func look_again() -> void:
	if on and not _asking and not _only_here and not is_open and _door != null:
		_ask_router()
	for who: Friend in book.friends:
		if not who.is_on():
			who.next_call = minf(who.next_call, _now)


func _write_code() -> void:
	_asking = false
	var invite: Invite = _own_invite()
	code = invite.to_text() if not invite.addresses.is_empty() else ""
	is_open = _only_here or _opener != null and _opener.address != "" or has_tailscale()
	ready.emit()


static func has_tailscale() -> bool:
	for address: String in Invite.own_addresses():
		if Invite.is_tailscale(address):
			return true
	return false


func _own_invite() -> Invite:
	var made := Invite.new()
	made.port = _port
	made.code = book.key
	if _only_here:
		made.addresses = ["127.0.0.1"]
	elif _door != null:
		if _opener != null and _opener.address != "":
			made.addresses.append(_opener.address)
		made.addresses.append_array(Invite.own_addresses())
		made.addresses = made.addresses.slice(0, Invite.MOST)
	return made


# ---- calling ----

func friend(key: int) -> Friend:
	return book.find(key)


## Everybody to show, those who are online first.
func friends() -> Array[Friend]:
	var all: Array[Friend] = []
	for who: Friend in book.friends:
		if (who.kept or who.is_on()) and who.name != "":
			all.append(who)
	all.sort_custom(func(a: Friend, b: Friend) -> bool:
		return a.is_on() if a.is_on() != b.is_on() else a.name.naturalnocasecmp_to(b.name) < 0)
	return all


## Whoever has this code, with where he is now. Pasting it lets somebody back in who was removed.
func know(invite: Invite) -> Friend:
	var who: Friend = friend(invite.code)
	if who == null:
		who = Friend.new(invite.code)
		book.friends.append(who)
	who.take(invite)
	book.removed.erase(invite.code)
	return who


func call_now(who: Friend) -> void:
	if who.is_on():
		return
	for call: Call in _calls:
		if call.who == who:
			call.net.close()
			_calls.erase(call)
			break
	_call(who, true)


func stop_calling(who: Friend) -> void:
	who.missed_until = 0.0
	for call: Call in _calls:
		if call.who == who:
			call.wanted = false


func is_calling(who: Friend) -> bool:
	return _calls.any(func(call: Call) -> bool: return call.who == who and call.wanted)


## Call him every moment until he is there again.
func miss(who: Friend, seconds: float) -> void:
	who.missed_until = _now + seconds * 1000.0
	who.next_call = _now + CALL_SOON


func _call(who: Friend, wanted: bool) -> void:
	var call := Call.new()
	call.who = who
	call.wanted = wanted
	call.until = _now + RING_MSEC
	if call.net.join(who.addresses, who.port) != OK:
		_give_up(call, "")
		return
	_calls.append(call)


func _give_up(call: Call, why: String) -> void:
	call.net.close()
	_calls.erase(call)
	# Not all of them at the same moment, and never two PCs in step with each other.
	call.who.next_call = _now + (CALL_SOON if call.who.missed_until > _now else CALL_EVERY) * randf_range(0.8, 1.3)
	if call.wanted:
		unreachable.emit(call.who, why)


## While a match is on only those who dropped out of it are called.
func _call_around() -> void:
	var busy: bool = _doing in [Friend.Doing.PLAYING, Friend.Doing.HOSTING, Friend.Doing.GUEST]
	for who: Friend in book.friends:
		if _calls.size() >= CALLS_AT_ONCE:
			return
		var missed: bool = who.missed_until > _now
		if who.is_on() or who.addresses.is_empty() or not (missed or who.kept and not busy) or _now < who.next_call:
			continue
		if not _calls.any(func(call: Call) -> bool: return call.who == who):
			_call(who, false)


# ---- every tick ----

## Moves the messages. The game's own go straight where they belong.
func pump(now: float) -> void:
	_now = now
	if _door != null:
		_door.poll(now)
	for who: Friend in book.friends:
		if who.line == null:
			continue
		who.line.poll(now)
		for data: PackedByteArray in who.line.receive():
			_sort(who, data)


func _sort(who: Friend, data: PackedByteArray) -> void:
	if data.is_empty():
		return
	match data[0]:
		Say.GAME:
			if who.room != null and data.size() > 2 and data[1] == who.room.number:
				who.room._inbox.append(data.slice(2))
		Say.OPEN:
			if data.size() < 2:
				return
			if who.room != null:
				who.room.state = Transport.State.CLOSED
				who.room = null
			if _hall == null:
				who.line.send(PackedByteArray([Say.SHUT, data[1]]), true)
				return
			who.room = Room.new(self, who, data[1])
			_hall._came.append(who.room)
			_letters.append([who, data])
		Say.SHUT:
			if who.room != null and data.size() > 1 and data[1] == who.room.number:
				who.room.state = Transport.State.CLOSED
				who.room = null
		_:
			_letters.append([who, data])


func poll(now: float) -> void:
	PortOpener.mind_late()
	if not on:
		return
	pump(now)
	if _asking and _opener.poll():
		_ask_again_at = now + PortOpener.LEASE * 500.0
		_write_code()
	elif now > _ask_again_at and is_open:
		# Before the router forgets it. The code stays there meanwhile.
		_ask_router()
	_poll_calls(now)
	_poll_callers(now)
	for gone: Caller in _leaving.duplicate():
		gone.net.poll(now)
		if now > gone.until:
			gone.net.close()
			_leaving.erase(gone)
	for who: Friend in book.friends.duplicate():
		if who.line != null and who.line.state != Transport.State.OPEN:
			_lost(who)
	var letters: Array[Array] = _letters
	_letters = []
	for letter: Array in letters:
		var who: Friend = letter[0]
		if who.is_on():
			_read(who, Packet.from(letter[1]))
	_call_around()


func _poll_calls(now: float) -> void:
	for call: Call in _calls.duplicate():
		if call not in _calls:
			continue
		call.net.poll(now)
		for data: PackedByteArray in call.net.receive():
			if data.is_empty() or call not in _calls and call.who.line != call.net:
				continue
			var p: Packet = Packet.from(data)
			match p.get_u8():
				Say.WELCOME:
					_calls.erase(call)
					if not _take_card(call.who, p):
						call.net.close()
						continue
					# The address that worked comes first the next time.
					var there: String = call.net.answered
					if there != "":
						if there in call.who.addresses:
							call.who.addresses.remove_at(call.who.addresses.find(there))
						call.who.addresses.insert(0, there)
						call.who.addresses = call.who.addresses.slice(0, Invite.MOST)
					_meet(call.who, call.net)
				Say.REFUSE:
					_give_up(call, p.get_text())
				_:
					# He is through, and what he says next is for later.
					if call.who.line == call.net:
						_sort(call.who, data)
		if call not in _calls:
			continue
		if call.net.state == Transport.State.OPEN and not call.said:
			call.said = true
			call.net.send(_hello(call.who.key), true)
		if call.net.state == Transport.State.CLOSED or now > call.until:
			_give_up(call, "")


func _poll_callers(now: float) -> void:
	if _door != null:
		for net: Transport in _door.arrivals():
			var caller := Caller.new()
			caller.net = net
			caller.until = now + HELLO_MSEC
			_callers.append(caller)
	for caller: Caller in _callers.duplicate():
		var got: Array[PackedByteArray] = caller.net.receive()
		if not got.is_empty():
			_callers.erase(caller)
			_let_in(caller.net, got)
		elif now > caller.until or caller.net.state != Transport.State.OPEN:
			_callers.erase(caller)
			caller.net.drop()


func _let_in(net: Transport, got: Array[PackedByteArray]) -> void:
	var p: Packet = Packet.from(got[0])
	# Nobody hears anything from us before he shows that he has our code.
	if p.get_u8() != Say.HELLO or p.get_u32() != MAGIC:
		net.drop()
		return
	var protocol: int = p.get_u16()
	var version: String = p.get_text()
	if p.get_u32() != book.key or p.bad:
		net.drop()
		return
	if protocol != Link.PROTOCOL or version != Link.version():
		_refuse(net, "They have version %s and you have %s. You both need the same one." % [Link.version(), version.left(12)])
		return
	var key: int = p.get_u32()
	if p.bad or key == 0 or key == book.key or key in book.removed:
		net.drop()
		return
	var who: Friend = friend(key)
	if who != null and who.is_on() and _now - who.met_at < NEW_LINE_MSEC:
		net.drop()
		return
	for call: Call in _calls:
		# We called each other at the same moment. Both keep the call of the lower one.
		if call.who == who and call.said and book.key < key:
			net.drop()
			return
	if who == null:
		if book.friends.size() >= FriendBook.MOST * 2:
			net.drop()
			return
		who = Friend.new(key)
	if not _take_card(who, p):
		net.drop()
		return
	if who not in book.friends:
		book.friends.append(who)
	for call: Call in _calls.duplicate():
		if call.who == who:
			call.net.close()
			_calls.erase(call)
	if who.is_on():
		# He would not call if he still had the old one.
		_lost(who)
	net.send(_welcome(), true)
	_meet(who, net)
	for i: int in range(1, got.size()):
		_sort(who, got[i])


func _refuse(net: Transport, why: String) -> void:
	var p := Packet.new()
	p.put_u8(Say.REFUSE)
	p.put_text(why)
	net.send(p.bytes, true)
	net.drop()


func _meet(who: Friend, net: Transport) -> void:
	who.line = net
	who.met_at = _now
	who.missed_until = 0.0
	who.invited = false
	who.asked = false
	if who.kept:
		book.save()
	met.emit(who)
	changed.emit()


func _lost(who: Friend) -> void:
	var was_in: bool = who.room != null
	_hang_up(who)
	if was_in:
		miss(who, return_seconds)
	else:
		who.next_call = _now + CALL_SOON
	hung_up.emit(who)
	changed.emit()


func _hang_up(who: Friend) -> void:
	if who.room != null:
		who.room.state = Transport.State.CLOSED
		who.room = null
	var line: Transport = who.line
	who.line = null
	who.invited = false
	who.asked = false
	line.drop()
	var gone := Caller.new()
	gone.net = line
	gone.until = _now + GOODBYE_MSEC
	_leaving.append(gone)


# ---- who we are ----

func _hello(his_key: int) -> PackedByteArray:
	var p := Packet.new()
	p.put_u8(Say.HELLO)
	p.put_u32(MAGIC)
	# These three stay where they are in every version, or two versions could not tell each other.
	p.put_u16(Link.PROTOCOL)
	p.put_text(Link.version())
	p.put_u32(his_key)
	p.put_u32(book.key)
	_put_card(p)
	return p.bytes


func _welcome() -> PackedByteArray:
	var p := Packet.new()
	p.put_u8(Say.WELCOME)
	_put_card(p)
	return p.bytes


func _put_card(p: Packet) -> void:
	Person.write_name(p, name)
	p.put_u8(club)
	p.put_u8(_doing)
	p.put_u8(_people)
	p.put_text(_own_invite().to_text())


## False if it makes no sense, and then nothing changes.
func _take_card(who: Friend, p: Packet) -> bool:
	var his_name: String = Person.read_name(p)
	var his_club: int = p.get_u8()
	var does: int = p.get_u8()
	var count: int = p.get_u8()
	var words: String = p.get_text()
	if p.bad or his_club >= League.size() or does >= Friend.Doing.size():
		return false
	who.name = his_name if his_name != "" else GameSettings.NO_NAME
	who.club = his_club
	who.doing = does as Friend.Doing
	who.people = count
	# None if he has no network of his own to be called at.
	var where: Invite = Invite.from_text(words)
	if where != null and where.code == who.key:
		who.addresses = where.addresses
		who.port = where.port
	return true


## Tells everybody what we are up to.
func show_doing(doing: Friend.Doing, people: int) -> void:
	if doing == _doing and people == _people:
		return
	_doing = doing
	_people = people
	_tell_all()


func show_self(p_name: String, p_club: int) -> void:
	if p_name == name and p_club == club:
		return
	name = p_name
	club = p_club
	_tell_all()


func _tell_all() -> void:
	var p := Packet.new()
	p.put_u8(Say.DOING)
	_put_card(p)
	for who: Friend in book.friends:
		if who.is_on():
			who.line.send(p.bytes, true)


# ---- invites ----

func invite(who: Friend) -> void:
	_say(who, Say.INVITE)
	who.invited = who.is_on()
	changed.emit()


## May we join you?
func ask(who: Friend) -> void:
	_say(who, Say.ASK)
	who.asked = who.is_on()


func take_back(who: Friend) -> void:
	if who.invited or who.asked:
		_say(who, Say.TAKE_BACK)
	who.invited = false
	who.asked = false
	changed.emit()


func answer(who: Friend, yes: bool) -> void:
	if who.is_on():
		who.line.send(PackedByteArray([Say.ANSWER, int(yes)]), true)


func _say(who: Friend, what: Say) -> void:
	if who.is_on():
		who.line.send(PackedByteArray([what]), true)


## Our end of a game that he hosts, or null if he is not there.
func open_room(who: Friend) -> Room:
	if not who.is_on():
		return null
	if who.room != null:
		who.room.drop()
	_rooms = (_rooms + 1) & 0xff
	who.line.send(PackedByteArray([Say.OPEN, _rooms]), true)
	who.room = Room.new(self, who, _rooms)
	return who.room


func remove(who: Friend) -> void:
	if who.is_on():
		_hang_up(who)
	stop_calling(who)
	book.remove(who)
	changed.emit()


func _read(who: Friend, p: Packet) -> void:
	match p.get_u8():
		Say.DOING:
			if _take_card(who, p):
				changed.emit()
		Say.INVITE:
			rang.emit(who, false)
		Say.ASK:
			rang.emit(who, true)
		Say.TAKE_BACK:
			hung_up.emit(who)
		Say.ANSWER:
			var yes: bool = p.get_u8() == 1
			if (who.invited or who.asked) and not p.bad:
				who.invited = false
				who.asked = false
				answered.emit(who, yes)
				changed.emit()
		Say.OPEN:
			# He came in.
			who.invited = false
			changed.emit()
