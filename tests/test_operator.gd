extends "res://tests/harness.gd"

# The forge works only while somebody stands at its terminal. That one can be sent away, replaced and killed.


func _run() -> void:
	if not await _boot():
		return
	Simulated.send_command(director.debug_self_run, [false])
	Simulated.send_command(director.debug_store, [me.slot, 6, 0])
	await _ticks(4)
	var first := director.operator_of(me.slot)
	var other := _own_worker()
	_check(first != null and other != null, "a side starts with an operator and a free worker")
	Simulated.send_command(me.order_unit, ["S"])
	await _until(func() -> bool: return director.gen_left[me.slot] > 0.0, 5.0)
	_check(director.gen_left[me.slot] > 0.0, "the forge works with its operator there")

	Simulated.send_command(me.send_walk, [first, Vector3(120.0, 0.0, -10.0)])
	await _ticks(20)
	var left: float = director.gen_left[me.slot]
	await _ticks(40)
	_check(director.operator_of(me.slot) == null and director.gen_left[me.slot] == left and director.forge_queue[me.slot] == "S", "it stands still when the operator is sent away")

	var forge: Machine = Simulated.find_all(Machine).filter(func(one: Machine) -> bool: return one.kind == 0 and one.slot == me.slot)[0]
	orders.selected = [other]
	_check(orders.work_verb(forge) == "Operate", "a right click on the forge puts a worker to it")
	await _press(KEY_O)
	await _until(func() -> bool: return director.operator_of(me.slot) == other, 30.0)
	_check(director.operator_of(me.slot) == other, "another worker takes the post")
	await _until(func() -> bool: return director.forge_queue[me.slot] == "", 60.0)
	_check(director.forge_queue[me.slot] == "", "and the queue goes on")

	Simulated.send_command(me.send_operate, [first])
	await _until(func() -> bool: return director.operator_of(me.slot) == first, 30.0)
	_check(director.operator_of(me.slot) == first and other.task == "", "a new operator relieves the old one")

	Simulated.send_command(me.order_unit, ["S"])
	await _ticks(10)
	Simulated.send_command(director.debug_kill_workers, [])
	await _ticks(10)
	left = director.gen_left[me.slot]
	await _ticks(40)
	_check(director.operator_of(me.slot) == null and director.gen_left[me.slot] == left, "it stands still when the operator dies")

	# With no worker left, a soldier does it.
	var soldier := _own_soldier()
	orders.selected = [soldier]
	_check(orders.work_verb(forge) == "Operate", "a soldier can be put to it too")
	await _press(KEY_O)
	await _until(func() -> bool: return director.operator_of(me.slot) == soldier, 30.0)
	_check(director.operator_of(me.slot) == soldier, "a soldier takes the post")
	Simulated.send_command(me.order_unit, ["W"])
	await _until(func() -> bool: return _own_worker() != null, 90.0)
	_check(_own_worker() != null, "and the side has a worker again")
	Simulated.send_command(me.send_operate, [_own_worker()])
	await _until(func() -> bool: return director.operator_of(me.slot) is Worker, 40.0)
	_check(director.operator_of(me.slot) is Worker, "a worker finds room beside the soldier")
	_finish("OPERATOR")
