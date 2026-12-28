extends "res://tests/harness.gd"


func _run() -> void:
	if not await _boot():
		return
	var soldiers: Array = []
	var deadline := Time.get_ticks_msec() + 10000
	while soldiers.size() < 2 and Time.get_ticks_msec() < deadline:
		await process_frame
		soldiers = Simulated.find_all(load("res://units/soldier.gd"))
	_check(soldiers.size() >= 2, "starting soldiers spawned")
	if soldiers.size() < 2:
		quit(1)
		return
	var first: Node = soldiers[0]
	var second: Node = soldiers[1]
	await _possess(first)
	await _ticks(8)
	_check(me.mode == Commander.Mode.POSSESSING, "possess starts the flight into the soldier")
	_check(_glows(first), "possessed soldier glows")
	await _land()
	_check(me.mode == Commander.Mode.POSSESSED, "possess enters soldier view")
	await _possess(second)
	await _ticks(8)
	_check(_glows(second), "hop moves the glow")
	_check(not _glows(first), "previous soldier loses glow")
	await _land()
	Simulated.send_command(director.debug_kill, [second])
	await _ticks(8)
	_check(me.mode == Commander.Mode.SPECTATING, "death starts spectator lockout")
	_check(float(me.get("spectator_left")) > 0.0, "spectator timer is running")
	_finish("STAGE3")


func _glows(soldier: Node) -> bool:
	return (soldier.get_node("Glow") as Node3D).visible
