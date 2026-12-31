extends "res://tests/harness.gd"

# A match starts with a little metal at each base, and a builder fetches it from there when that is the shortest trip.


func _run() -> void:
	spend = false
	if not await _boot():
		return
	var side := 1.0 if me.slot == 0 else -1.0
	_check(int(director.metal_bank[me.slot]) == Rules.METAL_KEEP, "the base starts with %d metal" % director.metal_bank[me.slot])
	var ore := _ore()
	# Behind the base, far from every deposit.
	var at := Vector3((Rules.BASE_X + 45.0) * side, 0.0, 50.0)
	Simulated.send_command(director.debug_clear_trees, [at, 40.0])
	# They stand until the end of the tick.
	await _ticks(4)
	Simulated.send_command(me.order_trench, [at, at + Vector3(0.0, 0.0, 8.0)])
	await _ticks(6)
	_check(Simulated.find_all(Trench).size() >= 1, "a trench is planned behind the base")
	if failed:
		_finish("RESERVE")
		return
	var trench: Trench = Simulated.find_all(Trench)[0]
	for worker: Worker in Simulated.find_all(Worker):
		if worker.team_slot == me.slot:
			Simulated.send_command(me.send_dig, [worker, trench])
	await _until(func() -> bool: return trench.metal >= Rules.METAL_KEEP, 60.0)
	_check(trench.metal >= Rules.METAL_KEEP and int(director.metal_bank[me.slot]) == 0, "its metal comes from the base: %d in the trench, %d left" % [trench.metal, director.metal_bank[me.slot]])
	_check(_ore() >= ore - 2, "the deposits are left alone until then")
	await _until(func() -> bool: return trench.built(), 90.0)
	_check(trench.built(), "the last load comes out of the ground")
	_finish("RESERVE")


func _ore() -> int:
	var sum := 0
	for deposit: Deposit in Simulated.find_all(Deposit):
		sum += deposit.remaining
	return sum
