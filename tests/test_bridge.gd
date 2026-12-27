extends SceneTree

# Plays the river: blocked without a bridge, crossed over a planned and built one, blocked again once it is shot down.
var failed := false
var me: Commander
var director: MatchDirector
# Where the last walk was with the key still held, so a soldier sinking in and snapping back is caught.
var pushed_x := 0.0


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
	var bank := Rules.RIVER_HX + 0.3
	var left := Simulated.find_all(Deposit).filter(func(d: Deposit) -> bool: return d.position.x > bank).size()
	_check(left == Rules.DEPOSIT_COUNT / 2, "each bank has half of the metal")
	_point_at(Vector3(0.0, 0.0, 20.0))
	await _tap(KEY_B)
	_point_at(Vector3(0.0, 0.0, 10.0))
	await _tap(KEY_B)
	_check(_bridges().size() == 1, "a side has one plan at a time")
	if _bridges().is_empty():
		quit(1)
		return
	var bridge: Bridge = _bridges()[0]
	_check(absf(bridge.position.z - 10.0) < 0.5, "pressing B again moves the plan")
	var soldier: Soldier = Simulated.find_all(Soldier)[0]
	_point_at(soldier.global_position)
	await _tap(KEY_E)
	await _land(me)
	soldier = me.possessed
	if soldier == null:
		_check(false, "a soldier is possessed")
		quit(1)
		return
	for z: float in [10.0, -Rules.TABLE_HZ + 0.4, Rules.TABLE_HZ - 0.4]:
		await _walk_from(soldier, Vector3(8.0, 0.05, z), 90)
		_check(minf(soldier.position.x, pushed_x) >= bank - 0.01, "the oil stops a soldier at z %.0f" % z)
	var ore: Deposit = null
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.position.x > bank and (ore == null or deposit.remaining > ore.remaining):
			ore = deposit
	for i in Rules.BRIDGE_COST:
		_check(not bridge.built(), "the bridge is unfinished with %d metal" % bridge.metal)
		for deposit: Deposit in Simulated.find_all(Deposit):
			if deposit.position.x > bank and deposit.remaining > 0:
				ore = deposit
		await _move(soldier, ore.position + Vector3(1.0, 0.05, 0.0))
		await _tap(KEY_F)
		await _move(soldier, Vector3(6.0, 0.05, 10.0))
		await _tap(KEY_R)
	_check(bridge.built() and me.carry_metal == 0, "carried metal finishes the bridge")
	await _walk_from(soldier, Vector3(8.0, 0.05, 10.0), 200)
	_check(soldier.position.x < -bank, "a soldier walks over the finished bridge")
	await _walk_from(soldier, Vector3(8.0, 0.05, 30.0), 90)
	_check(soldier.position.x >= bank - 0.01, "the oil still blocks away from the bridge")
	await _move(soldier, Vector3(1.0, 0.05, 10.0))
	_check(absf(soldier.position.x - 1.0) < 0.1, "a soldier can stand on the bridge")
	_key(KEY_A, true)
	await _ticks(60)
	_key(KEY_A, false)
	_check(absf(soldier.position.z - bridge.position.z) <= Rules.BRIDGE_HZ + 0.01, "a soldier cannot walk off the side of the bridge")
	var other: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s != soldier:
			other = s
	await _move(other, Vector3(-1.0, 0.05, 10.0))
	await _move(soldier, Vector3(10.0, 0.05, 20.0))
	_look_at(Vector3(3.0, 0.1, 10.0))
	_mouse(true)
	await _ticks(30)
	_check(is_instance_valid(bridge) and bridge.hp < Rules.BRIDGE_HP, "shots damage the bridge")
	var deadline := Time.get_ticks_msec() + 30000
	while not _bridges().is_empty() and Time.get_ticks_msec() < deadline:
		await _ticks(10)
	_mouse(false)
	await _ticks(6)
	_check(_bridges().is_empty(), "enough shots bring the bridge down")
	_check(absf(other.position.x) >= bank - 0.01, "a soldier on a falling bridge ends up on a bank")
	await _walk_from(soldier, Vector3(8.0, 0.05, 10.0), 90)
	_check(soldier.position.x >= bank - 0.01, "the oil blocks again without the bridge")
	if not failed:
		print("BRIDGE PASS")
	quit(1 if failed else 0)


func _bridges() -> Array:
	return Simulated.find_all(Bridge)


func _move(soldier: Soldier, at: Vector3) -> void:
	Simulated.send_command(director.debug_teleport, [soldier, at])
	await _ticks(8)


# Walks toward the enemy side for a while.
func _walk_from(soldier: Soldier, at: Vector3, ticks: int) -> void:
	await _move(soldier, at)
	current_scene.get_node("MacroRig").set("_yaw", PI * 0.5)
	_key(KEY_W, true)
	await _ticks(ticks)
	pushed_x = soldier.position.x
	_key(KEY_W, false)
	await _ticks(4)


func _mouse(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _look_at(at: Vector3) -> void:
	var rig := current_scene.get_node("MacroRig")
	var dir := root.get_camera_3d().global_position.direction_to(at)
	rig.set("_yaw", atan2(-dir.x, -dir.z))
	rig.set("_pitch", clampf(asin(dir.y), -1.2, 1.4))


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


func _land(commander: Commander) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while commander.mode == Commander.Mode.POSSESSING and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 10000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
