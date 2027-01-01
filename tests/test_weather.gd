extends "res://tests/harness.gd"

# Players move the weather: a worker boils a pond into cloud, and a rocket set to burst up there opens the sky.


func _run() -> void:
	if not await _boot():
		return
	var side := 1.0 if me.slot == 0 else -1.0
	var air: Air = Simulated.find_all(Air)[0]
	var hud := current_scene.get_node("Hud")
	var worker := _own_worker()
	var pond := Vector3(77.0 * side, 0.0, 35.0)
	var number := Air.pond_near(pond)
	Simulated.send_command(director.debug_clear_trees, [pond, 40.0])
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])

	# No oil, no steam.
	orders.selected = [worker]
	await _order(pond)
	_check(worker.task == "" and "oil" in orders.refusal, "without oil it says why: %s" % orders.refusal)

	# It fetches a can, carries it to the pond and burns it there.
	Simulated.send_command(director.debug_store, [me.slot, 0, Rules.CAN])
	await _ticks(4)
	var had := int(director.oil_bank[me.slot])
	orders.selected = [worker]
	await _order(pond)
	_check(worker.task == "S", "a right click on a pond sends it to boil it")
	await _until(func() -> bool: return worker.carry_oil > 0, 20.0)
	_check(worker.carry_oil == Rules.CAN and int(director.oil_bank[me.slot]) == had - Rules.CAN, "it takes a can from the base")
	Simulated.send_command(director.debug_put, [worker, pond + Vector3(26.0 * side, 0.0, 0.0)])
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _until(func() -> bool: return worker.job == Worker.Job.BOIL, 15.0)
	_check(worker.job == Worker.Job.BOIL and worker.carry_oil == 0, "it burns it at the edge of the pond")
	var water := air.store[number]
	var most := 0.0
	var began := Match.time
	while worker.loads == 0 and Match.time < began + 20.0:
		await _ticks(10)
		# The wind takes it along, so look all around the pond.
		for i in air.cloud.size():
			var at := Vector3((i % Air.COLS + 0.5) * Air.CELL - Rules.TABLE_HX, 0.0, (i / Air.COLS + 0.5) * Air.CELL - Rules.TABLE_HZ)
			if at.distance_to(pond) < 60.0:
				most = maxf(most, air.cover(i))
	_check(worker.loads == 1, "a can lasts %.0f s" % (Match.time - began))
	_check(water - air.store[number] > Rules.BOIL_WATER * 0.8, "the pond sinks, from %.1f to %.1f" % [water, air.store[number]])
	_check(most > Air.HIDES * 0.6, "and there is a cloud over it that hides: %.1f" % most)
	_check(hud._task_word(worker) == "Waits for oil", "then it waits for more oil: %s" % hud._task_word(worker))

	# Less than a full can is worth a trip too, and burns for as much shorter.
	Simulated.send_command(director.debug_store, [me.slot, 0, 9])
	await _until(func() -> bool: return worker.carry_oil > 0, 30.0)
	_check(worker.carry_oil == 9 and int(director.oil_bank[me.slot]) == 0, "it takes the last 9 L: %d, %d left" % [worker.carry_oil, int(director.oil_bank[me.slot])])
	orders.refusal = ""
	await _order(pond)
	_check(orders.refusal == "", "with oil in hand nobody is told that there is none")
	Simulated.send_command(director.debug_put, [worker, pond + Vector3(26.0 * side, 0.0, 0.0)])
	await _until(func() -> bool: return worker.job == Worker.Job.BOIL, 15.0)
	began = Match.time
	await _until(func() -> bool: return worker.job != Worker.Job.BOIL, 12.0)
	_check(absf(Match.time - began - 4.5) < 0.4, "and they burn for 4.5 s: %.1f" % (Match.time - began))

	# A rocket up in the clouds.
	Simulated.send_command(director.debug_plant_mlrs, [me.slot])
	await _until(func() -> bool: return Simulated.find_all(Mlrs).size() == 1, 3.0)
	var mlrs: Mlrs = Simulated.find_all(Mlrs)[0]
	var crew := _own_soldier()
	await _teleport(crew, mlrs.position + Vector3(5.0 * side, 0.05, 0.0))
	Simulated.send_command(me.send_board, [crew, mlrs])
	await _until(func() -> bool: return mlrs.driver != null, 10.0)
	var spot := Vector3(50.0 * side, 0.0, 0.0)
	var under := _own_soldier(crew)
	await _teleport(under, spot + Vector3(0.0, 0.05, 0.0))
	orders.selected = [mlrs]
	await _press(KEY_W)
	_check(orders.placing == "burst" and (hud._cards["burst"] as Button).button_pressed, "W picks a cloud to open")
	orders.place(root.get_camera_3d().unproject_position(spot))
	orders.start("")
	await _until(func() -> bool: return not Simulated.find_all(Rocket).is_empty(), 40.0)
	Simulated.send_command(director.debug_set_air, [spot, 60.0, 0.9, 0.0])
	await _ticks(6)
	var before := air.depth(FocusHead.seat(me.slot), spot + Vector3(0.0, 1.0, 0.0))
	var wet := air.pour[air.cell_at(spot)]
	await _until(func() -> bool: return Simulated.find_all(Rocket).is_empty(), 10.0)
	# Rockets scatter, and the rain is short: take the best of the next two seconds.
	var after := before
	var rain := wet
	for i in 24:
		await _ticks(10)
		after = minf(after, air.depth(FocusHead.seat(me.slot), spot + Vector3(0.0, 1.0, 0.0)))
		for cell in air.pour.size():
			var at := Vector3((cell % Air.COLS + 0.5) * Air.CELL - Rules.TABLE_HX, 0.0, (cell / Air.COLS + 0.5) * Air.CELL - Rules.TABLE_HZ)
			if at.distance_to(spot) < Air.BURST:
				rain = maxf(rain, air.pour[cell])
	_check(before >= Air.HIDES * 0.9 and after < before * 0.7, "it opens the cloud: sight lost %.2f, then %.2f" % [before, after])
	_check(rain > wet + 0.2, "and shakes the rain out of it")
	_check(under.hp == Rules.SOLDIER_HP, "nobody under it is hurt")
	_check(mlrs.due == 0 and Simulated.find_all(Rocket).is_empty(), "one click is one rocket")
	Simulated.send_command(me.order_aim, [spot])
	await _until(func() -> bool: return not mlrs.high, 5.0)
	_check(not mlrs.high and mlrs.due == 0, "aimed at the ground again, it waits for the order to fire")
	_finish("WEATHER")
