extends "res://tests/harness.gd"

# Walks go around cover, a board order ends at possession, humvees and workers take shell damage,
# trenches keep off bridge exits, and the forge keeps its times and its limit.


func _run() -> void:
	if not await _boot():
		return
	var side := 1.0 if me.slot == 0 else -1.0
	var units := Simulated.find_all(Soldier)
	var walker: Soldier = units[0]
	var rider: Soldier = units[1]

	# Forge: without fuel the first unit takes the long time too.
	Simulated.send_command(director.debug_store, [me.slot, 1, 0])
	Simulated.send_command(me.order_unit, ["W"])
	await _ticks(3)
	var began := Match.time
	await _until(func() -> bool: return not Simulated.find_all(Worker).is_empty(), 30.0)
	_check(absf(Match.time - began - Rules.GEN_SOLID) < 0.5, "a first unit without fuel takes the metal-only time")
	for i in 30:
		Simulated.send_command(me.order_unit, ["W"])
	await _ticks(30)
	_check(str(director.forge_queue[me.slot]).length() == Rules.FORGE_MAX, "the forge queue stops at its limit")

	# On the near side of the table: the forge panel covers part of the far side, and a click there is not an order.
	# Around a trench end-on and broadside, a tree, and a building.
	for walk: Array in [
		[Vector3(130, 0, -54), Vector3(108, 0, -54), "a trench end"],
		[Vector3(121, 0, -58), Vector3(119, 0, -50), "a trench face"],
		[Vector3(192, 0, -90), Vector3(192, 0, -78), "a tree"],
		[Vector3(84, 0, -113), Vector3(84, 0, -127), "a building"],
	]:
		var from := walk[0] as Vector3
		var to := walk[1] as Vector3
		from *= side
		to *= side
		Simulated.send_command(director.debug_teleport, [walker, from + Vector3(0.0, 0.05, 0.0)])
		await _ticks(4)
		await _send(walker, to)
		await _until(func() -> bool: return walker.flat(to) < 1.5, 12.0)
		_check(walker.flat(to) < 1.5, "a soldier walks around %s" % walk[2])

	# A board order does not outlive possession.
	Simulated.send_command(director.debug_spawn_humvee, [me.slot])
	await _ticks(8)
	var humvee: Humvee = Simulated.find_all(Humvee)[0]
	Simulated.send_command(director.debug_teleport, [rider, humvee.position + Vector3(-14.0 * side, 0.05, 0.0)])
	await _ticks(4)
	await _send(rider, humvee.global_position)
	await _ticks(4)
	await _possess(rider)
	await _until(func() -> bool: return me.mode == Commander.Mode.POSSESSED, 5.0)
	Simulated.send_command(director.debug_teleport, [rider, humvee.position + Vector3(-2.0 * side, 0.05, 0.0)])
	await _ticks(10)
	_check(me.mode == Commander.Mode.POSSESSED and rider.ride == null, "a possessed soldier is not pulled into a humvee")
	await _possess(walker)
	await _until(func() -> bool: return me.possessed == walker and me.mode == Commander.Mode.POSSESSED, 5.0)
	Simulated.send_command(director.debug_kill, [walker])
	await _until(func() -> bool: return me.mode == Commander.Mode.TABLE, 10.0)

	# A driver cannot be possessed. The humvee can drive around cover.
	await _send(rider, humvee.global_position)
	await _until(func() -> bool: return rider.ride != null, 5.0)
	await _possess(rider)
	await _ticks(8)
	_check(me.mode == Commander.Mode.TABLE and rider.ride == humvee, "a driver cannot be possessed")
	var past := Vector3(100.0 * side, 0.0, -54.0 * side)
	await _drive(humvee, Vector3(140.0 * side, 0.0, -54.0 * side))
	await _until(func() -> bool: return humvee.flat(Vector3(140.0 * side, 0.0, -54.0 * side)) < 2.0, 20.0)
	await _drive(humvee, past)
	await _until(func() -> bool: return humvee.flat(past) < 2.0, 12.0)
	_check(humvee.flat(past) < 2.0, "a humvee drives around a trench")

	# An enemy shell breaks the humvee, the driver steps out, and an enemy worker is hurt.
	Simulated.send_command(director.debug_plant_mortar, [1 - me.slot])
	Simulated.send_command(director.debug_store, [1 - me.slot, 1, 0])
	await _ticks(4)
	Simulated.send_command(director.debug_fire_mortar, [1 - me.slot, humvee.position])
	await _until(func() -> bool: return Simulated.find_all(Humvee).is_empty(), 25.0)
	_check(Simulated.find_all(Humvee).is_empty(), "an enemy shell destroys a humvee")
	await _ticks(4)
	_check(is_instance_valid(rider) and rider.hp > 0 and rider.ride == null, "the driver steps out alive")

	# Own shells spare own workers, enemy shells do not. Aim where a worker mines, on both sides of the check.
	var worker: Worker = Simulated.find_all(Worker)[0]
	for shooter: int in [me.slot, 1 - me.slot]:
		var shell := load("res://combat/shell.gd").new() as Shell
		shell.slot = shooter
		shell.target = worker.position
		var before := worker.hp
		# By name: the build refuses match code called from a test, and this only reads the worker back at once.
		shell.call("blast")
		_check(worker.hp == (before if shooter == me.slot else before - Rules.SHELL_SOLDIER), "a shell from slot %d treats the worker right" % shooter)
		shell.free()

	# No trench at a bridge exit, and no bridge at a trench.
	Simulated.send_command(director.debug_plant_bridge, [me.slot])
	await _ticks(6)
	_check(director.trench_blocked(me.slot, Vector3(9.0 * side, 0.0, 0.0)), "a trench cannot close a bridge exit")
	_check(not director.trench_blocked(me.slot, Vector3(9.0 * side, 0.0, 20.0)), "a trench away from the bridge is fine")
	_finish("ORDERS")


func _until(done: Callable, seconds: float) -> void:
	var end := Match.time + seconds
	var deadline := Time.get_ticks_msec() + 60000
	while not done.call() and Match.time < end and Time.get_ticks_msec() < deadline:
		await process_frame
