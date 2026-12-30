class_name Online
extends RefCounted
## The way into an online game: your friends, hosting, getting into one of their games, and the
## words the menu shows while that happens. Once a match runs, Main talks to the link.

signal changed
## Our end of a friend's game, before anything is heard from it. There may be many while we try to get back in.
signal join_made(made: JoinLink)
## A friend is to come to us, so somebody has to open a lobby.
signal lobby_wanted

## How far we are on the way into a friend's game. OTHER_WAY: he could not be reached, so he has to
## use our code. ASKING: he has no lobby yet. RETURNING: we were in it, and the connection broke.
enum Way { NONE, CALLING, OTHER_WAY, ASKING, ENTERING, RETURNING }

## So long we wait for him to use our code.
const OTHER_WAY_SECONDS: float = 1800.0


## Somebody wants something from us.
class Ring:
	extends RefCounted
	var who: Friend
	## He wants to join us. Otherwise he invites us.
	var asks: bool


## Tests stay on this PC: no router, no other addresses.
static var only_this_pc: bool = false

var host: HostLink
var join: JoinLink
## The same two while you play a game of the tournament against the computer: you are still in
## the lobby, but the match on the screen is yours alone and knows nothing of the others.
var _aside_host: HostLink
var _aside_join: JoinLink
var phone: Phone
var way: Way = Way.NONE
## Whose game we are on the way to, or in.
var target: Friend
## Newest last.
var ringing: Array[Ring] = []
## What the menu shows.
var status: String = ""
## It went wrong, and the words say why.
var failed: bool = false
## Somebody was in the lobby and went away again.
var left: bool = false
## Online even while nobody plays online, so friends see us and can invite us.
var always_on: bool = false
## The player is looking at one of the online pages.
var looking: bool = false
## Busy with a game that is not online.
var playing: bool = false
var player_name: String = GameSettings.NO_NAME
## The created player you bring along, or null.
var star: CreatedPlayer
## The team whose jersey you wear in the lobby.
var club: int = 0
var _tuning: NetTuning
## What gets us our own place back in the last game we were in, and whose it was.
var _ticket: int = 0
var _ticket_from: int = 0
var _back_until: int = 0
## Why it did not work, until the next poll.
var _gone_wrong: String = ""
var _next_try: int = 0
## Host: whom he called with a code, to invite him as soon as the line is there.
var _fetching: Array[Friend] = []


func _init(tuning: NetTuning, book: FriendBook = null) -> void:
	_tuning = tuning
	phone = Phone.new(book if book != null else FriendBook.new())
	phone.return_seconds = tuning.return_seconds
	phone.changed.connect(func() -> void: changed.emit())
	phone.ready.connect(func() -> void:
		if host != null and not connected():
			_say_where_we_are()
		else:
			changed.emit())
	phone.met.connect(_on_met)
	phone.rang.connect(_on_rang)
	phone.hung_up.connect(_on_hung_up)
	phone.answered.connect(_on_answered)
	phone.unreachable.connect(_on_unreachable)


func link() -> Link:
	return host if host != null else join


## The line to the others, also while you play on your own.
func line() -> Link:
	if link() != null:
		return link()
	return _aside_host if _aside_host != null else _aside_join


func is_apart() -> bool:
	return link() == null and line() != null


func step_aside() -> void:
	_aside_host = host
	_aside_join = join
	host = null
	join = null


func step_back() -> void:
	if is_apart():
		host = _aside_host
		join = _aside_join
	_aside_host = null
	_aside_join = null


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


## Something is on its way, and the player has to see that.
func is_busy() -> bool:
	return way != Way.NONE or not _fetching.is_empty() or phone.is_making()


## Those the host invited or is calling, for the empty places in his lobby.
func expected() -> Array[Friend]:
	var found: Array[Friend] = []
	if host != null:
		for who: Friend in phone.book.friends:
			if who.invited or who in _fetching:
				found.append(who)
	return found


func is_fetching(who: Friend) -> bool:
	return who in _fetching


