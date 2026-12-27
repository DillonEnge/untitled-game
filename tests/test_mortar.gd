extends SceneTree

# Plans a mortar on the own bank, lets a worker finish it, and fires only with a nearby crew.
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
	_check(Simulated.find_all(Mortar).is_empty(), "a match starts with no mortar")
	var bank := Rules.RIVER_HX + 8.0
	var own := bank if me.slot == 0 else -bank
	_point_at(Vector3(-own, 0.0, -16.0))
	await _tap(KEY_M)
	_check(_mortars().is_empty(), "the enemy bank does not take a mortar plan")
	_point_at(Vector3(own, 0.0, -20.0))
	await _tap(KEY_M)
	_point_at(Vector3(own, 0.0, -16.0))
	await _tap(KEY_M)
	_check(_mortars().size() == 1, "a side has one mortar plan at a time")
	if _mortars().is_empty():
		quit(1)
		return
	var mortar: Mortar = _mortars()[0]
	_check(absf(mortar.position.z + 16.0) < 0.6, "pressing M again moves the plan")
	_check(not mortar.built(), "the plan starts unfinished")
	Simulated.send_command(director.debug_store, [me.slot, 1, 1])
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	var born := 0
	while Simulated.find_all(Worker).is_empty() and born < 40:
		await _ticks(60)
		born += 1
	_check(not Simulated.find_all(Worker).is_empty(), "the forge makes a worker to build the mortar")
	var built := 0
	while is_instance_valid(mortar) and not mortar.built() and built < 160:
		await _ticks(60)
		built += 1
	if not is_instance_valid(mortar) or not mortar.built():
		print("mortar metal %s at %.1f %.1f" % [mortar.metal if is_instance_valid(mortar) else -1, mortar.position.x if is_instance_valid(mortar) else 0.0, mortar.position.z if is_instance_valid(mortar) else 0.0])
		for worker: Worker in Simulated.find_all(Worker):
			print("worker s%d %s carry %d at %.1f %.1f" % [worker.team_slot, Worker.Job.find_key(worker.job), worker.carry_metal, worker.position.x, worker.position.z])
	_check(is_instance_valid(mortar) and mortar.built(), "a worker finishes the mortar with carried metal")
	if not is_instance_valid(mortar) or not mortar.built():
		quit(1)
		return
	_point_at(Vector3(-own, 0.0, 0.0))
	await _tap(KEY_M)
	await _ticks(8)
	_check(Simulated.find_all(Shell).is_empty(), "a mortar with no crew does not fire")
	var soldier: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot == me.slot:
			soldier = unit
			break
	Simulated.send_command(me.order_crew, [soldier, mortar])
	var walked := 0
	while is_instance_valid(mortar) and not mortar.crewed() and walked < 80:
		await _ticks(30)
		walked += 1
	_check(is_instance_valid(mortar) and mortar.crewed(), "the assigned soldier reaches the mortar")
	var aim := Vector3(-own, 0.0, 12.0)
	_point_at(aim)
	await _tap(KEY_M)
	await _ticks(8)
	_check(Simulated.find_all(Shell).size() == 1, "a crewed mortar fires")
	if not Simulated.find_all(Shell).is_empty():
		var shell: Shell = Simulated.find_all(Shell)[0]
		var miss := Vector2(shell.target.x - aim.x, shell.target.z - aim.z).length()
		_check(miss <= Rules.MORTAR_SCATTER * 1.5, "the shell lands within the scatter of the chosen point")
	if not failed:
		print("MORTAR PASS")
	quit(1 if failed else 0)


func _mortars() -> Array:
	return Simulated.find_all(Mortar)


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
