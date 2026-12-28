extends SceneTree
## How long online play takes to answer, on a pretend bad line, in about a minute.
## Args after "--": ping loss five(0|1) seed sides seconds. Sides is one digit for each
## friend: 0 with the host, 1 against him. A letter b after a digit gives that one a
## bad line of his own (250 ms, 8% lost, stalls), and leaves the rest as they are.
## Run: godot --headless --path . -s res://tools/net_lag.gd -- 120 2 0 3 101 120


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var ping: float = float(a[0])
	var rules: Array[int] = GameSettings.new().rules()
	if a[2] == "1":
		rules = [1, 3, 1, 1, 2, 3, 3, 2, 3, 2]
	var sides: Array[int] = []
	var bad: Array[int] = []
	for letter: String in a[4]:
		if letter == "b":
			bad.append(sides.size() - 1)
		else:
			sides.append(int(letter))
	var m := NetMatch.new(ping, ping / 8.0, float(a[1]), Link.Mode.VERSUS, int(a[3]), rules, null, sides)
	if not m.problems.is_empty():
		print("RESULT problem: ", m.problems)
	for which: int in bad:
		m.pals[which].tuning.fake_ping = 250.0
		m.pals[which].tuning.fake_jitter = 60.0
		m.pals[which].tuning.fake_loss = 8.0
		m.pals[which].tuning.fake_stall = 400.0
	var ticks: int = 60 * int(a[5])
	var cost: Array[float] = []
	for i: int in ticks:
		m.wait()
		var from: int = Time.get_ticks_usec()
		m._tick_host()
		cost.append(float(Time.get_ticks_usec() - from))
		for k: int in m.pals.size():
			m._tick_friend(k)
	for k: int in m.pals.size():
		var p: NetMatch.Pal = m.pals[k]
		print("RESULT %s ping %s loss %s five %s friend %d%s | key to host %s | others behind %s | own corr %.3f / %.3f | jump99 %.3f puck99 %.3f" % [a[4], a[0], a[1], a[2], k + 1, " BAD" if k in bad else "",
			_pair(p.key_delay), _pair(p.view_delay), NetMatch.share_of(p.link.corrections, 0.5), NetMatch.share_of(p.link.corrections, 0.95),
			NetMatch.share_of(p.jumps, 0.99), NetMatch.share_of(p.puck_jumps, 0.99)])
	var sum: float = 0.0
	for size: float in m.sizes:
		sum += size
	print("RESULT %s ping %s five %s all: bytes %s max %.0f, host sends %.0f KB/s, host tick %s us, same skater %d" % [a[4], a[0], a[2],
		_pair(m.sizes), NetMatch.share_of(m.sizes, 1.0), (sum + m.sizes.size() * 40.0) / (ticks / 60.0) / 1000.0, _pair(cost), m.shared])
	quit()


static func _pair(v: Array[float]) -> String:
	return "%.1f / %.1f" % [NetMatch.share_of(v, 0.5), NetMatch.share_of(v, 0.95)]
