extends "res://tests/harness.gd"

# Dropped goods stay on the table, and an MLRS salvo spends arms.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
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

	Simulated.send_command(director.debug_plant_mlrs, [me.slot])
	await _ticks(6)
	# Out of reach of the base, which would fill its rack.
	Simulated.send_command(director.debug_ride, [Simulated.find_all(Mlrs)[0], Vector3(60.0 * (1.0 if me.slot == 0 else -1.0), 0.0, -14.0), Rules.TANK])
	await _ticks(4)
	Simulated.send_command(director.debug_arm, [me.slot, Rules.ROCKET_ARMS - 1])
	await _ticks(4)
	Simulated.send_command(director.debug_fire_mlrs, [me.slot, Vector3(0.0, 0.0, 0.0)])
	await _ticks(6)
	_check(Simulated.find_all(Rocket).is_empty(), "an MLRS shot without enough arms does not fire")
	Simulated.send_command(director.debug_arm, [me.slot, Rules.ROCKET_ARMS])
	await _ticks(4)
	Simulated.send_command(director.debug_fire_mlrs, [me.slot, Vector3(0.0, 0.0, 0.0)])
	await _ticks(6)
	_check(Simulated.find_all(Rocket).size() == 1, "an MLRS shot fires when its rack holds enough arms")
	_check((Simulated.find_all(Mlrs)[0] as Mlrs).arms == 0 and int(director.arms_bank.get(me.slot, 0)) == Rules.ROCKET_ARMS, "the shot spends those arms, and none of the base")
	_finish("ECONOMY")


func _other(soldier: Soldier) -> Soldier:
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit != soldier and unit.team_slot == me.slot:
			return unit
	return null
