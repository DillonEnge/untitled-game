extends "res://tests/harness.gd"

# Three workers ride to metal, dig one each and get back in, whichever way the humvee comes from. None of them gets stuck behind it.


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
	var ore: Deposit = null
	for one: Deposit in Simulated.find_all(Deposit):
		if one.position.x * side > 0.0 and (ore == null or one.remaining > ore.remaining):
			ore = one
	_check(ride.metal_near(ore.position - Vector3(0.0, 20.0, 0.0)), "metal on a hill is near an order at the height of the table")
	var driver := _own_soldier()
	var start := ore.position + Vector3(14.0 * side, 0.0, 0.0)
	Simulated.send_command(director.debug_ride, [ride, start, Rules.TANK])
	await _teleport(driver, start + Vector3(2.5 * side, 0.05, 0.0))
	Simulated.send_command(me.send_board, [driver, ride])
	for i in 3:
		Simulated.send_command(director.debug_put, [crew[i], start + Vector3(2.5 * side, 0.0, i - 1.0)])
		Simulated.send_command(me.send_board_worker, [crew[i], ride])
	await _until(func() -> bool: return ride.people() == 4, 20.0)
	_check(ride.people() == 4, "a driver and three workers are aboard")

	var stuck := 0
	var slowest := 0.0
	for i in 8:
		# Home by hand, so that all hands are empty, and then at the metal from another side.
		Simulated.send_command(director.debug_ride, [ride, me.base_position() + Vector3(-32.0 * side, 0.0, 12.0), Rules.TANK])
		await _until(func() -> bool: return ride.hauled() == 0, 3.0)
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0 + 0.2)
		Simulated.send_command(director.debug_ride, [ride, ore.position + way * 9.0, Rules.TANK])
		Simulated.send_command(me.send_drive, [ride, ore.position])
		var began := Match.time
		await _ticks(4)
		await _until(func() -> bool: return ride.people() == 4 and ride.hauled() == 3, 16.0)
		if ride.people() == 4 and ride.hauled() == 3:
			slowest = maxf(slowest, Match.time - began)
		else:
			stuck += 1
			print("from %.0f degrees: humvee %.1f from the metal, %s" % [rad_to_deg(TAU * i / 8.0 + 0.2), ride.flat(ore.position), crew.map(func(w: Worker) -> String: return "%s metal %d at %.1f" % [Worker.Job.find_key(w.job), w.carry_metal, w.flat(ore.position)])])
			Simulated.send_command(me.send_leave_ride, [ride])
			await _ticks(4)
			for one: Node in [driver] + crew:
				if one is Worker:
					Simulated.send_command(director.debug_put, [one, ride.position + Vector3(2.0, 0.0, 0.0)])
					Simulated.send_command(me.send_board_worker, [one, ride])
				else:
					await _teleport(one, ride.position + Vector3(2.0, 0.05, 0.0))
					Simulated.send_command(me.send_board, [one, ride])
			await _until(func() -> bool: return ride.people() == 4, 5.0)
	_check(stuck == 0, "from 8 sides all three dig and get back in: %d hang, %.0f s at most" % [stuck, slowest])

	# On foot, round a humvee that stands in the way.
	Simulated.send_command(me.send_drive, [ride, start])
	await _until(func() -> bool: return ride.duty == Humvee.Duty.HOLD and ride.flat(start) < 3.0, 20.0)
	Simulated.send_command(me.send_leave_ride, [ride])
	await _ticks(4)
	Simulated.send_command(director.debug_put, [crew[0], ride.position + Vector3(0.1, 0.0, 5.0)])
	var beyond := ride.position + Vector3(0.0, 0.0, -5.0)
	Simulated.send_command(me.send_walk, [crew[0], beyond])
	await _until(func() -> bool: return crew[0].flat(beyond) < 1.0, 8.0)
	_check(crew[0].flat(beyond) < 1.0, "a worker walks around a parked humvee, %.1f m left" % crew[0].flat(beyond))

	# Sent to the very spot where it stands, they stop beside it and do not push for ever.
	Simulated.send_command(me.send_walk, [crew[0], ride.position])
	Simulated.send_command(me.send_move, [driver, ride.position])
	await _ticks(30)
	await _until(func() -> bool: return crew[0].job == Worker.Job.IDLE and driver.duty == Soldier.Duty.HOLD, 8.0)
	_check(crew[0].job == Worker.Job.IDLE and driver.duty == Soldier.Duty.HOLD, "a walk to a parked humvee ends beside it: %.1f and %.1f m" % [crew[0].flat(ride.position), driver.flat(ride.position)])
	_finish("HAUL")
