extends "res://tests/harness.gd"

# A humvee seats four and hauls metal. A group too large for one goes on to the next.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var side := 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3(90.0 * side, 0.0, 0.0), 90.0])
	for i in 2:
		Simulated.send_command(director.debug_spawn_humvee, [me.slot])
	while _soldiers().size() < 9:
		Simulated.send_command(director.debug_spawn_soldier, [me.slot])
		await _ticks(4)
	await _until(func() -> bool: return Simulated.find_all(Humvee).all(func(h: Humvee) -> bool: return h.belt <= 0.0 and not h.rolls), 20.0)
	var rides := Simulated.find_all(Humvee)
	Simulated.send_command(director.debug_ride, [rides[0], Vector3(90.0 * side, 0.0, 0.0), Rules.TANK])
	Simulated.send_command(director.debug_ride, [rides[1], Vector3(90.0 * side, 0.0, 14.0), Rules.TANK])
	var men := _soldiers()
	for i in men.size():
		await _teleport(men[i], Vector3((97.0 + i % 3 * 2.0) * side, 0.05, 2.0 + i / 3 * 3.0))

	# Eight into one: four go to the other.
	orders.selected = men.slice(0, 8)
	await _order(rides[0].global_position)
	await _until(func() -> bool: return rides[0].people() + rides[1].people() == 8, 25.0)
	_check(rides[0].people() == 4 and rides[1].people() == 4, "eight fill two humvees: %d and %d" % [rides[0].people(), rides[1].people()])
	_check(rides[0].driver != null and rides[1].driver != null, "each has a driver")
	_check(not (rides[0] as Humvee).boardable(), "a full one takes nobody")
	await _ticks(4)
	_check(orders.selected.size() == 2, "the selection is now the two humvees")

	# Everybody rides along and gets out.
	var from: Vector3 = rides[0].position
	Simulated.send_command(me.send_drive, [rides[0], from + Vector3(-20.0 * side, 0.0, 0.0)])
	await _ticks(10)
	await _until(func() -> bool: return rides[0].duty == Humvee.Duty.HOLD, 8.0)
	_check(rides[0].flat(from) > 15.0, "it drives with them")
	orders.selected = [rides[0]]
	await _press(KEY_G)
	_check(rides[0].people() == 0, "G lets all of them out")
	var out := _soldiers().filter(func(s: Soldier) -> bool: return s.ride == null and s.flat(rides[0].position) < 4.0)
	_check(out.size() == 4, "they stand around it: %d" % out.size())

	# Without its driver the next one takes the wheel.
	var first: Soldier = rides[1].driver
	orders.selected = [rides[1]]
	await _press(KEY_E)
	await _land()
	_check(me.possessed == first, "E steps into the driver")
	await _press(KEY_E)
	_check(rides[1].people() == 3 and rides[1].driver != null and rides[1].driver != first, "the next soldier takes the wheel")

	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	await _press(KEY_Q)
	await _land_table()

	# Hauling. A worker loads it, and it brings the metal home by itself.
	var ore: Deposit = null
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.position.x * side > 0.0 and (ore == null or absf(deposit.position.x) < absf(ore.position.x)):
			ore = deposit
	_check(ore.position.distance_to(me.base_position()) > 60.0, "the metal is far off")
	Simulated.send_command(director.debug_ride, [rides[1], ore.position + Vector3(12.0 * side, 0.0, 0.0), Rules.TANK])
	Simulated.send_command(me.send_drive, [rides[1], ore.position + Vector3(4.0 * side, 0.0, 0.0)])
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	Simulated.send_command(director.debug_store, [me.slot, 1, 0])
	await _until(func() -> bool: return _own_worker() != null and _own_worker().belt <= 0.0, 40.0)
	var worker := _own_worker()
	_check(rides[1].haul != Vector3.ZERO, "sent to metal, it hauls")
	Simulated.send_command(director.debug_put, [worker, ore.position + Vector3(5.0 * side, 0.0, 3.0)])
	Simulated.send_command(me.send_mine, [worker, ore])
	await _until(func() -> bool: return rides[1].cargo >= 2, 30.0)
	_check(rides[1].cargo >= 2, "the worker loads it: %d, %s with %d at %.1f from it, %s" % [rides[1].cargo, Worker.Job.find_key(worker.job), worker.carry_metal, worker.flat(rides[1].position), rides[1].haul])
	rides[1].cargo = Rules.HUMVEE_CARGO
	var bank := int(director.metal_bank[me.slot])
	await _until(func() -> bool: return rides[1].loads > 0, 40.0)
	_check(int(director.metal_bank[me.slot]) >= bank + Rules.HUMVEE_CARGO and rides[1].cargo == 0, "full, it takes the metal home")
	await _until(func() -> bool: return rides[1].flat(ore.position) < 9.0, 60.0)
	_check(rides[1].flat(ore.position) < 9.0, "and it comes back for more")

	# Workers who ride along get out at the metal, load it, and come home with it.
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	Simulated.send_command(director.debug_store, [me.slot, 1, 0])
	var hands := func() -> Array: return Simulated.find_all(Worker).filter(func(w: Worker) -> bool: return w.team_slot == me.slot and w.hp > 0 and w.belt <= 0.0)
	await _until(func() -> bool: return hands.call().size() == 2, 40.0)
	var pals: Array = hands.call()
	Simulated.send_command(me.send_leave_ride, [rides[0]])
	await _ticks(4)
	Simulated.send_command(director.debug_ride, [rides[0], ore.position + Vector3(14.0 * side, 0.0, 6.0), Rules.TANK])
	Simulated.send_command(me.send_drive, [rides[1], Vector3(120.0 * side, 0.0, 40.0)])
	for i in 2:
		Simulated.send_command(director.debug_put, [pals[i], rides[0].position + Vector3(2.5 * side, 0.0, i * 2.0 - 1.0)])
	await _ticks(4)
	var men_now := _soldiers().filter(func(s: Soldier) -> bool: return s.ride == null)
	await _teleport(men_now[0], rides[0].position + Vector3(-2.5 * side, 0.05, 0.0))
	Simulated.send_command(me.send_board, [men_now[0], rides[0]])
	for pal: Worker in pals:
		Simulated.send_command(me.send_board_worker, [pal, rides[0]])
	await _until(func() -> bool: return rides[0].people() == 3, 25.0)
	_check(rides[0].people() == 3, "a driver and two workers are aboard")
	Simulated.send_command(me.send_drive, [rides[0], ore.position])
	# One of them may have brought metal along, and that one stays aboard.
	await _until(func() -> bool: return rides[0].hands_out() > 0, 15.0)
	_check(rides[0].hands_out() > 0, "at the metal the workers get out")
	await _until(func() -> bool: return rides[0].people() == 3 and rides[0].hauled() == 2, 20.0)
	_check(rides[0].people() == 3 and rides[0].hauled() == 2, "each digs one and gets back in with it")
	await _until(func() -> bool: return rides[0].loads == 2, 40.0)
	_check(rides[0].loads == 2 and rides[0].people() == 3 and rides[0].hauled() == 0, "at the base both hand it in")
	await _until(func() -> bool: return rides[0].hands_out() == 2, 40.0)
	_check(rides[0].hands_out() == 2, "and they go back for more")
	Simulated.send_command(me.send_drive, [rides[0], ore.position + Vector3(40.0 * side, 0.0, 0.0)])
	await _until(func() -> bool: return rides[0].flat(ore.position) > 30.0, 30.0)
	_check(rides[0].people() == 3, "sent elsewhere, it takes them along")

	# Two go for the one seat of an MLRS. The slower one stops, and does not push against it for ever.
	Simulated.send_command(director.debug_plant_mlrs, [me.slot])
	await _until(func() -> bool: return Simulated.find_all(Mlrs).size() == 1, 3.0)
	var mlrs: Mlrs = Simulated.find_all(Mlrs)[0]
	var pair := _soldiers().filter(func(s: Soldier) -> bool: return s.ride == null).slice(0, 2)
	for i in 2:
		await _teleport(pair[i], mlrs.position + Vector3((5.0 + i * 4.0) * side, 0.05, 0.0))
		Simulated.send_command(me.send_board, [pair[i], mlrs])
	await _until(func() -> bool: return mlrs.driver != null and pair[1].duty == Soldier.Duty.HOLD, 10.0)
	_check(mlrs.driver == pair[0] and pair[1].duty == Soldier.Duty.HOLD and pair[1].ride == null, "the one who finds the seat taken stops")
	_finish("SEATS")


func _soldiers() -> Array:
	return Simulated.find_all(Soldier).filter(func(s: Soldier) -> bool: return s.team_slot == me.slot and s.hp > 0)
