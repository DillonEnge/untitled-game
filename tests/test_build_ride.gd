extends "res://tests/harness.gd"

# Workers in a humvee build plans with it, from the metal at the base or from a vein. And a squad on its way has one line.


func _run() -> void:
	if not await _boot():
		return
	var side := 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3(90.0 * side, 0.0, 0.0), 120.0])
	Simulated.send_command(director.debug_spawn_humvee, [me.slot])
	Simulated.send_command(director.debug_store, [me.slot, 9, 0])
	for i in 3:
		Simulated.send_command(director.debug_order, [me.slot, "W"])
	var hands := func() -> Array: return Simulated.find_all(Worker).filter(func(w: Worker) -> bool: return w.team_slot == me.slot and w.task != "F" and w.belt <= 0.0)
	await _until(func() -> bool: return hands.call().size() >= 3, 90.0)
	var crew: Array = hands.call().slice(0, 3)
	var ride: Humvee = Simulated.find_all(Humvee)[0]
	await _until(func() -> bool: return ride.belt <= 0.0 and not ride.rolls, 20.0)
	var driver := _own_soldier()
	var start := Vector3(70.0 * side, 0.0, 0.0)
	Simulated.send_command(director.debug_ride, [ride, start, Rules.TANK])
	await _teleport(driver, start + Vector3(2.5 * side, 0.05, 0.0))
	Simulated.send_command(me.send_board, [driver, ride])
	await _until(func() -> bool: return ride.driver != null, 10.0)

	# A plan with nobody aboard who could build it.
	var spot := Vector3(Rules.river_x(30.0), 0.0, 30.0)
	Simulated.send_command(me.order_plan, ["B", spot])
	await _until(func() -> bool: return not Simulated.find_all(Bridge).is_empty(), 5.0)
	var bridge: Bridge = Simulated.find_all(Bridge)[0]
	orders.selected = [ride]
	orders.refusal = ""
	await _order(bridge.position)
	_check("ride along" in orders.refusal and ride.builds == "", "without workers it says who has to build: %s" % orders.refusal)
	Simulated.send_command(me.send_drive, [ride, ride.position])

	for i in 3:
		Simulated.send_command(director.debug_put, [crew[i], ride.position + Vector3(2.5 * side, 0.0, i - 1.0)])
		Simulated.send_command(me.send_board_worker, [crew[i], ride])
	await _until(func() -> bool: return ride.people() == 4, 20.0)
	_check(ride.people() == 4, "a driver and three workers are aboard")

	# From the stock at the base.
	Simulated.send_command(director.debug_store, [me.slot, 6 - int(director.metal_bank[me.slot]), 0])
	Simulated.send_command(director.debug_dry, [Vector3.ZERO, 999.0])
	await _ticks(4)
	orders.selected = [ride]
	_check(orders.work_verb(bridge) == "Build", "the pointer says that it builds")
	await _order(bridge.position)
	_check(ride.builds == "B", "a right click on the plan sends it to build")
	var began := Match.time
	await _until(func() -> bool: return bridge.built(), 90.0)
	_check(bridge.built(), "it brings metal from the base until the bridge stands: %d of %d after %.0f s" % [bridge.metal, Rules.BRIDGE_COST, Match.time - began])
	await _until(func() -> bool: return ride.people() == 4 and ride.builds == "" and ride.hauled() == 0, 40.0)
	_check(ride.people() == 4 and ride.builds == "", "all are back aboard and done: %d, %s" % [ride.people(), crew.map(func(w: Worker) -> String: return "%s %.1f m off" % [Worker.Job.find_key(w.job), w.flat(ride.position)])])
	_check(ride.hauled() == 0, "what was left over went home")

	# A trench, from a vein, with nothing at the base.
	Simulated.send_command(director.debug_store, [me.slot, -int(director.metal_bank[me.slot]), 0])
	Simulated.send_command(director.debug_fill_ore, [me.slot])
	var along := Vector3(0.0, 0.0, 8.0)
	var line := Vector3(60.0 * side, 0.0, -50.0)
	while director.trench_run(me.slot, line, line + along).any(func(at: Vector3) -> bool: return director.trench_error(me.slot, at, director.trench_facing(line, line + along)) != "") and line.z < 40.0:
		line.z += 4.0
	Simulated.send_command(me.order_trench, [line, line + along])
	await _until(func() -> bool: return not Simulated.find_all(Trench).is_empty(), 5.0)
	var trench: Trench = Simulated.find_all(Trench)[0]
	orders.selected = [ride]
	await _order(trench.position)
	await _until(func() -> bool: return trench.built(), 120.0)
	_check(trench.built(), "with an empty base they dig the metal: %d of %d" % [trench.metal, Rules.TRENCH_COST])
	await _until(func() -> bool: return ride.people() == 4 and ride.hauled() == 0 and ride.duty == Humvee.Duty.HOLD, 40.0)
	_check(ride.people() == 4 and ride.hauled() == 0, "what is left over goes home")
	Simulated.send_command(me.send_drive, [ride, ride.position + Vector3(-20.0 * side, 0.0, 0.0)])
	await _until(func() -> bool: return ride.duty == Humvee.Duty.MOVE, 3.0)
	var from := ride.position
	await _until(func() -> bool: return ride.flat(from) > 10.0, 10.0)
	_check(ride.flat(from) > 10.0, "and it drives on when it is sent away")
	_finish("BUILD RIDE")