## Back from a game, still connected.
func back_to_lobby() -> void:
	link().set_stage(Link.Stage.LOBBY)
	_say_where_we_are()


func _say_where_we_are() -> void:
	if not connected():
		if host != null:
			_tell(_say_alone())
		else:
			changed.emit()
	elif setup() != null and setup().step == LobbySetup.Step.SIDES and not link().myself.seated:
		_tell("Go left or right to pick a side.")
	elif join != null and join.host_person().stage in [Link.Stage.PLAYING, Link.Stage.RESULTS]:
		_tell("%s is in a game. You can play in the next one." % join.host_person().title())
	elif setup() == null or setup().step == LobbySetup.Step.LOBBY:
		_tell("" if host != null else "%s is picking what to play." % join.host_person().title())
	elif not link().fits():
		_tell("Too many people on one side. Somebody has to switch.")
	elif host != null:
		_tell(_say_as_host())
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


func _say_alone() -> String:
	if phone.is_making():
		return "Making your code. Your router can take a few seconds..."
	var names := PackedStringArray()
	for who: Friend in expected():
		if who.invited:
			names.append(who.title())
	if not names.is_empty():
		return "Waiting for %s to accept." % Link.list_names(names)
	return "Invite a friend, or send somebody your code."


# ---- the phone ----

func _need_phone() -> void:
	phone.show_self(player_name, club)
	phone.start(only_this_pc)


## Turns it on and off, and tells friends what we are doing.
func _mind_phone() -> void:
	var wanted: bool = looking or line() != null or way != Way.NONE or always_on and (phone.on or phone.book.kept_count() > 0)
	if wanted and not phone.on:
		_need_phone()
		changed.emit()
	elif not wanted and phone.on:
		phone.stop()
		ringing.clear()
		changed.emit()
	if not phone.on:
		return
	phone.show_self(player_name, club)
	var hosting: HostLink = line() as HostLink
	if hosting != null:
		phone.show_doing(Friend.Doing.HOSTING if hosting.myself.in_match else Friend.Doing.LOBBY, hosting.people.size())
	elif connected() or is_apart() or returning():
		phone.show_doing(Friend.Doing.GUEST, 0)
	else:
		phone.show_doing(Friend.Doing.PLAYING if playing else Friend.Doing.MENU, 0)


func _on_met(who: Friend) -> void:
	if who in _fetching:
		_fetching.erase(who)
		phone.invite(who)
		_say_where_we_are()
	elif who == target and way in [Way.CALLING, Way.OTHER_WAY]:
		_go_in()


## Into his lobby if he has one, and otherwise we ask him to open it.
func _go_in() -> void:
	if target.doing in [Friend.Doing.LOBBY, Friend.Doing.HOSTING]:
		_enter()
		return
	way = Way.ASKING
	phone.ask(target)
	if target.doing == Friend.Doing.MENU:
		_tell("%s has to accept." % target.title())
	else:
		_tell("%s is in a game, and sees this when it is over." % target.title())


func _enter() -> void:
	if join != null:
		join.leave()
	var again: bool = way == Way.RETURNING
	join = _new_join(phone.open_room(target))
	join.code = target.key
	if _ticket_from == target.key:
		join.myself.ticket = _ticket
	if not again:
		way = Way.ENTERING
		_tell("Coming in...")


func _on_rang(who: Friend, asks: bool) -> void:
	if asks:
		if line() is HostLink:
			phone.answer(who, true)
			return
		if who == target and way == Way.ASKING:
			# We asked each other at the same moment. One of us has to host.
			if phone.book.key < who.key:
				_come_to_me(who)
			return
	elif who == target and way != Way.NONE:
		# Just what we were waiting for.
		if way != Way.ENTERING and way != Way.RETURNING:
			_enter()
		return
	elif join != null and connected() and who == target:
		return
	_forget_ring(who)
	var ring := Ring.new()
	ring.who = who
	ring.asks = asks
	ringing.append(ring)
	changed.emit()


