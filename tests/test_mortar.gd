extends "res://tests/harness.gd"

# Plans a mortar on the own bank, lets a worker finish it, and auto-fires only with a nearby crew and a reticle.


func _run() -> void:
	if not await _boot():
		return
	_check(Simulated.find_all(Mortar).is_empty(), "a match starts with no mortar")
	var bank := Rules.RIVER_HX + 8.0
	var own := bank if me.slot == 0 else -bank
	_point_at(Vector3(-own, 0.0, -16.0))
	await _press(KEY_M)
	_check(_mortars().is_empty(), "the enemy bank does not take a mortar plan")
	_point_at(Vector3(own, 0.0, -20.0))
	await _press(KEY_M)
	_point_at(Vector3(own, 0.0, -16.0))
	await _press(KEY_M)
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
	while is_instance_valid(mortar) and not mortar.built() and built < 480:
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
	var soldier: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot == me.slot:
			soldier = unit
			break
	_check(soldier != null, "a soldier is on the table")
	_point_at(soldier.global_position + Vector3(0.0, 0.6, 0.0))
	await _click(soldier.global_position + Vector3(0.0, 0.6, 0.0))
	_check(me.selected == soldier, "clicking a soldier selects it")
	var stood := soldier.position
	_point_at(Vector3(own, 0.0, 0.0))
	await _press(KEY_M)
	await _ticks(8)
	_check(me.aiming and not mortar.aimed, "M on a built mortar starts the aim")
	await _click(Vector3(own, 0.0, 0.0))
	_check(not mortar.aimed, "own ground does not take the reticle")
	_check(soldier.position.distance_to(stood) < 0.4, "an aim click does not move the selected soldier")
	var aim := Vector3(-own, 0.0, 12.0)
	_point_at(aim)
	await _ticks(4)
	await _click(aim)
	_check(mortar.aimed and Vector2(mortar.aim.x - aim.x, mortar.aim.z - aim.z).length() < 1.5, "a click on enemy ground locks the reticle")
	_check(not me.aiming, "locking the aim ends the follow")
	_check(soldier.duty != Soldier.Duty.MOVE, "locking the aim does not order the selected soldier")
	_check(Simulated.find_all(Shell).is_empty(), "setting the reticle does not fire")
	Simulated.send_command(director.debug_store, [me.slot, Rules.SHELL_METAL, 0])
	await _ticks(20)
	_check(Simulated.find_all(Shell).is_empty(), "a mortar with no crew does not fire")
	# Close enough that a click on the mortar is also near the soldier.
	await _teleport(soldier, mortar.position + Vector3(5.0, 0.05, 0.0))
	await _send(soldier, mortar.global_position)
	_check(mortar.crew == soldier, "a soldier beside the mortar can be sent to crew it")
	var walked := 0
	while is_instance_valid(mortar) and not mortar.crewed() and walked < 240:
		await _ticks(30)
		walked += 1
	_check(is_instance_valid(mortar) and mortar.crewed(), "the assigned soldier reaches the mortar")
	Simulated.send_command(director.debug_store, [me.slot, Rules.SHELL_METAL, 0])
	var shot := 0
	while Simulated.find_all(Shell).is_empty() and shot < 40:
		await _ticks(30)
		shot += 1
	_check(Simulated.find_all(Shell).size() == 1, "a crewed mortar fires on its own")
	if not Simulated.find_all(Shell).is_empty():
		var shell: Shell = Simulated.find_all(Shell)[0]
		var miss := Vector2(shell.target.x - aim.x, shell.target.z - aim.z).length()
		_check(miss <= Rules.MORTAR_SCATTER + 0.05, "the shell lands within the scatter of the chosen point")
	_finish("MORTAR")


func _mortars() -> Array:
	return Simulated.find_all(Mortar)
