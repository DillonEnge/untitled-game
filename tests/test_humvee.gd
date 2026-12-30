extends "res://tests/harness.gd"

# Forge humvee, board, drive faster than a walk, stop at oil, cross a bridge, leave.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var hud := current_scene.get_node("Hud")
	var humvee_button: Button = null
	for node in hud.find_children("*", "Button", true, false):
		if (node as Button).text == "Humvee":
			humvee_button = node
	_check(humvee_button != null, "the table shows a Humvee order")
	humvee_button.pressed.emit()
	await _ticks(4)
	_check(str(director.forge_queue.get(me.slot, "")) == "H", "the Humvee button queues a humvee")
	await _ticks(30)
	_check(Simulated.find_all(Humvee).is_empty(), "an empty bank does not build the humvee")
	Simulated.send_command(director.debug_store, [me.slot, 2, 0])
	await _ticks(30)
	_check(Simulated.find_all(Humvee).is_empty() and str(director.forge_queue.get(me.slot, "")) == "H", "two metal is not enough for a humvee")
	Simulated.send_command(director.debug_store, [me.slot, 1, 0])
	var born := Time.get_ticks_msec() + 40000
	while Simulated.find_all(Humvee).is_empty() and Time.get_ticks_msec() < born:
		await process_frame
	_check(Simulated.find_all(Humvee).size() == 1, "the forge builds the humvee once the bank holds 3 metal")
	_check(int(director.metal_bank.get(me.slot, 0)) == 0, "the forge spends 3 metal on the humvee")
	if Simulated.find_all(Humvee).is_empty():
		quit(1)
		return
	var humvee: Humvee = Simulated.find_all(Humvee)[0]
	await _until(func() -> bool: return not humvee.rolls, 15.0)
	var soldier: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot == me.slot and unit.hp > 0:
			soldier = unit
			break
	_check(soldier != null and soldier.duty == Soldier.Duty.HOLD, "an unordered soldier can be sent to the humvee")
	await _send(soldier, humvee.global_position)
	var boarded := Time.get_ticks_msec() + 40000
	while soldier.ride == null and Time.get_ticks_msec() < boarded:
		await process_frame
	_check(soldier.ride == humvee and humvee.driver == soldier, "the soldier boards the humvee")
	var walker: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot == me.slot and unit != soldier and unit.hp > 0:
			walker = unit
			break
	var along := Vector3(-18.0 if me.slot == 0 else 18.0, 0.0, 0.0)
	await _send(walker, walker.position + along)
	await _drive(humvee, humvee.position + along)
	var drive_from := humvee.position
	var walk_from := walker.position
	await _ticks(50)
	var driven := Vector2(humvee.position.x, humvee.position.z).distance_to(Vector2(drive_from.x, drive_from.z))
	var walked := Vector2(walker.position.x, walker.position.z).distance_to(Vector2(walk_from.x, walk_from.z))
	_check(driven > walked + 2.0, "the humvee covers more ground than a walking soldier")
	var bank := Rules.RIVER_HX + 6.0
	var near := Vector3(bank if me.slot == 0 else -bank, 0.0, 0.0)
	Simulated.send_command(director.debug_teleport, [soldier, near])
	await _ticks(4)
	humvee.position = near
	soldier.position = near
	var across := Vector3(-bank, 0.0, 0.0) if me.slot == 0 else Vector3(bank, 0.0, 0.0)
	await _drive(humvee, across)
	await _ticks(180)
	_check((humvee.position.x > Rules.RIVER_HX) == (me.slot == 0), "with no bridge the humvee stays on its bank")
	Simulated.send_command(director.debug_plant_bridge, [me.slot])
	await _ticks(8)
	await _drive(humvee, across)
	var crossed := Time.get_ticks_msec() + 40000
	while (humvee.position.x > 0.0) == (me.slot == 0) and Time.get_ticks_msec() < crossed:
		await process_frame
	_check((humvee.position.x > 0.0) != (me.slot == 0), "a built bridge lets the humvee cross")
	var rules: Rules = Simulated.find_all(Rules)[0]
	_check(is_equal_approx(rules.climb(Vector3.ZERO), Rules.BRIDGE_TOP) and rules.climb(Vector3(0.0, 0.0, 3.0)) == 0.0, "its planks carry what is on them")
	await _press(KEY_G)
	_check(humvee.driver == null and soldier.ride == null, "leaving puts the soldier back on the table")
	_check(soldier.hp > 0, "the driver is still alive after leaving")
	_finish("HUMVEE")
