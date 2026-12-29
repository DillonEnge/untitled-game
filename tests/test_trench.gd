extends "res://tests/harness.gd"

# Plans a trench on the own bank, lets a worker finish it, and checks that only a built trench takes a soldier down.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	_check(Simulated.find_all(Trench).size() == 4, "a match starts with four trenches")
	for trench: Trench in Simulated.find_all(Trench):
		_check(trench.built() and trench.slot == -1, "a starting trench is finished and neutral")
	var side := 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_clear_trees, [Vector3(56.0 * side, 0.0, 0.0), 30.0])
	await _ticks(4)
	await _trenches([Vector3(-56.0 * side, 0.0, 0.0), Vector3(-56.0 * side, 0.0, 0.0)])
	_check(_plans().is_empty(), "the enemy bank does not take a trench plan")
	await _trenches([Vector3(56.0 * side, 0.0, 6.0), Vector3(56.0 * side, 0.0, 6.0)])
	_check(_plans().size() == 1, "two clicks on one spot plan one trench")
	if _plans().is_empty():
		quit(1)
		return
	var plan: Trench = _plans()[0]
	_check(absf(plan.position.z - 6.0) < 0.6, "it stands where the clicks were")
	_check(not plan.built(), "the plan starts unfinished")
	var soldier := _own_soldier()
	_check(soldier != null, "a soldier stands for the walk check")
	if soldier == null:
		quit(1)
		return
	Simulated.send_command(director.debug_teleport, [soldier, plan.position + Vector3(0.0, 0.05, 4.0)])
	await _ticks(6)
	await _send(soldier, plan.position + Vector3(0.0, 0.0, -4.0))
	var crossed := 0
	_check((plan.get_node("Ghost") as Node3D).visible and not (plan.get_node("Model") as Node3D).visible, "a plan is not dug yet")
	while is_instance_valid(soldier) and soldier.position.z > plan.position.z - 2.0 and crossed < 80:
		await _ticks(15)
		crossed += 1
	_check(is_instance_valid(soldier) and soldier.position.z < plan.position.z - 2.0, "a soldier walks through an unfinished trench")
	Simulated.send_command(director.debug_store, [me.slot, 1, 1])
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	var born := 0
	while Simulated.find_all(Worker).is_empty() and born < 40:
		await _ticks(60)
		born += 1
	_check(not Simulated.find_all(Worker).is_empty(), "the forge makes a worker to build the trench")
	await _put_to_build("T")
	var built := 0
	while is_instance_valid(plan) and not plan.built() and built < 480:
		await _ticks(60)
		built += 1
	if not is_instance_valid(plan) or not plan.built():
		print("trench metal %s at %.1f %.1f" % [plan.metal if is_instance_valid(plan) else -1, plan.position.x if is_instance_valid(plan) else 0.0, plan.position.z if is_instance_valid(plan) else 0.0])
		for worker: Worker in Simulated.find_all(Worker):
			print("worker s%d %s carry %d at %.1f %.1f" % [worker.team_slot, Worker.Job.find_key(worker.job), worker.carry_metal, worker.position.x, worker.position.z])
		Simulated.send_command(director.debug_fill_ore, [me.slot])
	_check(is_instance_valid(plan) and plan.built(), "a worker finishes the trench with carried metal")
	if not is_instance_valid(plan) or not plan.built():
		quit(1)
		return
	_check(Simulated.find_all(Trench).size() == 5, "the finished trench stays with the starting four")
	Simulated.send_command(director.debug_teleport, [soldier, plan.position + Vector3(0.0, 0.05, 4.0)])
	await _ticks(6)
	var beyond := plan.position + Vector3(0.0, 0.0, -4.0)
	await _send(soldier, beyond)
	var lowest := 0.0
	var until := Match.tick + 600
	while Match.tick < until and is_instance_valid(soldier) and soldier.flat(beyond) > 1.5:
		lowest = minf(lowest, soldier.position.y)
		await process_frame
	_check(lowest < -0.7, "a soldier goes down into a finished trench")
	_check(is_instance_valid(soldier) and soldier.flat(beyond) <= 1.5, "and comes out on the other side")
	await _trenches([Vector3(56.0 * side, 0.0, -8.0), Vector3(56.0 * side, 0.0, -8.0)])
	_check(_plans().size() == 1, "a finished trench leaves room for another plan")
	_finish("TRENCH")


func _plans() -> Array[Trench]:
	var plans: Array[Trench] = []
	for trench: Trench in Simulated.find_all(Trench):
		if trench.slot == me.slot and not trench.built():
			plans.append(trench)
	return plans
