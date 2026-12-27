extends SceneTree

# Workers haul metal. Soldiers hold, move, and attack from table orders.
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
	var soldier: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot == me.slot:
			soldier = unit
			break
	_check(soldier != null, "a soldier is on the table")
	root.size = Vector2i(1280, 720)
	await process_frame
	_point(soldier.global_position + Vector3(0.0, 0.6, 0.0))
	await _ticks(4)
	_click(soldier.global_position + Vector3(0.0, 0.6, 0.0), true)
	await _ticks(6)
	_click(soldier.global_position + Vector3(0.0, 0.6, 0.0), false)
	await _ticks(8)
	_check(me.selected == soldier, "clicking a soldier selects it")
	var start := soldier.position
	var dest := start + Vector3(-8.0 if me.slot == 0 else 8.0, 0.0, 6.0)
	Simulated.send_command(me.order_move, [soldier, dest])
	await _ticks(8)
	_check(soldier.duty == Soldier.Duty.MOVE, "a move order puts the soldier in MOVE")
	var walked := 0
	while soldier.position.distance_to(start) < 2.0 and walked < 20:
		await _ticks(30)
		walked += 1
	_check(soldier.position.distance_to(start) >= 2.0, "the ordered soldier walks toward the point")
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(4)
	var foe: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot != me.slot:
			foe = unit
	_check(foe != null, "an enemy soldier is on the table")
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(20.0, 0.05, 0.0)])
	Simulated.send_command(director.debug_teleport, [foe, Vector3(12.0, 0.05, 0.0)])
	await _ticks(4)
	var foe_hp := foe.hp
	Simulated.send_command(me.order_attack, [soldier, foe])
	await _ticks(8)
	_check(soldier.duty == Soldier.Duty.ATTACK, "an attack order puts the soldier in ATTACK")
	var shot := 0
	while foe.hp >= foe_hp and shot < 20:
		await _ticks(30)
		shot += 1
	_check(foe.hp < foe_hp, "the ordered soldier shoots the enemy")
	var ore := 0
	for deposit: Deposit in Simulated.find_all(Deposit):
		ore += deposit.remaining
	Simulated.send_command(director.debug_store, [me.slot, 1, 0])
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	var born := 0
	while Simulated.find_all(Worker).is_empty() and born < 30:
		await _ticks(60)
		born += 1
	_check(not Simulated.find_all(Worker).is_empty(), "the forge makes the ordered worker")
	var hauled := 0
	var left := ore
	while left >= ore and hauled < 40:
		await _ticks(60)
		left = 0
		for deposit: Deposit in Simulated.find_all(Deposit):
			left += deposit.remaining
		hauled += 1
	_check(left < ore, "the worker mines a deposit")
	var banked := 0
	while int(director.metal_bank.get(me.slot, 0)) <= 0 and banked < 40:
		await _ticks(60)
		banked += 1
	_check(int(director.metal_bank.get(me.slot, 0)) > 0, "the worker delivers metal to the bank")
	if not failed:
		print("AI PASS")
	quit(1 if failed else 0)


func _point(at: Vector3) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_camera_3d().unproject_position(at)
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _click(at: Vector3, pressed: bool) -> void:
	var screen := root.get_camera_3d().unproject_position(at)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = screen
	event.global_position = screen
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
