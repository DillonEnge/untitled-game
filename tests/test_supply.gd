extends "res://tests/harness.gd"

# Arms and fuel. A box comes out of the forge into the stock, a humvee carries arms to the launcher and comes back for more,
# and a vehicle burns fuel, limps when it is out, and fills up at its base.


func _run() -> void:
	if not await _boot():
		return
	var side := 1.0 if me.slot == 0 else -1.0
	await _dismiss_workers()
	Simulated.send_command(director.debug_store, [me.slot, Rules.BOX_METAL, 0])
	await _press(KEY_J)
	await _ticks(4)
	_check(str(director.forge_queue.get(me.slot, "")) == "A", "J orders a box of arms")
	var stock := int(director.arms_bank[me.slot])
	await _until(func() -> bool: return not Simulated.find_all(ArmsBox).is_empty(), Rules.GEN_SOLID + 4.0)
	_check(Simulated.find_all(ArmsBox).size() == 1 and int(director.metal_bank[me.slot]) == 0, "the box comes out on the belt")
	_check(int(director.arms_bank[me.slot]) == stock, "it does not count yet")
	await _until(func() -> bool: return Simulated.find_all(ArmsBox).is_empty(), Rules.BELT_SEC + 6.0)
	_check(int(director.arms_bank[me.slot]) == stock + Rules.BOX_ARMS, "then its arms are in the stock")
	var line := current_scene.get_node("Hud").get("_forge_line") as Label
	await _until(func() -> bool: return line.text == "Idle", 2.0)
	_check(line.text == "Idle", "with no spare metal the forge rests")
	Simulated.send_command(director.debug_store, [me.slot, Rules.METAL_KEEP + 1, 0])
	await _until(func() -> bool: return line.text.begins_with("Making arms"), 2.0)
	_check(line.text.begins_with("Making arms"), "with spare metal it says that it makes arms: %s" % line.text)

	# A launcher at the front, and a humvee with a driver.
	Simulated.send_command(director.debug_arm, [me.slot, 200])
	Simulated.send_command(director.debug_plant_mlrs, [me.slot])
	Simulated.send_command(director.debug_spawn_humvee, [me.slot])
	await _ticks(6)
	var mlrs: Mlrs = Simulated.find_all(Mlrs)[0]
	_check(mlrs.arms >= Rules.SALVO_ARMS, "a new launcher has a salvo")
	Simulated.send_command(director.debug_ride, [mlrs, Vector3(70.0 * side, 0.0, -14.0), Rules.TANK])
	var humvee: Humvee = Simulated.find_all(Humvee).filter(func(one: Humvee) -> bool: return not one is Mlrs)[0]
	var soldier := _own_soldier()
	await _teleport(soldier, humvee.position + Vector3(-3.0 * side, 0.05, 0.0))
	await _send(soldier, humvee.global_position)
	await _until(func() -> bool: return humvee.driver != null, 10.0)
	_check(humvee.arms == Rules.HUMVEE_ARMS, "its crate fills at the base")
	Simulated.send_command(director.debug_arm, [me.slot, 0])
	await _ticks(4)
	_check(mlrs.arms == 0 and Ui.mlrs_status(mlrs) != "Firing", "an empty rack")
	# A click on the launcher means the launcher, also with metal near it. Beside the metal it means the metal.
	var ore: Deposit = null
	for one: Deposit in Simulated.find_all(Deposit):
		if one.position.x * side > 25.0 and one.remaining > 0:
			ore = one
	var front := mlrs.position
	Simulated.send_command(director.debug_ride, [mlrs, Vector3(ore.position.x - 12.0 * side, 0.0, ore.position.z), Rules.TANK])
	await _ticks(4)
	await _drive(humvee, mlrs.position)
	_check(humvee.serves == mlrs and humvee.haul == Vector3.ZERO, "with metal near the launcher, the humvee still serves it")
	await _order(ore.position)
	_check(humvee.serves == null and humvee.haul != Vector3.ZERO, "sent to that metal, it hauls")
	Simulated.send_command(director.debug_ride, [mlrs, front, Rules.TANK])
	await _ticks(4)
	await _drive(humvee, mlrs.position)
	_check(humvee.serves == mlrs, "sent to the launcher, the humvee serves it")
	await _until(func() -> bool: return mlrs.arms > 0, 40.0)
	_check(mlrs.arms == Rules.MLRS_ARMS, "it brings a full load: %d" % mlrs.arms)
	_check(mlrs.arms > 0 and humvee.arms == 0, "its crate is empty then")
	await _until(func() -> bool: return humvee.goal.x * side > mlrs.position.x * side + 20.0, 5.0)
	_check(humvee.duty == Humvee.Duty.MOVE and humvee.goal.x * side > mlrs.position.x * side + 20.0, "it goes back for more by itself")
	_check(humvee.tank < Rules.TANK - 0.2, "driving burns fuel")
	# With little at the base it still brings that.
	Simulated.send_command(director.debug_arm, [me.slot, 6])
	await _ticks(4)
	var had := mlrs.arms + mlrs.left * Rules.ROCKET_ARMS
	await _until(func() -> bool: return mlrs.arms + mlrs.left * Rules.ROCKET_ARMS >= had + 6, 60.0)
	_check(mlrs.arms + mlrs.left * Rules.ROCKET_ARMS >= had + 6, "6 arms at the base reach the launcher: %d, then %d" % [had, mlrs.arms + mlrs.left * Rules.ROCKET_ARMS])
	# It may be under way, where a click could miss it.
	Simulated.send_command(me.send_drive, [humvee, humvee.position + Vector3(0.0, 0.0, 12.0)])
	await _ticks(4)
	_check(humvee.serves == null, "another order ends that")

	# Dry, far from home. Then home, where the tank fills from the oil.
	Simulated.send_command(director.debug_ride, [humvee, humvee.position, 0.0])
	await _ticks(4)
	_check(humvee.tank <= 0.0, "a dry tank")
	await _drive(humvee, Vector3((Rules.BASE_X - 34.0) * side, 0.0, 14.0))
	await _ticks(60)
	var was := humvee.position
	await _ticks(60)
	var limped := humvee.flat(was)
	_check(limped > 0.5 and limped < Rules.HUMVEE_SPEED * Rules.LIMP + 0.5, "out of fuel it limps, %.1f m a second" % limped)
	await _teleport_ride(humvee, Vector3((Rules.BASE_X - 34.0) * side, 0.0, 14.0))
	Simulated.send_command(director.debug_store, [me.slot, 0, 100])
	await _ticks(10)
	_check(humvee.tank > Rules.TANK - 1.5 and int(director.oil_bank[me.slot]) == 100 - int(Rules.TANK), "at its base it fills up from the oil: %.1f L, %d L left" % [humvee.tank, director.oil_bank[me.slot]])
	_finish("SUPPLY")


func _teleport_ride(humvee: Humvee, at: Vector3) -> void:
	Simulated.send_command(director.debug_ride, [humvee, at, 0.0])
	await _ticks(4)
