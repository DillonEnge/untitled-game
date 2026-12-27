extends SceneTree

var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	if not await _boot():
		return
	var commander := await _owner_commander()
	if commander == null:
		quit(1)
		return
	await _ticks(4)
	var deposits := Simulated.find_all(load("res://economy/deposit.gd"))
	_check(deposits.size() == 8, "eight metal deposits spawned")
	_check(Simulated.find_all(load("res://economy/oil_river.gd")).size() == 1, "oil river spawned")
	_check(Simulated.find_all(load("res://economy/machine.gd")).size() == 4, "two machines per side")
	var soldiers := Simulated.find_all(load("res://units/soldier.gd"))
	if soldiers.is_empty() or deposits.is_empty():
		_check(false, "soldiers and deposits exist for mining")
		quit(1)
		return
	var soldier: Node3D = soldiers[0]
	var deposit: Node3D = deposits[0]
	Simulated.send_command(commander.possess, [soldier])
	await _ticks(6)
	await _land(commander)
	var director_early: Node = Simulated.find_all(load("res://battlefield/match_director.gd"))[0]
	Simulated.send_command(director_early.debug_teleport, [soldier, deposit.position])
	await _ticks(4)
	Simulated.send_command(commander.mine, [])
	await _ticks(6)
	_check(int(commander.get("carry_metal")) == 1, "mine fills carry metal")
	var river: Node3D = Simulated.find_all(load("res://economy/oil_river.gd"))[0]
	Simulated.send_command(director_early.debug_teleport, [soldier, river.position])
	await _ticks(4)
	Simulated.send_command(commander.scoop_oil, [])
	await _ticks(6)
	_check(int(commander.get("carry_oil")) == 1, "river fills carry oil")
	var other: Node3D = null
	for candidate: Node3D in soldiers:
		if candidate != soldier and int(candidate.get("team_slot")) == int(soldier.get("team_slot")):
			other = candidate
			break
	_check(other != null, "another soldier exists to hop to")
	if other == null:
		quit(1)
		return
	Simulated.send_command(commander.hop, [other])
	await _ticks(6)
	_check(int(commander.get("carry_metal")) == 0 and int(commander.get("carry_oil")) == 0, "hop drops carried metal and oil")
	await _land(commander)
	soldier = other
	Simulated.send_command(director_early.debug_teleport, [soldier, deposit.position])
	await _ticks(4)
	Simulated.send_command(commander.mine, [])
	await _ticks(6)
	Simulated.send_command(director_early.debug_teleport, [soldier, river.position])
	await _ticks(4)
	Simulated.send_command(commander.scoop_oil, [])
	await _ticks(6)
	_check(int(commander.get("carry_metal")) == 1 and int(commander.get("carry_oil")) == 1, "the next soldier can gather again")
	Simulated.send_command(director_early.debug_teleport, [soldier, commander.call("base_position")])
	await _ticks(2)
	Simulated.send_command(commander.deliver, [])
	await _ticks(8)
	var director: Node = Simulated.find_all(load("res://battlefield/match_director.gd"))[0]
	var slot := int(commander.get("slot"))
	_check(int(director.get("metal_bank").get(slot, 0)) >= 1, "deliver stores metal at base")
	var spawned_before := int(director.get("spawned_soldiers"))
	await _ticks(120)
	_check(int(director.get("spawned_soldiers")) == spawned_before, "the forge waits for an order")
	Simulated.send_command(director.debug_order, [slot, "S"])
	await _ticks(4)
	var waited := 0
	while int(director.get("spawned_soldiers")) <= spawned_before and waited < 20:
		await _ticks(60)
		waited += 1
	_check(int(director.get("spawned_soldiers")) > spawned_before, "a queued soldier is made after delivery")
	var machine: Node = Simulated.find_all(load("res://economy/machine.gd"))[0]
	Simulated.send_command(director.debug_break_machine, [machine])
	await _ticks(4)
	_check(int(machine.get("hp")) == 0, "machine can be destroyed")
	Simulated.send_command(director.debug_store, [slot, 1, 0])
	Simulated.send_command(director.debug_order, [slot, "S"])
	var after_break := int(director.get("spawned_soldiers"))
	await _ticks(120)
	_check(int(director.get("spawned_soldiers")) == after_break, "destroyed machine stops that generation path")
	Simulated.send_command(commander.possess, [soldier])
	await _ticks(6)
	await _land(commander)
	Simulated.send_command(director.debug_teleport, [soldier, deposit.position])
	await _ticks(4)
	Simulated.send_command(commander.mine, [])
	await _ticks(6)
	_check(int(commander.get("carry_metal")) == 1, "mine fills carry metal again")
	Simulated.send_command(director.debug_kill, [soldier])
	await _ticks(6)
	_check(int(commander.get("carry_metal")) == 0 and int(commander.get("carry_oil")) == 0, "death drops carried metal and oil")
	if not failed:
		print("STAGE4 PASS")
	quit(1 if failed else 0)


func _boot() -> bool:
	var startup_deadline := Time.get_ticks_msec() + 30000
	while current_scene == null or Match.tick < 1:
		if Time.get_ticks_msec() >= startup_deadline:
			printerr("Timed out waiting for the main scene and the first match tick")
			quit(1)
			return false
		await process_frame
	return true


func _owner_commander() -> Node:
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		for c: Node in Simulated.find_all(load("res://player/commander.gd")):
			if c.get("is_owner"):
				return c
	_check(false, "a commander was made for the host")
	return null


func _land(commander: Commander) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while commander.mode == Commander.Mode.POSSESSING and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 10000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
