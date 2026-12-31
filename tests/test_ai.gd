extends "res://tests/harness.gd"

# Workers haul metal. Soldiers hold, move, and attack from table orders.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var soldier: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot == me.slot:
			soldier = unit
			break
	_check(soldier != null, "a soldier is on the table")
	await _click(soldier.global_position)
	_check(orders.selected == [soldier], "clicking a soldier selects it")
	var start := soldier.position
	var dest := start + Vector3(-8.0 if me.slot == 0 else 8.0, 0.0, 6.0)
	await _send(soldier, dest)
	await _ticks(8)
	_check(soldier.duty == Soldier.Duty.MOVE, "a move order puts the soldier in MOVE")
	var walked := 0
	while soldier.position.distance_to(start) < 2.0 and walked < 20:
		await _ticks(30)
		walked += 1
	_check(soldier.position.distance_to(start) >= 2.0, "the ordered soldier walks toward the point")
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(4)
	var foe: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot != me.slot:
			foe = unit
	_check(foe != null, "an enemy soldier is on the table")
	Simulated.send_command(director.debug_teleport, [soldier, Vector3(20.0, 0.05, 0.0)])
	Simulated.send_command(director.debug_teleport, [foe, Vector3(12.0, 0.05, 0.0)])
	await _ticks(4)
	var foe_hp := foe.hp
	await _send(soldier, foe.global_position)
	await _ticks(8)
	_check(soldier.duty == Soldier.Duty.ATTACK, "an attack order puts the soldier in ATTACK")
	var shot := 0
	while foe.hp >= foe_hp and shot < 20:
		await _ticks(30)
		shot += 1
	_check(foe.hp < foe_hp, "the ordered soldier shoots the enemy")
	var ore := 0
	for deposit: Deposit in Simulated.find_all(Deposit):
		ore += deposit.remaining
	Simulated.send_command(director.debug_store, [me.slot, 1, 0])
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	var born := 0
	while Simulated.find_all(Worker).is_empty() and born < 30:
		await _ticks(60)
		born += 1
	_check(not Simulated.find_all(Worker).is_empty(), "the forge makes the ordered worker")
	var worker := _own_worker()
	await _ticks(120)
	_check(worker.idle() and worker.carry_metal == 0, "a new worker waits for a task")
	var near: Deposit = null
	for deposit: Deposit in Simulated.find_all(Deposit):
		if deposit.position.x * worker.position.x > 0.0 and (near == null or worker.flat(deposit.position) < worker.flat(near.position)):
			near = deposit
	await _press(KEY_I)
	_check(orders.selected == [worker], "I selects the idle worker")
	current_scene.get_node("MacroRig").look_at_table(near.position)
	await _ticks(20)
	await _order(near.global_position)
	_check(worker.task == "O" and worker.ore == near, "a right click on metal puts it to mining there")
	var hauled := 0
	var left := ore
	while left >= ore and hauled < 120:
		await _ticks(60)
		left = 0
		for deposit: Deposit in Simulated.find_all(Deposit):
			left += deposit.remaining
		hauled += 1
	_check(left < ore, "the worker mines a deposit")
	var banked := 0
	while int(director.metal_bank.get(me.slot, 0)) <= 0 and banked < 120:
		await _ticks(60)
		banked += 1
	_check(int(director.metal_bank.get(me.slot, 0)) > 0, "the worker delivers metal to the bank")
	await _until(func() -> bool: return worker.job == Worker.Job.TO_ORE and worker.ore == near, 5.0)
	_check(worker.job == Worker.Job.TO_ORE and worker.ore == near, "it goes back to the same deposit for more")
	Simulated.send_command(me.send_rest, [worker])
	await _ticks(6)
	_check(worker.idle(), "Hold takes its task away")
	var spot := worker.position + Vector3(0.0, 0.0, 6.0)
	Simulated.send_command(me.send_walk, [worker, spot])
	await _until(func() -> bool: return worker.idle() and worker.flat(spot) < 1.0, 6.0)
	_check(worker.idle() and worker.flat(spot) < 1.0, "it walks where it is sent and waits there")
	# A new plan sends nobody, not even the worker that is selected. Sent to it, it builds, and waits again when it is done.
	orders.selected = [worker]
	current_scene.get_node("MacroRig").look_at_table(Vector3(60.0 * signf(near.position.x), 0.0, 0.0))
	await _ticks(20)
	var ditch := Vector3(50.0 * signf(near.position.x), 0.0, 0.0)
	await _trenches([ditch, ditch])
	var plan := worker.trench_job()
	_check(plan != null and worker.idle(), "a new plan sends nobody")
	Simulated.send_command(me.send_dig, [worker, plan])
	await _until(func() -> bool: return worker.task == "T", 2.0)
	_check(worker.task == "T", "a worker sent to a plan builds it")
	await _until(func() -> bool: return plan.metal > 0, 60.0)
	_check(plan.metal > 0, "it carries metal to the plan")
	# One wait ends after a minute on the clock, which a busy machine can use up.
	for i in 4:
		await _until(func() -> bool: return worker.idle(), 60.0)
	_check(plan.built() and worker.idle() and worker.carry_metal == 0, "a builder with its plan done waits, with empty hands")
	_finish("AI")
