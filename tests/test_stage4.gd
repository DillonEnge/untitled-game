extends "res://tests/harness.gd"


func _run() -> void:
	if not await _boot():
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
	await _possess(soldier)
	await _ticks(6)
	await _land()
	Simulated.send_command(director.debug_teleport, [soldier, deposit.position])
	await _ticks(4)
	await _press(KEY_F)
	await _ticks(6)
	_check(int(me.get("carry_metal")) == 1, "mine fills carry metal")
	var river: Node3D = Simulated.find_all(load("res://economy/oil_river.gd"))[0]
	Simulated.send_command(director.debug_teleport, [soldier, river.position])
	await _ticks(4)
	await _press(KEY_F)
	await _ticks(6)
	_check(int(me.get("carry_oil")) == Rules.CAN, "river fills carry oil")
	var other: Node3D = null
	for candidate: Node3D in soldiers:
		if candidate != soldier and int(candidate.get("team_slot")) == int(soldier.get("team_slot")):
			other = candidate
			break
	_check(other != null, "another soldier exists to hop to")
	if other == null:
		quit(1)
		return
	await _possess(other)
	await _ticks(6)
	_check(int(me.get("carry_metal")) == 0 and int(me.get("carry_oil")) == 0, "hop drops carried metal and oil")
	var hopped := false
	for pile: Node in Simulated.find_all(load("res://economy/pickup.gd")):
		if int(pile.get("metal")) >= 1 and int(pile.get("oil")) >= 1:
			hopped = true
	_check(hopped, "hop leaves the dropped metal and oil on the table")
	await _land()
	soldier = other
	Simulated.send_command(director.debug_teleport, [soldier, deposit.position])
	await _ticks(4)
	await _press(KEY_F)
	await _ticks(6)
	Simulated.send_command(director.debug_teleport, [soldier, river.position])
	await _ticks(4)
	await _press(KEY_F)
	await _ticks(6)
	_check(int(me.get("carry_metal")) == 1 and int(me.get("carry_oil")) == Rules.CAN, "the next soldier can gather again")
	Simulated.send_command(director.debug_teleport, [soldier, me.call("base_position") + Vector3(-26.0 * signf(me.call("base_position").x), 0.0, 0.0)])
	await _ticks(2)
	await _press(KEY_R)
	await _ticks(8)
	var slot := int(me.get("slot"))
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
	await _possess(soldier)
	await _ticks(6)
	await _land()
	Simulated.send_command(director.debug_teleport, [soldier, deposit.position])
	await _ticks(4)
	await _press(KEY_F)
	await _ticks(6)
	_check(int(me.get("carry_metal")) == 1, "mine fills carry metal again")
	Simulated.send_command(director.debug_kill, [soldier])
	await _ticks(6)
	_check(int(me.get("carry_metal")) == 0 and int(me.get("carry_oil")) == 0, "death drops carried metal and oil")
	var died := false
	for pile: Node in Simulated.find_all(load("res://economy/pickup.gd")):
		if int(pile.get("metal")) >= 1:
			died = true
	_check(died and Simulated.find_all(load("res://economy/pickup.gd")).size() >= 2, "death leaves the dropped metal on the table")
	_finish("STAGE4")
