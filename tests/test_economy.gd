extends "res://tests/harness.gd"

# Dropped goods stay on the table, a mortar shot spends bank metal, and haul rank moves a plan to the front.


func _run() -> void:
	if not await _boot():
		return
	_check(director.haul_order(me.slot) == "BPMT", "haul starts as bridge, pipe, mortar, trench")
	Simulated.send_command(me.order_haul, ["T"])
	await _ticks(4)
	_check(director.haul_order(me.slot) == "TBPM", "raising trench puts it first")
	Simulated.send_command(me.order_haul, ["B"])
	await _ticks(4)
	_check(director.haul_order(me.slot) == "BTPM", "raising bridge puts it first again")

	var soldier: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot == me.slot:
			soldier = unit
			break
	var deposit: Deposit = Simulated.find_all(Deposit)[0]
	await _possess(soldier)
	await _land()
	Simulated.send_command(director.debug_teleport, [soldier, deposit.position])
	await _ticks(4)
	await _press(KEY_F)
	await _ticks(4)
	_check(me.carry_metal == 1, "mine fills carry metal")
	var home := Vector3(Rules.BASE_X if me.slot == 0 else -Rules.BASE_X, 0.05, 8.0)
	Simulated.send_command(director.debug_teleport, [soldier, home])
	await _ticks(4)
	await _possess(_other(soldier))
	await _ticks(6)
	_check(me.carry_metal == 0, "hop clears the carry")
	var pile: Pickup = null
	for drop: Pickup in Simulated.find_all(Pickup):
		if drop.metal >= 1:
			pile = drop
	_check(pile != null, "hop leaves a metal pickup")
	if pile == null:
		quit(1)
		return
	await _land()
	soldier = me.possessed
	Simulated.send_command(director.debug_teleport, [soldier, pile.position])
	await _ticks(4)
	await _press(KEY_F)
	await _ticks(4)
	_check(me.carry_metal == 1, "a soldier can take the dropped metal")
	await _ticks(4)
	_check(not is_instance_valid(pile) or pile.metal == 0, "taking the drop empties that metal")

	Simulated.send_command(director.debug_plant_mortar, [me.slot])
	await _ticks(6)
	Simulated.send_command(director.debug_fire_mortar, [me.slot, Vector3(0.0, 0.0, 0.0)])
	await _ticks(6)
	_check(Simulated.find_all(Shell).is_empty(), "a mortar shot with no bank metal does not fire")
	Simulated.send_command(director.debug_store, [me.slot, Rules.SHELL_METAL, 0])
	await _ticks(4)
	Simulated.send_command(director.debug_fire_mortar, [me.slot, Vector3(0.0, 0.0, 0.0)])
	await _ticks(6)
	_check(Simulated.find_all(Shell).size() == 1, "a mortar shot fires when the bank holds 1 metal")
	_check(int(director.metal_bank.get(me.slot, 0)) == 0, "the shot spends that metal")
	_finish("ECONOMY")


func _other(soldier: Soldier) -> Soldier:
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit != soldier and unit.team_slot == me.slot:
			return unit
	return null
