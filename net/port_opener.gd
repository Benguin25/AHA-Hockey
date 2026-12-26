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


func open(port: int) -> void:
	_port = port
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
	if address != "":
		address = ""
		_thread = Thread.new()
		_thread.start(_undo.bind(_port))
		_thread.wait_to_finish()
		_thread = null


static func _ask(port: int) -> String:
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
	if not outside.is_valid_ip_address() or Invite.is_private(outside) or Invite.is_tailscale(outside):
		router.delete_port_mapping(port, "UDP")
		return ""
	return outside


static func _undo(port: int) -> void:
	var router := UPNP.new()
	if router.discover(WAIT_MSEC) == UPNP.UPNP_RESULT_SUCCESS and router.get_gateway() != null:
		router.delete_port_mapping(port, "UDP")