func _forget_ring(who: Friend) -> void:
	ringing.assign(ringing.filter(func(ring: Ring) -> bool: return ring.who != who))


func _on_hung_up(who: Friend) -> void:
	_forget_ring(who)
	if who == target and way == Way.ASKING and not who.is_on():
		_fail("%s went offline." % who.title())
	elif who == target and way == Way.ENTERING and not who.is_on():
		# The line was gone already when we went in.
		if join != null:
			join.leave()
			join = null
		way = Way.CALLING
		_tell("")
		phone.call_now(who)
	elif host != null and not connected():
		_say_where_we_are()
	else:
		changed.emit()


func _on_answered(who: Friend, yes: bool) -> void:
	if who == target and way == Way.ASKING:
		if yes:
			_enter()
		else:
			_fail("%s cannot play right now." % who.title())
	elif host != null and not yes:
		_tell("%s cannot play right now." % who.title())


func _on_unreachable(who: Friend, why: String) -> void:
	if who in _fetching:
		_fetching.erase(who)
		if why != "":
			_tell(why, true)
		else:
			_tell("Could not reach that game. If it is open, send them your code to paste on their Online page.", true)
	elif who == target and way == Way.CALLING:
		if why != "":
			_fail(why)
			return
		way = Way.OTHER_WAY
		# He may paste our code any moment, or have opened his game only now.
		phone.miss(who, OTHER_WAY_SECONDS)
		_tell("")


## The newest one says yes.
func accept_ring() -> void:
	if ringing.is_empty():
		return
	var ring: Ring = ringing[-1]
	_forget_ring(ring.who)
	if ring.asks:
		_come_to_me(ring.who)
	else:
		join_friend(ring.who)


func refuse_ring() -> void:
	if ringing.is_empty():
		return
	var ring: Ring = ringing[-1]
	_forget_ring(ring.who)
	phone.answer(ring.who, false)
	changed.emit()


## We host, and he comes in.
func _come_to_me(who: Friend) -> void:
	lobby_wanted.emit()
	if host != null:
		# So he knows it before he hears the answer.
		_mind_phone()
		phone.answer(who, true)


# ---- hosting ----

func open_host() -> void:
	close()
	_need_phone()
	host = HostLink.new(BadNet.new(Phone.Hall.new(phone), _tuning), _tuning)
	host.open(0)
	host.code = phone.book.key
	host.name_here = player_name
	host.myself.club = club
	host.lobby_changed.connect(_say_where_we_are)
	host.friend_joined.connect(func(_who: Person) -> void:
		left = false
		_keep_friends()
		_say_where_we_are())
	host.friend_back.connect(func(_who: Person) -> void: left = false)
	host.night_changed.connect(changed.emit)
	host.friend_left.connect(func(who: Person, why: String) -> void:
		left = true
		if who.name != "":
			_tell("%s %s." % [who.name, why]))
	_mind_phone()
	_say_where_we_are()


## Whoever plays with us once stays on the list.
func _keep_friends() -> void:
	for who: Friend in phone.book.friends:
		if who.room != null and not who.kept:
			phone.book.keep(who)


func invite(who: Friend) -> void:
	if host == null or not who.is_on():
		return
	phone.invite(who)
	_say_where_we_are()


func take_back(who: Friend) -> void:
	_fetching.erase(who)
	phone.stop_calling(who)
	phone.take_back(who)
	if host != null:
		_say_where_we_are()


## The host has a friend's code: calls him and invites him.
func fetch(words: String) -> void:
	if host == null:
		return
	var found: Friend = _read_code(words)
	if found == null:
		return
	if found.is_on():
		invite(found)
		return
	if found not in _fetching:
		_fetching.append(found)
	phone.call_now(found)
	if found in _fetching:
		_tell("Calling %s..." % (found.title() if found.name != "" else "your friend"))


