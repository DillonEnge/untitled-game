extends "res://tests/harness.gd"

# Plans a bridge from the table and lets a worker finish it with carried metal.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	await _place(KEY_B, Vector3(0.0, 0.0, 10.0))
	_check(_bridges().size() == 1, "the table plans a bridge")
	if _bridges().is_empty():
		quit(1)
		return
	var bridge: Bridge = _bridges()[0]
	_check(not bridge.built(), "the plan starts unfinished")
	Simulated.send_command(director.debug_store, [me.slot, 1, Rules.CAN])
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	var born := 0
	while Simulated.find_all(Worker).is_empty() and born < 40:
		await _ticks(60)
		born += 1
	_check(not Simulated.find_all(Worker).is_empty(), "the forge makes a worker to build the bridge")
	await _put_to_build("B")
	var built := 0
	while is_instance_valid(bridge) and not bridge.built() and built < 480:
		await _ticks(60)
		built += 1
	if not is_instance_valid(bridge) or not bridge.built():
		print("bridge metal %s z %s tick %d waited %d" % [bridge.metal if is_instance_valid(bridge) else -1, bridge.position.z if is_instance_valid(bridge) else 0.0, Match.tick, built])
		for worker: Worker in Simulated.find_all(Worker):
			var ore_at := worker.ore.position if worker.ore != null and is_instance_valid(worker.ore) else Vector3.ZERO
			print("worker s%d %s carry %d at %.1f %.1f ore %.1f %.1f" % [worker.team_slot, Worker.Job.find_key(worker.job), worker.carry_metal, worker.position.x, worker.position.z, ore_at.x, ore_at.z])
		for deposit: Deposit in Simulated.find_all(Deposit):
			print("deposit left %d at %.1f %.1f" % [deposit.remaining, deposit.position.x, deposit.position.z])
	_check(is_instance_valid(bridge) and bridge.built(), "a worker finishes the bridge with carried metal")
	_finish("BRIDGE WORKER")


func _bridges() -> Array:
	return Simulated.find_all(Bridge)
