extends "res://tests/harness.gd"

# Plans an MLRS, lets a worker finish it, then deploys, fires, packs up and drives it, from the table and from its seat.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	_check(Simulated.find_all(Mlrs).is_empty(), "a match starts with no MLRS")
	var bank := Rules.RIVER_HX + 8.0
	var own := bank if me.slot == 0 else -bank
	await _place(KEY_M, Vector3(-own, 0.0, -16.0))
	_check(_launchers().is_empty(), "the enemy bank does not take an MLRS plan")
	await _place(KEY_M, Vector3(own, 0.0, -20.0))
	await _place(KEY_M, Vector3(own, 0.0, -16.0))
	_check(_launchers().size() == 1, "a side has one MLRS plan at a time")
	if _launchers().is_empty():
		quit(1)
		return
	var mlrs: Mlrs = _launchers()[0]
	_check(absf(mlrs.position.z + 16.0) < 0.6, "pressing M again moves the plan")
	_check(not mlrs.built(), "the plan starts unfinished")
	Simulated.send_command(director.debug_store, [me.slot, 1, Rules.CAN])
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	var born := 0
	while Simulated.find_all(Worker).is_empty() and born < 40:
		await _ticks(60)
		born += 1
	_check(not Simulated.find_all(Worker).is_empty(), "the forge makes a worker to build the MLRS")
	await _put_to_build("M")
	var built := 0
	while is_instance_valid(mlrs) and not mlrs.built() and built < 480:
		await _ticks(60)
		built += 1
	if not is_instance_valid(mlrs) or not mlrs.built():
		print("MLRS metal %s at %.1f %.1f" % [mlrs.metal if is_instance_valid(mlrs) else -1, mlrs.position.x if is_instance_valid(mlrs) else 0.0, mlrs.position.z if is_instance_valid(mlrs) else 0.0])
		for worker: Worker in Simulated.find_all(Worker):
			print("worker s%d %s carry %d at %.1f %.1f" % [worker.team_slot, Worker.Job.find_key(worker.job), worker.carry_metal, worker.position.x, worker.position.z])
	_check(is_instance_valid(mlrs) and mlrs.built(), "a worker finishes the MLRS with carried metal")
	if not is_instance_valid(mlrs) or not mlrs.built():
		quit(1)
		return
	var soldier: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot == me.slot:
			soldier = unit
			break
	_check(soldier != null, "a soldier is on the table")
	# A cloud over it would hide it from the click.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _ticks(2)
	_point_at(soldier.global_position + Vector3(0.0, 0.6, 0.0))
	await _click(soldier.global_position + Vector3(0.0, 0.6, 0.0))
	_check(orders.selected == [soldier], "clicking a soldier selects it")
	var stood := soldier.position
	await _press(KEY_M)
	_check(orders.placing == "aim" and not mlrs.aimed, "M on a built MLRS starts the aim")
	_check(orders.place_error(Vector3(own, 0.0, 0.0)) == "", "own ground takes the reticle too")
	_check(soldier.position.distance_to(stood) < 0.4, "starting the aim does not move the selected soldier")
	# From here the enemy base is out of reach. Right at the river it is not.
	var heart := Vector3(-Rules.BASE_X * signf(own), 0.0, 0.0)
	_check(orders._reach.visible, "aiming shows how far it reaches")
	_check(mlrs.in_range(heart), "a launcher at the river reaches the enemy heart")
	var home := mlrs.position
	mlrs.position = Vector3(own * 3.0, home.y, home.z)
	_check(not mlrs.in_range(heart), "one farther back does not")
	mlrs.position = home
	var far := Vector3(-(Rules.TABLE_HX - 5.0) * signf(own), 0.0, 0.0)
	_check(orders.place_error(far).begins_with("Out of range"), "the table says so")
	Simulated.send_command(me.order_aim, [far])
	await _ticks(4)
	_check(not mlrs.aimed and mlrs.state == Mlrs.State.PARKED, "an aim out of range is refused")
	var aim := Vector3(-own, 0.0, 12.0)
	_point_at(aim)
	await _ticks(4)
	await _click(aim)
	_check(mlrs.aimed and Vector2(mlrs.aim.x - aim.x, mlrs.aim.z - aim.z).length() < 1.5, "a click on enemy ground locks the reticle")
	_check(orders.placing == "", "locking the aim ends the follow")
	_check(soldier.board_for == mlrs or Simulated.find_all(Soldier).any(func(unit: Soldier) -> bool: return unit.board_for == mlrs), "locking the aim calls the nearest free soldier to it")
	_check(Simulated.find_all(Rocket).is_empty(), "setting the reticle does not fire")
	Simulated.send_command(director.debug_arm, [me.slot, Rules.ARMS_CAP])
	await _ticks(20)
	_check(Simulated.find_all(Rocket).is_empty() and mlrs.raised == 0.0, "an MLRS with nobody in it neither deploys nor fires")
	await _teleport(soldier, mlrs.position + Vector3(6.0, 0.05, 0.0))
	await _send(soldier, mlrs.global_position)
	await _until(func() -> bool: return mlrs.driver != null, 10.0)
	_check(mlrs.driver == soldier and soldier.ride == mlrs, "a soldier sent to it gets in")
	_check(mlrs.state == Mlrs.State.DEPLOYING, "an aimed MLRS deploys once it has a driver")
	await _ticks(60)
	_check(mlrs.raised > 0.0 and mlrs.raised < 1.0 and Simulated.find_all(Rocket).is_empty(), "it does not fire while deploying")
	await _until(func() -> bool: return mlrs.can_fire() and mlrs.left == Rules.SALVO, 25.0)
	_check(mlrs.left == Rules.SALVO and mlrs.arms == Rules.MLRS_ARMS - Rules.SALVO_ARMS, "its tubes fill from the rack: %d" % mlrs.left)
	_check(Simulated.find_all(Rocket).is_empty(), "it does not fire on its own")
	await _press(KEY_Y)
	await _until(func() -> bool: return mlrs.left < Rules.SALVO, 3.0)
	await _ticks(40)
	_check(mlrs.left == Rules.SALVO - 1 and mlrs.due == 0, "Y fires one rocket")
	# Where each rocket is headed, by rocket: the first ones land before the last ones leave.
	await _until(func() -> bool: return mlrs.left == Rules.SALVO and Simulated.find_all(Rocket).is_empty(), 15.0)
	Simulated.send_command(me.send_fire, [mlrs, true])
	var seen := {}
	var waited := 0
	while waited < 600 and (seen.is_empty() or mlrs.due > 0):
		await _ticks(1)
		waited += 1
		for rocket: Rocket in Simulated.find_all(Rocket):
			seen[rocket.get_instance_id()] = rocket.target
	var landings: Array = seen.values()
	for land: Vector3 in landings:
		_check(Vector2(land.x - aim.x, land.z - aim.z).length() <= Rules.MLRS_SCATTER + 0.05, "a rocket lands within the scatter of the chosen point")
	_check(landings.size() >= Rules.SALVO and mlrs.left <= 1, "the other order fires all of them: %d" % landings.size())
	_check(landings.size() > 1 and (landings[0] as Vector3).distance_to(landings[1]) > 0.01, "the rockets spread out")
	_check(mlrs.state == Mlrs.State.DEPLOYED, "it stays deployed")

	# Two rockets are left, and the target is on this side of the river.
	var near := Vector3(own * 2.0, 0.0, 40.0)
	Simulated.send_command(director.debug_arm, [me.slot, Rules.ROCKET_ARMS * 2 + 1])
	Simulated.send_command(me.order_aim, [near])
	await _until(func() -> bool: return mlrs.arms == 1, 12.0)
	var loaded := mlrs.left
	Simulated.send_command(me.send_fire, [mlrs, true])
	seen.clear()
	waited = 0
	while waited < 600 and (seen.is_empty() or mlrs.due > 0):
		await _ticks(1)
		waited += 1
		for rocket: Rocket in Simulated.find_all(Rocket):
			if Vector2(rocket.target.x - near.x, rocket.target.z - near.z).length() <= Rules.MLRS_SCATTER + 0.05:
				seen[rocket.get_instance_id()] = true
	_check(loaded < Rules.SALVO and seen.size() == loaded and mlrs.left == 0 and mlrs.arms == 1, "it fires a partial load, on its own ground: %d of %d rockets" % [seen.size(), loaded])

	# Empty tubes and 6 arms on board: enough for one rocket.
	Simulated.send_command(director.debug_arm, [me.slot, 6])
	await _until(func() -> bool: return Ui.mlrs_status(mlrs) == "Ready 1/6", 5.0)
	_check(Ui.mlrs_status(mlrs) == "Ready 1/6", "6 arms on board load a rocket: %s" % Ui.mlrs_status(mlrs))
	Simulated.send_command(me.send_fire, [mlrs, false])
	await _until(func() -> bool: return mlrs.left == 0, 2.0)
	_check(mlrs.left == 0 and mlrs.arms == 2, "and it fires")

	# The table: a move packs it up first, and it drives only then. Selecting everyone leaves a deployed one alone.
	await _press(KEY_Q)
	_check(not orders.selected.has(mlrs), "Q leaves a deployed MLRS out")
	# A cloud that came up since would hide it from the click.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _ticks(4)
	var stand := mlrs.position
	var goal := Vector3(own * 3.0, 0.0, -16.0)
	await _drive(mlrs, goal)
	_check(mlrs.state == Mlrs.State.PACKING, "a move order packs it up")
	await _ticks(60)
	_check(mlrs.flat(stand) < 0.3, "it stands still while packing up")
	await _until(func() -> bool: return mlrs.state == Mlrs.State.DRIVING, 10.0)
	_check(mlrs.state == Mlrs.State.DRIVING and mlrs.raised == 0.0, "then it drives")
	stand = mlrs.position
	await _ticks(60)
	_check(mlrs.flat(stand) > 5.0 and mlrs.flat(stand) < Rules.MLRS_SPEED + 0.5, "it drives at its own speed, slower than a humvee")
	await _until(func() -> bool: return mlrs.flat(goal) < 2.0 and mlrs.state == Mlrs.State.PARKED, 15.0)
	_check(not mlrs.can_fire(), "a parked one cannot fire")
	_check(mlrs.flat(goal) < 2.0 and mlrs.state == Mlrs.State.PARKED, "it parks where it was sent, still packed")
	await _press(KEY_U)
	_check(mlrs.state == Mlrs.State.DEPLOYING, "U deploys the selected MLRS")
	await _ticks(60)
	await _press(KEY_U)
	_check(mlrs.state == Mlrs.State.PACKING, "U turns it around halfway")
	await _until(func() -> bool: return mlrs.state == Mlrs.State.PARKED, 10.0)

	# From the seat.
	# Fog would keep the player out.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _press(KEY_E)
	await _land()
	_check(me.possessed == soldier and mlrs.owner_id == me.owner_id, "its driver can be possessed")
	_key(KEY_W, true)
	await _ticks(60)
	_check(mlrs.state == Mlrs.State.DRIVING, "the player drives it")
	await _press(KEY_U)
	stand = mlrs.position
	await _ticks(60)
	_check(mlrs.state == Mlrs.State.DEPLOYING and mlrs.flat(stand) < 0.3, "U deploys it, and W cannot move it then")
	await _until(func() -> bool: return mlrs.state == Mlrs.State.DEPLOYED, 10.0)
	_check(mlrs.state == Mlrs.State.DEPLOYED, "it finishes deploying")
	Simulated.send_command(director.debug_arm, [me.slot, Rules.ROCKET_ARMS * 4])
	await _until(func() -> bool: return mlrs.left == 4, 15.0)
	_mouse(true, MOUSE_BUTTON_LEFT)
	await _ticks(40)
	_mouse(false, MOUSE_BUTTON_LEFT)
	_check(mlrs.left == 3, "a click from the seat fires one, held or not: %d left" % mlrs.left)
	Simulated.send_command(director.debug_arm, [me.slot, 0])
	await _press(KEY_R)
	await _until(func() -> bool: return mlrs.left == 0, 4.0)
	_check(mlrs.left == 0, "R from the seat fires all")
	await _press(KEY_U)
	await _until(func() -> bool: return mlrs.state == Mlrs.State.DRIVING, 10.0)
	_check(mlrs.state == Mlrs.State.DRIVING, "packed up, it drives again")
	_key(KEY_W, false)
	await _press(KEY_E)
	_check(mlrs.driver == null and soldier.ride == null, "E gets out")
	_finish("MLRS")


func _launchers() -> Array:
	return Simulated.find_all(Mlrs)
