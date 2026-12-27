extends SceneTree

# Clouds, fog and buildings hide an enemy from the table, and a soldier leaves only with a clear line to its head.
var failed := false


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
	var me: Commander = Simulated.find_all(Commander)[0]
	var director: MatchDirector = Simulated.find_all(MatchDirector)[0]
	var rules: Rules = Simulated.find_all(Rules)[0]
	_check(Simulated.find_all(Building).size() == 6, "six buildings stand on the table")
	_check(Simulated.find_all(BoardTree).size() == 8, "eight trees stand on the table")
	_check(rules.weather == Rules.Weather.CLEAR and rules.clear_line(FocusHead.seat(me.slot), Vector3(0.0, 0.6, 0.0)), "clear weather leaves the middle of the table in view")

	var soldier: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == me.slot:
			soldier = s
			break
	Simulated.send_command(me.possess, [soldier])
	await _land(me)
	_check(me.mode == Commander.Mode.POSSESSED, "a soldier is possessed in clear weather")

	# Put a rain cloud on the line from this soldier up to its own head.
	Simulated.send_command(director.debug_set_weather, [Rules.Weather.RAIN])
	await _ticks(4)
	var eye := soldier.position + Vector3(0.0, Rules.EYE_H, 0.0)
	var head := FocusHead.seat(me.slot)
	var cloud: Cloud = null
	for c: Cloud in Simulated.find_all(Cloud):
		if not c.low:
			cloud = c
			break
	var along := eye.lerp(head, 0.35)
	Simulated.send_command(director.debug_place_cloud, [cloud, along])
	await _ticks(4)
	_check(rules.blocker(eye, head) == "cloud", "a rain cloud stands between the soldier and its head")
	_look_at(head)
	await _ticks(4)
	await _tap(KEY_Q)
	_check(me.mode == Commander.Mode.POSSESSED and me.leave_blocked > 0.0, "hopping at the head through a cloud does not leave")

	# Slide the cloud off that line. The same hop then leaves.
	Simulated.send_command(director.debug_place_cloud, [cloud, along + Vector3(40.0, 0.0, 0.0)])
	await _ticks(4)
	_check(rules.clear_line(eye, head), "moving the cloud opens the line to the head")
	_look_at(head)
	await _ticks(4)
	await _tap(KEY_Q)
	var leave_deadline := Time.get_ticks_msec() + 10000
	while me.mode == Commander.Mode.LEAVING and Time.get_ticks_msec() < leave_deadline:
		await process_frame
	_check(me.mode == Commander.Mode.TABLE, "hopping at the head through a gap returns to the table")

	Simulated.send_command(director.debug_set_weather, [Rules.Weather.FOG])
	await _ticks(4)
	Simulated.send_command(me.possess, [soldier])
	await _land(me)
	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	await _tap(KEY_Q)
	_check(me.mode == Commander.Mode.POSSESSED, "fog keeps a soldier from leaving")

	# Inside fog a soldier still sees a short way, and loses the enemy past that.
	var bank: Cloud = null
	for c: Cloud in Simulated.find_all(Cloud):
		if c.low:
			bank = c
			break
	var stand := Vector3(bank.position.x, 0.05, bank.position.z)
	Simulated.send_command(director.debug_teleport, [soldier, stand])
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(6)
	var foe: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot != me.slot:
			foe = s
	Simulated.send_command(director.debug_teleport, [foe, stand + Vector3(8.0, 0.0, 0.0)])
	await _ticks(6)
	_check(foe.visible, "in fog a soldier still sees an enemy a short way off")
	Simulated.send_command(director.debug_teleport, [foe, stand + Vector3(Rules.FOG_SIGHT + 4.0, 0.0, 0.0)])
	await _ticks(6)
	_check(not foe.visible, "in fog a soldier loses an enemy past the short way")

	var building: Building = Simulated.find_all(Building)[0]
	var beside := building.position + Vector3(6.0, 0.05, 0.0)
	Simulated.send_command(director.debug_set_weather, [Rules.Weather.CLEAR])
	Simulated.send_command(director.debug_teleport, [soldier, beside])
	await _ticks(6)
	var start := soldier.position
	current_scene.get_node("MacroRig").set("_yaw", -PI * 0.5)
	_key(KEY_A, true)
	await _ticks(40)
	_key(KEY_A, false)
	_check(soldier.position.x > building.position.x + 3.5, "a soldier cannot walk through a building")
	_check(soldier.position.distance_to(start) > 0.2, "the soldier did move before the building stopped it")

	var wall_from := building.position + Vector3(6.0, 1.15, 2.0)
	var wall_to := building.position + Vector3(-6.0, 1.15, 2.0)
	_check(rules.blocker(wall_from, wall_to) == "building", "a building wall still blocks sight")
	var view_from := building.position + Vector3(6.0, 1.15, 0.0)
	var view_to := building.position + Vector3(-6.0, 1.15, 0.0)
	_check(rules.clear_line(view_from, view_to), "a viewport lets sight through the building")
	var door_from := building.position + Vector3(0.0, 1.15, 6.0)
	var door_to := building.position + Vector3(0.0, 1.15, 1.0)
	_check(rules.clear_line(door_from, door_to), "the door lets sight into the building")

	Simulated.send_command(director.debug_teleport, [soldier, building.position + Vector3(0.0, 0.05, 4.5)])
	await _ticks(6)
	current_scene.get_node("MacroRig").set("_yaw", 0.0)
	_key(KEY_W, true)
	await _ticks(80)
	_key(KEY_W, false)
	_check(absf(soldier.position.x - building.position.x) < 3.4 and absf(soldier.position.z - building.position.z) < 2.4, "a soldier can walk in the door")

	var tree: BoardTree = Simulated.find_all(BoardTree)[0]
	Simulated.send_command(director.debug_teleport, [soldier, tree.position + Vector3(4.0, 0.05, 0.0)])
	await _ticks(6)
	start = soldier.position
	current_scene.get_node("MacroRig").set("_yaw", -PI * 0.5)
	_key(KEY_A, true)
	await _ticks(40)
	_key(KEY_A, false)
	_check(soldier.position.x > tree.position.x + 1.4, "a soldier cannot walk through a tree")
	_check(soldier.position.distance_to(start) > 0.2, "the soldier did move before the tree stopped it")
	if not failed:
		print("SIGHT PASS")
	quit(1 if failed else 0)


func _land(commander: Commander) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while commander.mode != Commander.Mode.POSSESSING and commander.mode != Commander.Mode.POSSESSED and Time.get_ticks_msec() < deadline:
		await process_frame
	while commander.mode == Commander.Mode.POSSESSING and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame


func _look_at(at: Vector3) -> void:
	var rig := current_scene.get_node("MacroRig")
	var dir := root.get_camera_3d().global_position.direction_to(at)
	rig.set("_yaw", atan2(-dir.x, -dir.z))
	rig.set("_pitch", clampf(asin(dir.y), -1.2, 1.4))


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
	var deadline := Time.get_ticks_msec() + 10000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
