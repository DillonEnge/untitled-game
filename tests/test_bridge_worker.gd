extends SceneTree

# Plans a bridge from the table and lets a worker finish it with carried metal.
var failed := false
var me: Commander
var director: MatchDirector


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	var startup_deadline := Time.get_ticks_msec() + 30000
	while current_scene == null or Match.tick < 20:
		if Time.get_ticks_msec() >= startup_deadline:
			printerr("Timed out waiting for the main scene and the first match tick")
			quit(1)
			return
		await process_frame
	root.size = Vector2i(1280, 720)
	await process_frame
	me = Simulated.find_all(Commander)[0]
	director = Simulated.find_all(MatchDirector)[0]
	_point_at(Vector3(0.0, 0.0, 10.0))
	await _tap(KEY_B)
	_check(_bridges().size() == 1, "the table plans a bridge")
	if _bridges().is_empty():
		quit(1)
		return
	var bridge: Bridge = _bridges()[0]
	_check(not bridge.built(), "the plan starts unfinished")
	Simulated.send_command(director.debug_store, [me.slot, 1, 1])
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	var born := 0
	while Simulated.find_all(Worker).is_empty() and born < 40:
		await _ticks(60)
		born += 1
	_check(not Simulated.find_all(Worker).is_empty(), "the forge makes a worker to build the bridge")
	var built := 0
	while is_instance_valid(bridge) and not bridge.built() and built < 160:
		await _ticks(60)
		built += 1
	if not is_instance_valid(bridge) or not bridge.built():
		print("bridge metal %s z %s tick %d waited %d" % [bridge.metal if is_instance_valid(bridge) else -1, bridge.position.z if is_instance_valid(bridge) else 0.0, Match.tick, built])
		for worker: Worker in Simulated.find_all(Worker):
			var ore_at := worker.ore.position if worker.ore != null and is_instance_valid(worker.ore) else Vector3.ZERO
			print("worker s%d %s carry %d at %.1f %.1f ore %.1f %.1f" % [worker.team_slot, Worker.Job.find_key(worker.job), worker.carry_metal, worker.position.x, worker.position.z, ore_at.x, ore_at.z])
		for deposit: Deposit in Simulated.find_all(Deposit):
			print("deposit left %d at %.1f %.1f" % [deposit.remaining, deposit.position.x, deposit.position.z])
	_check(is_instance_valid(bridge) and bridge.built(), "a worker finishes the bridge with carried metal")
	if not failed:
		print("BRIDGE WORKER PASS")
	quit(1 if failed else 0)


func _bridges() -> Array:
	return Simulated.find_all(Bridge)


func _point_at(at: Vector3) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_camera_3d().unproject_position(at)
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(key: Key) -> void:
	_key(key, true)
	await _ticks(6)
	_key(key, false)
	await _ticks(6)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 20000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
