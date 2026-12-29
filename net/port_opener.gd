class_name PortOpener
extends RefCounted
## Asks the router to let a friend in (UPnP). Free and automatic, but many
## routers refuse. Runs on its own thread because routers answer slowly.

## Seconds the router keeps the port open if the game never closes it.
const LEASE: int = 4 * 60 * 60
const WAIT_MSEC: int = 2500

## The address friends use from outside, or empty if it did not work.
var address: String = ""
var done: bool = false
var _port: int = 0
var _thread: Thread
## The router that opened it, so closing it again takes no search.
var _router: UPNP
## Given up while their router was still thinking.
static var _late: Array[PortOpener] = []


func open(port: int) -> void:
	_port = port
	done = false
	_thread = Thread.new()
	_thread.start(_ask.bind(port))


## Call now and then. True once the router has answered or given up.
func poll() -> bool:
	if _thread != null and not _thread.is_alive():
		address = String(_thread.wait_to_finish())
		_thread = null
		done = true
	return done


func close() -> void:
	if _thread != null:
		address = String(_thread.wait_to_finish())
		_thread = null
	if address != "" and _router != null:
		_router.delete_port_mapping(_port, "UDP")
	address = ""
	_router = null


## The same without waiting for a router that is still thinking.
func close_later() -> void:
	if _thread != null and _thread.is_alive():
		_late.append(self)
	else:
		close()


static func mind_late() -> void:
	for one: PortOpener in _late.duplicate():
		if not one._thread.is_alive():
			_late.erase(one)
			one.close()


static func finish_late() -> void:
	for one: PortOpener in _late:
		one.close()
	_late.clear()


## On the thread. The router is only looked at from outside once this is over.
func _ask(port: int) -> String:
	var router := UPNP.new()
	if router.discover(WAIT_MSEC) != UPNP.UPNP_RESULT_SUCCESS or router.get_gateway() == null:
		return ""
	if not router.get_gateway().is_valid_gateway():
		return ""
	var answer: int = router.add_port_mapping(port, port, "AHA Hockey", "UDP", LEASE)
	if answer != UPNP.UPNP_RESULT_SUCCESS:
		# Some routers only accept ports that never run out.
		answer = router.add_port_mapping(port, port, "AHA Hockey", "UDP", 0)
	if answer != UPNP.UPNP_RESULT_SUCCESS:
		return ""
	var outside: String = router.query_external_address()
	# Behind a second router, or a provider that shares one address between houses,
	# the opened port leads nowhere.
	if not outside.is_valid_ip_address() or ":" in outside or Invite.is_private(outside) or Invite.is_tailscale(outside):
		router.delete_port_mapping(port, "UDP")
		return ""
	_router = router
	return outside