## Null if it is not a code, and then he hears why.
func _read_code(words: String) -> Friend:
	var found: Invite = Invite.from_text(words)
	if found == null:
		if words.strip_edges() == "":
			_tell("Nothing is copied yet. Copy the code first, then paste it here.", true)
		else:
			_tell("That is not a whole code. Copy all of it, and check that you both have version %s." % Link.version(), true)
		return null
	if found.code == phone.book.key:
		_tell("That is your own code. Send it to a friend, and paste theirs here.", true)
		return null
	return phone.know(found)


# ---- joining ----

## With the code of whoever hosts.
func open_join(words: String) -> void:
	close()
	_need_phone()
	var found: Friend = _read_code(words)
	if found != null:
		join_friend(found)


func join_friend(who: Friend) -> void:
	close()
	_need_phone()
	target = who
	way = Way.CALLING
	if who.is_on():
		_go_in()
		return
	_tell("Looking for %s..." % (who.title() if who.name != "" else "your friend's game"))
	phone.call_now(who)


func _new_join(net: Transport) -> JoinLink:
	var made := JoinLink.new(BadNet.new(net, _tuning), _tuning)
	made.name_here = player_name
	made.myself.club = club
	made.star = star
	made.lobby_changed.connect(_say_where_we_are)
	made.night_changed.connect(changed.emit)
	made.friend_joined.connect(func(_who: Person) -> void:
		if way == Way.ENTERING:
			way = Way.NONE
		_keep_friends()
		_say_where_we_are())
	made.failed.connect(_fail)
	join_made.emit(made)
	return made


func poll() -> void:
	_mind_phone()
	phone.poll(Time.get_ticks_msec())
	if line() != null:
		line().poll(Time.get_ticks_msec())
	if _gone_wrong != "":
		var why: String = _gone_wrong
		close()
		_tell(why, true)
	if returning():
		_try_again()


## Our connection broke, and we are on our way back into the same game.
func returning() -> bool:
	return way == Way.RETURNING


## The host's game went on without us. Unless he closed it, we keep knocking.
func go_back(why: String) -> void:
	if join == null or join.told_bye or join.myself.ticket == 0 or target == null:
		close(why)
		return
	_ticket = join.myself.ticket
	_ticket_from = target.key
	_back_until = Time.get_ticks_msec() + roundi(_tuning.return_seconds * 1000.0)
	way = Way.RETURNING
	join.leave()
	join = null
	_next_try = 0
	phone.miss(target, _tuning.return_seconds)
	_tell("The connection broke, but the game is still on. Getting back into %s's game...\nThe computer plays for you until then." % Menu.plain(target.title()))


func try_now() -> void:
	_next_try = 0
	phone.call_now(target)


func _try_again() -> void:
	var now: int = Time.get_ticks_msec()
	if connected():
		way = Way.NONE
		_say_where_we_are()
	elif now > _back_until:
		close("Could not get back in. If the game is still on, join it again and you get your place back.")
	elif target.is_on() and now >= _next_try:
		if target.doing not in [Friend.Doing.LOBBY, Friend.Doing.HOSTING]:
			close("The game is over.")
			return
		_next_try = now + roundi(_tuning.return_every * 1000.0)
		_enter()
		changed.emit()


## Words are left on the screen, to say why.
func close(words: String = "") -> void:
	step_back()
	if join != null and join.myself.in_match and target != null:
		# Should he come back, he gets his place.
		_ticket = join.myself.ticket
		_ticket_from = target.key
	if target != null:
		phone.stop_calling(target)
		phone.take_back(target)
	for who: Friend in expected():
		phone.stop_calling(who)
		phone.take_back(who)
	_fetching.clear()
	if link() != null:
		link().leave()
	host = null
	join = null
	target = null
	_gone_wrong = ""
	way = Way.NONE
	left = false
	_tell(words)


## The game is being closed.
func quit() -> void:
	close()
	phone.stop(true)


func _fail(why: String) -> void:
	if returning() and why == Link.NOBODY:
		# The next try is on its way.
		return
	# Not from inside the message that said so.
	_gone_wrong = why


func _tell(words: String, wrong: bool = false) -> void:
	status = words
	failed = wrong
	changed.emit()
