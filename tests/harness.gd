extends SceneTree

# What every test shares: start the game, wait for the match, play with real keys and clicks, and report.
var failed := false
var me: Commander
var director: MatchDirector
var orders: Orders
var level := true
var spend := true


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	pass


# Waits for the first ticks of the match, then fills in me and director. Quits when the match never starts.
func _boot() -> bool:
	var deadline := Time.get_ticks_msec() + 30000
	while current_scene == null or Match.tick < 20 or Simulated.find_all(Commander).is_empty():
		if Time.get_ticks_msec() >= deadline:
			printerr("Timed out waiting for the main scene and the first match tick")
			quit(1)
			return false
		await process_frame
	me = Simulated.find_all(Commander)[0]
	director = Simulated.find_all(MatchDirector)[0]
	orders = current_scene.get_node("Orders")
	# Most tests measure in straight lines. test_hills has the real ground.
	if level:
		Simulated.send_command(director.debug_level, [])
		await _ticks(4)
	# Units act on an order at once, but in test_mic.
	Simulated.send_command(director.debug_quick, [0.0])
	# Forges work without an operator, but in test_operator.
	Simulated.send_command(director.debug_self_run, [true])
	# Tests count metal from nothing. test_reserve has what a match starts with.
	if spend:
		for slot in 2:
			Simulated.send_command(director.debug_store, [slot, -Rules.METAL_KEEP, 0])
	await _ticks(2)
	# Clicks need a real screen size, and a headless window starts tiny.
	root.size = Vector2i(1280, 720)
	await process_frame
	return true


func _finish(what: String) -> void:
	if not failed:
		print("%s PASS" % what)
	quit(1 if failed else 0)


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 20000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


# Waits out the flight into a soldier.
func _land() -> void:
	await _leave_mode(Commander.Mode.POSSESSING)


# Waits out the flight back to the table.
func _land_table() -> void:
	await _leave_mode(Commander.Mode.LEAVING)
	# Keys are held back for 0.6 real seconds after stepping in. A fast machine plays the way in and out in less.
	orders.stepping = 0


# From inside a soldier back to the table, by a hop at its own head.
func _go_home() -> void:
	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	await _press(KEY_Q)
	await _land_table()
	_check(me.mode == Commander.Mode.TABLE, "a hop at its own head leads home")


func _leave_mode(mode: Commander.Mode) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while me.mode == mode and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _press(key: Key) -> void:
	_key(key, true)
	await _ticks(6)
	_key(key, false)
	await _ticks(6)


func _mouse(pressed: bool, which := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = which
	event.pressed = pressed
	event.position = root.get_mouse_position()
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _point_at(at: Vector3) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_camera_3d().unproject_position(at)
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _click(at: Vector3) -> void:
	_point_at(at)
	await _ticks(2)
	_mouse(true)
	await _ticks(6)
	_mouse(false)
	await _ticks(6)


func _look_at(at: Vector3) -> void:
	var rig := current_scene.get_node("MacroRig")
	var dir := root.get_camera_3d().global_position.direction_to(at)
	rig.set("_yaw", atan2(-dir.x, -dir.z))
	rig.set("_pitch", clampf(asin(dir.y), -1.2, 1.4))


# Aims at a soldier: with the pointer from the table, with the crosshair from inside another one.
func _aim_at(soldier: Soldier) -> void:
	if me.mode == Commander.Mode.POSSESSED:
		_look_at(soldier.global_position + Vector3(0.0, 0.6, 0.0))
	else:
		_point_at(soldier.global_position)
	await _ticks(4)


# E from the table, Q from inside another soldier. The flight is still under way when this returns.
func _possess(soldier: Soldier) -> void:
	# Fog would keep it out, or cut it off later. test_sight has that.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _aim_at(soldier)
	await _press(KEY_Q if me.mode == Commander.Mode.POSSESSED else KEY_E)


# Selects a soldier, then right-clicks the ground, enemy, MLRS or humvee it is sent to.
func _send(soldier: Soldier, at: Vector3) -> void:
	# A cloud that drifts by would hide the soldier from the click.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _ticks(2)
	await _click(soldier.global_position)
	await _order(at)


func _order(at: Vector3) -> void:
	_point_at(at)
	await _ticks(2)
	_mouse(true, MOUSE_BUTTON_RIGHT)
	await _ticks(6)
	_mouse(false, MOUSE_BUTTON_RIGHT)
	await _ticks(6)


# The key picks what to place, and a click places it. A refused place is put away again.
func _place(key: Key, at: Vector3) -> void:
	await _press(key)
	await _click(at)
	orders.placing = ""


# Plans trenches by clicks, from the first spot past each of the others.
func _trenches(spots: Array[Vector3]) -> void:
	await _press(KEY_T)
	for spot in spots:
		await _click(spot)
	orders.placing = ""
	await _ticks(4)


func _drive(humvee: Humvee, at: Vector3) -> void:
	await _click(humvee.global_position)
	await _order(at)


func _teleport(soldier: Soldier, at: Vector3) -> void:
	Simulated.send_command(director.debug_teleport, [soldier, at])
	await _ticks(8)


# Removes every worker, for tests that count workers or need a bank nobody else fills.
func _dismiss_workers() -> void:
	Simulated.send_command(director.debug_kill_workers, [])
	await _ticks(4)
	_check(Simulated.find_all(Worker).is_empty(), "no worker is on the table")


# This side's first worker, not the one at the forge.
func _own_worker() -> Worker:
	for worker: Worker in Simulated.find_all(Worker):
		if worker.team_slot == me.slot and worker.hp > 0 and worker.task != "F":
			return worker
	return null


# Sends this side's worker to build its plan of this kind.
func _put_to_build(kind: String) -> void:
	Simulated.send_command(me.send_build, [_own_worker(), kind])
	await _ticks(4)


# This side's first soldier, or the first one that is not the given one.
func _own_soldier(other: Soldier = null) -> Soldier:
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot == me.slot and soldier != other and soldier.hp > 0:
			return soldier
	return null


func _enemy_heart() -> Heart:
	for heart: Heart in Simulated.find_all(Heart):
		if heart.slot != me.slot:
			return heart
	return null


# A new match against the bot.
func _play_bot() -> Commander:
	(current_scene.get_node("Menu").get("_bot") as Button).pressed.emit()
	var deadline := Time.get_ticks_msec() + 15000
	await create_timer(0.5).timeout
	while Time.get_ticks_msec() < deadline and (Match.tick < 20 or Match.tick > 3000 or Ui.me() == null or Bot.side() == null):
		await process_frame
	me = Ui.me()
	director = Simulated.find_all(MatchDirector)[0]
	return Bot.side()


# Waits for something a bot does from the table. While it is in a soldier it orders nobody, so that time does not count.
func _until_bot(done: Callable, seconds: float) -> void:
	var table := 0.0
	var last := Match.time
	var longest := Match.time + seconds + 300.0
	while not done.call() and table < seconds and Match.time < longest and Bot.side() != null:
		await process_frame
		if Bot.side() != null and Bot.side().mode == Commander.Mode.TABLE:
			table += Match.time - last
		last = Match.time


func _until(done: Callable, seconds: float) -> void:
	var end := Match.time + seconds
	var deadline := Time.get_ticks_msec() + 60000
	while not done.call() and Match.time < end and Time.get_ticks_msec() < deadline:
		await process_frame
