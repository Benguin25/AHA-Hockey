extends "res://tools/smash_look.gd"
## Pictures of the button that skips: over the intro, a replay, and a replay online.
## Run: tools/draw.sh res://tools/skip_card_look.tscn


func _play() -> void:
	_main.settings.refs = 0
	_main.start(false, true)
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.light.set_quality(0)
	for i: int in 20:
		_main._process(MatchSim.DT)
	await _shoot("intro")
	_main._skip_shot()
	var sim: MatchSim = _main.sim
	_idle.clear()
	_idle.resize(sim.skaters.size())
	for i: int in 60 * 400:
		if _main._is_replay_due():
			break
		_tick()
	_main._start_replay()
	for i: int in 60:
		_main._process(MatchSim.DT)
	await _shoot("replay")
	var names: PackedStringArray = ["Buddy", "Zed the Long Named", "Moe"]
	var done: Array[bool] = [true, false, false]
	_main._skip_card.offer(false, names, done, false, 0.0)
	await _shoot("online")
	_main._skip_card.offer(false, names, done, true, 0.0)
	await _shoot("online_mine")
	Pad.on = true
	_main._skip_card.offer(false, names, done, false, 0.0)
	await _shoot("online_pad")
	_main._skip_card.offer(false, [], [], false, 0.0)
	await _shoot("pad")
	get_tree().quit()


func _shoot(title: String) -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + "skip_%s.png" % title)
	RenderingServer.render_loop_enabled = false
	print("ok    ", title)
