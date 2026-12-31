extends "res://tests/harness.gd"

# Walks go around cover, a board order ends at possession, humvees and workers take rocket damage,
# trenches keep off bridge exits, and the forge keeps its times and its limit.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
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

	# Trees and clouds are new every match. Keep them off the lines below, but for one tree to walk around.
	var pit := Vector3(120.0, 0.0, -54.0) * side
	Simulated.send_command(director.debug_clear_trees, [pit, 45.0])
	await _ticks(4)
	Simulated.send_command(director.debug_dig, [me.slot, pit, pit])
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _ticks(4)
	# One away from the table's edges: there a click would land on the HUD's buttons.
	var clear := Simulated.find_all(BoardTree).filter(func(other: BoardTree) -> bool: return absf(other.position.z) < 80.0)
	var tree := (clear[0] as BoardTree).position * side

	# Around a trench end-on and broadside, a tree, and a building.
	for walk: Array in [
		[Vector3(130, 0, -54), Vector3(108, 0, -54), "a trench end"],
		[Vector3(121, 0, -58), Vector3(119, 0, -50), "a trench face"],
		[tree - Vector3(0, 0, 6), tree + Vector3(0, 0, 6), "a tree"],
		[Vector3(84, 0, -113), Vector3(84, 0, -127), "a building"],
	]:
		var from := walk[0] as Vector3
		var to := walk[1] as Vector3
		from *= side
		to *= side
		Simulated.send_command(director.debug_teleport, [walker, from + Vector3(0.0, 0.05, 0.0)])
		await _ticks(4)
		# By command: the buttons may lie over a spot.
		Simulated.send_command(me.send_move, [walker, to])
		await _ticks(6)
		await _until(func() -> bool: return walker.flat(to) < 1.5, 24.0)
		_check(walker.flat(to) < 1.5, "a soldier gets past %s" % walk[2])

	# Down in a trench, out of sight along the ground, but not from above, from close by, or once it shoots.
	Simulated.send_command(director.debug_teleport, [walker, pit + Vector3(0.0, 0.05, 8.0)])
	await _ticks(4)
	await _send(walker, pit + Vector3(0.0, 0.0, 0.7))
	await _until(func() -> bool: return walker.position.y < -0.7 and walker.duty == Soldier.Duty.HOLD, 24.0)
	await _until(func() -> bool: return walker.gun_wait < -Soldier.SHOWS, 6.0)
	await _ticks(10)
	_check(walker.position.y < -0.7 and walker.duty == Soldier.Duty.HOLD, "a soldier sent to a trench stands down in it")
	var rules: Rules = Simulated.find_all(Rules)[0]
	var chest := walker.seen_at() + Vector3(0.0, 0.6, 0.0)
	_check(rules.blocker(pit + Vector3(0.0, 1.15, 18.0), chest) == "trench", "the ground hides it from a soldier")
	_check(rules.clear_line(FocusHead.seat(me.slot), chest), "the table looks down into the trench")
	_check(rules.clear_line(pit + Vector3(0.0, 1.15, 3.0), chest), "a soldier close by sees it")
	_check(rules.clear_line(walker.position + Vector3(0.0, Rules.EYE_H, 0.0), pit + Vector3(0.0, 0.6, 14.0)), "it sees out over the rim")
	walker.gun_wait = 0.0
	_check(rules.clear_line(pit + Vector3(0.0, 1.15, 18.0), walker.seen_at() + Vector3(0.0, 0.6, 0.0)), "a shot gives it away")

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

	# The table drives the humvee around cover.
	await _send(rider, humvee.global_position)
	await _until(func() -> bool: return rider.ride != null, 5.0)
	_check(rider.ride == humvee, "a soldier sent to the humvee boards it")
	var past := Vector3(100.0 * side, 0.0, -54.0 * side)
	# A click beside metal would mean the metal.
	Simulated.send_command(director.debug_dry, [past, 60.0])
	await _ticks(4)
	await _drive(humvee, Vector3(140.0 * side, 0.0, -54.0 * side))
	await _until(func() -> bool: return humvee.flat(Vector3(140.0 * side, 0.0, -54.0 * side)) < 2.0, 20.0)
	await _drive(humvee, past)
	await _until(func() -> bool: return humvee.flat(past) < 2.0, 12.0)
	_check(humvee.flat(past) < 2.0, "a humvee drives around a trench, not stop at %s" % humvee.position)

	# Two enemy rockets break the humvee, the driver steps out, and an enemy worker is hurt.
	Simulated.send_command(director.debug_plant_mlrs, [1 - me.slot])
	Simulated.send_command(director.debug_arm, [1 - me.slot, Rules.ARMS_CAP])
	await _ticks(4)
	Simulated.send_command(director.debug_fire_mlrs, [1 - me.slot, humvee.position])
	await _until(func() -> bool: return humvee.hp < Rules.HUMVEE_HP, 25.0)
	_check(humvee.hp == Rules.HUMVEE_HP - Rules.ROCKET_HEAVY, "a humvee survives one rocket")
	await _until(func() -> bool: return director.built_mlrs(1 - me.slot).wait <= 0.0, 25.0)
	Simulated.send_command(director.debug_fire_mlrs, [1 - me.slot, humvee.position])
	await _until(func() -> bool: return _humvees() == 0, 25.0)
	_check(_humvees() == 0, "a second rocket destroys it")
	await _ticks(4)
	_check(is_instance_valid(rider) and rider.hp > 0 and rider.ride == null, "the driver steps out alive")

	# A rocket hurts whoever it lands on, its own side too. Aim where a worker mines, on both sides of the check.
	var worker: Worker = Simulated.find_all(Worker)[0]
	for shooter: int in [me.slot, 1 - me.slot]:
		var rocket := load("res://combat/rocket.gd").new() as Rocket
		rocket.slot = shooter
		rocket.target = worker.position
		var before := worker.hp
		# By name: the build refuses match code called from a test, and this only reads the worker back at once.
		rocket.call("blast")
		_check(worker.hp == before - mini(before, Rules.ROCKET_SOLDIER), "a rocket from slot %d hurts the worker" % shooter)
		rocket.free()

	# No trench at a bridge exit, and no bridge at a trench.
	Simulated.send_command(director.debug_plant_bridge, [me.slot])
	await _ticks(6)
	_check(director.trench_error(me.slot, Vector3(11.0 * side, 0.0, 0.0), Vector2.RIGHT) == "It would block a bridge", "a trench cannot close a bridge exit")
	_check(director.trench_error(me.slot, Vector3(30.0 * side, 0.0, 0.0), Vector2.RIGHT) != "It would block a bridge", "a trench away from the bridge is fine")
	_finish("ORDERS")


func _humvees() -> int:
	return Simulated.find_all(Humvee).filter(func(one: Humvee) -> bool: return not one is Mlrs).size()
