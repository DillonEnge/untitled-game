extends "res://tests/harness.gd"

# Trenches at any angle and end to end: planned by clicks and by a drag, dug in order, walked through without coming up, and driven around.


func _run() -> void:
	if not await _boot():
		return
	var side := 1.0 if me.slot == 0 else -1.0
	var rules: Rules = Simulated.find_all(Rules)[0]
	Simulated.send_command(director.debug_clear_trees, [Vector3(65.0 * side, 0.0, 0.0), 60.0])
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _ticks(4)

	# Two lines from three clicks. The second goes on where the first ended.
	var a := Vector3(45.0, 0.0, -20.0) * side
	var b := a + Vector3(3.0, 0.0, 4.0) * side / 5.0 * Rules.TRENCH_STEP * 3.0
	var c := b + Vector3(1.0, 0.0, 0.0) * side * Rules.TRENCH_STEP * 2.0
	await _trenches([a, b, c])
	var line := _plans()
	_check(line.size() == 5, "three clicks plan a line of 3 and one of 2, not %d" % line.size())
	if line.size() != 5:
		quit(1)
		return
	_check(line[0].facing.distance_to(Vector2(0.6, 0.8) * side) < 0.05, "a line runs the way it was drawn")
	_check(absf((line[0].quaternion * Vector3.RIGHT).z - line[0].facing.y) < 0.01, "and its body is turned with it")
	for i in 4:
		_check(_end(line[i], 1.0).distance_to(_end(line[i + 1], -1.0)) < 0.3, "trench %d starts where %d ends" % [i + 1, i])
	_check(orders.placing == "" and orders.trench_from == Vector3.INF, "putting the tool away ends the line")

	# The line to the pointer tells what it would plan, and why not.
	await _press(KEY_T)
	await _click(a + Vector3(0.0, 0.0, -10.0) * side)
	_point_at(Vector3(-20.0, 0.0, -30.0) * side)
	await _ticks(4)
	_check(orders.place_error(Vector3.ZERO) == "Your side of the river only", "a line into the river says why: %s" % orders.place_error(Vector3.ZERO))
	orders.placing = ""

	# A later line snaps on to the end of an earlier one. A drag plans one too.
	var tip := _end(line[4], 1.0)
	await _press(KEY_T)
	await _drag(tip + Vector3(0.8, 0.0, 0.8), tip + Vector3(0.0, 0.0, -1.0) * Rules.TRENCH_STEP)
	_check(orders.placing == "T" and orders.trench_from != Vector3.INF, "after a drag the next line is ready to go on")
	orders.placing = ""
	await _ticks(4)
	_check(_plans().size() == 6 and _end(_plans()[-1], -1.0).distance_to(tip) < 0.3, "a drag joins one more to the end")

	# Delete takes back a plan, but not one with metal in it.
	Simulated.send_command(me.order_unplan, [_plans()[-1].position])
	await _ticks(6)
	_check(_plans().size() == 5, "a plan can be taken back")
	Simulated.send_command(me.send_build, [_own_worker(), "T"])
	await _until(func() -> bool: return line[0].metal > 0, 60.0)
	_check(line[0].metal > 0 and _plans().all(func(trench: Trench) -> bool: return trench == line[0] or trench.metal == 0), "workers dig from the start of the line")
	Simulated.send_command(me.order_unplan, [line[0].position])
	await _ticks(6)
	_check(is_instance_valid(line[0]) and line[0].metal > 0, "a started one stays, %d metal, %d plans" % [line[0].metal, _plans().size()])
	Simulated.send_command(me.send_dig, [_own_worker(), line[3]])
	await _until(func() -> bool: return line[3].metal > 0, 60.0)
	_check(line[3].metal > 0, "a worker sent to one of them digs that one")

	# Nobody digs under a vehicle, or it would be stuck in the hole. The worker waits until it is gone.
	Simulated.send_command(director.debug_spawn_humvee, [me.slot])
	await _until(func() -> bool: return Simulated.find_all(Humvee).any(func(one: Humvee) -> bool: return one.belt <= 0.0 and not one.rolls), 20.0)
	var car: Humvee = Simulated.find_all(Humvee)[0]
	Simulated.send_command(director.debug_ride, [car, line[1].position + Vector3(0.0, 0.0, 1.5), Rules.TANK])
	await _ticks(6)
	_check(director.trench_error(me.slot, car.position + Vector3(5.0, 0.0, 1.0), Vector2(1.0, 0.0)) == "A vehicle is in the way", "no trench is planned on a parked vehicle")
	var digger := _own_worker()
	Simulated.send_command(me.send_dig, [digger, line[1]])
	await _until(func() -> bool: return digger.carry_metal > 0 and digger.flat(line[1].position) < 4.0, 60.0)
	await _ticks(60)
	_check(line[1].metal == 0 and digger.carry_metal > 0, "and none is dug under one")
	Simulated.send_command(director.debug_ride, [car, Vector3(110.0 * side, 0.0, -50.0), Rules.TANK])
	await _until(func() -> bool: return line[1].metal > 0, 5.0)
	_check(line[1].metal > 0, "until it is gone")

	# Dug side by side with the plans: one line with two turns, walked from end to end on its floor.
	var from := Vector3(60.0, 0.0, 38.0) * side
	var turn := from + Vector3(1.0, 0.0, 0.0) * side * Rules.TRENCH_STEP * 2.0
	var last := turn + Vector3(1.0, 0.0, 1.0) * side / sqrt(2.0) * Rules.TRENCH_STEP * 2.0
	Simulated.send_command(director.debug_clear_trees, [turn, 40.0])
	Simulated.send_command(director.debug_dig, [me.slot, from, turn])
	Simulated.send_command(director.debug_dig, [me.slot, turn, last])
	await _ticks(10)
	var highest := -1.0
	for i in 101:
		for leg: Array in [[from, turn], [turn, last]]:
			highest = maxf(highest, rules.floor_y((leg[0] as Vector3).lerp(leg[1], i / 100.0)))
	_check(highest < -0.79, "the floor stays down where trenches meet: %.2f" % highest)
	var soldier := _own_soldier()
	Simulated.send_command(director.debug_teleport, [soldier, from + Vector3(2.0 * side, 0.05, 0.0)])
	await _ticks(20)
	await _send(soldier, turn)
	await _until(func() -> bool: return soldier.flat(turn) < 1.0, 12.0)
	await _send(soldier, last)
	var top := -1.0
	var until := Match.tick + 900
	while Match.tick < until and soldier.flat(last) > 1.5:
		top = maxf(top, soldier.position.y)
		await process_frame
	_check(soldier.flat(last) <= 1.5 and top < -0.6, "a soldier walks from one into the next without coming up: %.2f" % top)

	# A long wall with an arm at each end. A vehicle finds the way out and round it.
	var low := Vector3(100.0, 0.0, 60.0) * side
	Simulated.send_command(director.debug_clear_trees, [low, 60.0])
	await _ticks(4)
	Simulated.send_command(director.debug_dig, [me.slot, low, low + Vector3(0.0, 0.0, 58.0) * side])
	Simulated.send_command(director.debug_dig, [me.slot, low, low + Vector3(25.0, 0.0, 0.0) * side])
	Simulated.send_command(director.debug_dig, [me.slot, low + Vector3(0.0, 0.0, 57.4) * side, low + Vector3(25.0, 0.0, 57.4) * side])
	Simulated.send_command(director.debug_spawn_humvee, [me.slot])
	await _ticks(10)
	var pocket := low + Vector3(10.0, 0.0, 28.0) * side
	var beyond := low + Vector3(-14.0, 0.0, 28.0) * side
	var began := Time.get_ticks_usec()
	var way: Array[Vector3] = rules.drive_route(pocket, beyond)
	var cost := Time.get_ticks_usec() - began
	print("way %s in %d us with %d trenches" % [way, cost, Simulated.find_all(Trench).size()])
	_check(way.size() >= 3, "the way goes round the arm")
	var humvee: Humvee = Simulated.find_all(Humvee)[0]
	Simulated.send_command(director.debug_teleport, [soldier, humvee.position + Vector3(0.0, 0.05, 3.0)])
	await _ticks(8)
	Simulated.send_command(me.send_board, [soldier, humvee])
	await _until(func() -> bool: return soldier.ride == humvee, 10.0)
	humvee.position = pocket
	soldier.position = pocket
	await _ticks(8)
	Simulated.send_command(me.send_drive, [humvee, beyond])
	await _until(func() -> bool: return humvee.flat(beyond) < 2.0, 40.0)
	_check(humvee.flat(beyond) < 2.0, "a humvee drives out of a pocket of trenches, now at %s" % humvee.position)

	# Closed in on all sides it finds nothing, and says so in good time.
	Simulated.send_command(director.debug_dig, [me.slot, low + Vector3(24.6, 0.0, 0.0) * side, low + Vector3(24.6, 0.0, 57.4) * side])
	await _ticks(10)
	began = Time.get_ticks_usec()
	way = rules.drive_route(pocket, beyond)
	cost = Time.get_ticks_usec() - began
	print("shut in: %s in %d us with %d trenches" % [way, cost, Simulated.find_all(Trench).size()])
	_check(cost < 60000, "and gives up in time")
	_check(way.size() == 1, "there is no way out of a closed ring")
	_check(director.trench_run(me.slot, Vector3(-200, 0, 0), Vector3(200, 0, 0)).size() == Rules.TRENCH_SIDE - _own(), "a side's trenches are counted")
	_finish("DIG")


func _own() -> int:
	return Simulated.find_all(Trench).filter(func(trench: Trench) -> bool: return trench.slot == me.slot).size()


func _plans() -> Array:
	var plans := Simulated.find_all(Trench).filter(func(trench: Trench) -> bool: return trench.slot == me.slot and not trench.built())
	plans.sort_custom(func(one: Trench, two: Trench) -> bool: return one.number < two.number)
	return plans


func _end(trench: Trench, which: float) -> Vector3:
	return trench.position + Vector3(trench.facing.x, 0.0, trench.facing.y) * Rules.TRENCH_STEP * 0.5 * which


func _drag(from: Vector3, to: Vector3) -> void:
	_point_at(from)
	await _ticks(2)
	_mouse(true)
	await _ticks(4)
	_point_at(to)
	await _ticks(4)
	_mouse(false)
	await _ticks(6)
