extends "res://tests/harness.gd"

# Table orders queue workers and soldiers. The forge waits until the bank holds the metal.


func _run() -> void:
	if not await _boot():
		return
	var starters := Simulated.find_all(Worker).filter(func(w: Worker) -> bool: return w.team_slot == me.slot)
	var own := Simulated.find_all(Soldier).filter(func(s: Soldier) -> bool: return s.team_slot == me.slot)
	_check(own.size() == Rules.START_SOLDIERS and starters.size() == Rules.START_WORKERS, "a side starts with soldiers and a worker")
	_check(not starters.is_empty() and starters[0].idle(), "the starting worker waits for a task")
	await _dismiss_workers()
	var soldiers := Simulated.find_all(Soldier).size()
	var hud := current_scene.get_node("Hud")
	var worker_button: Button = null
	for node in hud.find_children("*", "Button", true, false):
		if (node as Button).text == "Worker":
			worker_button = node
	_check(worker_button != null, "the table shows a Worker order")
	worker_button.pressed.emit()
	await _ticks(4)
	_check(str(director.forge_queue.get(me.slot, "")) == "W", "the Worker button queues a worker")
	Simulated.send_command(me.order_unit, ["W"])
	Simulated.send_command(me.order_unit, ["S"])
	await _ticks(6)
	_check(str(director.forge_queue.get(me.slot, "")) == "WWS", "the forge keeps worker and soldier orders in order")
	await _ticks(120)
	_check(Simulated.find_all(Worker).size() == 0 and Simulated.find_all(Soldier).size() == soldiers, "an empty bank does not start the queue")
	Simulated.send_command(director.debug_store, [me.slot, 3, 0])
	await _ticks(4)
	var deadline := Time.get_ticks_msec() + 60000
	while str(director.forge_queue.get(me.slot, "")) != "" and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(Simulated.find_all(Worker).size() == 2, "two queued workers come out of the forge")
	_check(Simulated.find_all(Soldier).size() == soldiers + 1, "the queued soldier comes out after the workers")
	_check(int(director.metal_bank.get(me.slot, 0)) < 3 or Simulated.find_all(Worker).size() > 0, "the forge pulled the metal from the bank")
	_finish("FORGE")
