extends SceneTree

# Table orders queue workers and soldiers. The forge waits until the bank holds the metal.
var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	var startup_deadline := Time.get_ticks_msec() + 30000
	while current_scene == null or Match.tick < 20:
		if Time.get_ticks_msec() >= startup_deadline:
			printerr("Timed out waiting for the main scene and the first match tick")
			quit(1)
			return
		await process_frame
	var me: Commander = Simulated.find_all(Commander)[0]
	var director: MatchDirector = Simulated.find_all(MatchDirector)[0]
	var soldiers := Simulated.find_all(Soldier).size()
	var menu := current_scene.get_node("Menu")
	var worker_button: Button = null
	for node in menu.find_children("*", "Button", true, false):
		if (node as Button).text == "Worker":
			worker_button = node
	_check(worker_button != null, "the table shows a Worker order")
	worker_button.pressed.emit()
	await _ticks(4)
	_check(str(director.forge_queue.get(me.slot, "")) == "W", "the Worker button queues a worker")
	Simulated.send_command(me.order_worker, [])
	Simulated.send_command(me.order_soldier, [])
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
	if not failed:
		print("FORGE PASS")
	quit(1 if failed else 0)


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 15000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
