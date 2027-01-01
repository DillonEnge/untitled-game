extends "res://tests/harness.gd"

# A soldier plants its charge, by key with the squad near it, or by an order from the table. The blast breaks much, and those on their
# own get away from it. A new charge comes with fresh rounds.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var side := 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3.ZERO, 400.0])
	var lead := _own_soldier()
	var mate := _own_soldier(lead)
	var heart := _enemy_heart()
	var wall := heart.position + Vector3((Rules.PLINTH.x + 1.5) * side, 0.05, 12.0)
	_check(lead.charge and mate.charge, "a soldier starts with a charge")

	# Nobody shoots back.
	for foe: Soldier in Simulated.find_all(Soldier):
		if foe.team_slot != me.slot:
			await _teleport(foe, Vector3(-90.0 * side, 0.05, 70.0))

	# On foot, with one who follows.
	await _teleport(lead, wall)
	await _teleport(mate, wall + Vector3(3.0 * side, 0.0, 2.0))
	await _possess(lead)
	await _land()
	await _press(KEY_G)
	_look_at(wall + Vector3(-5.0 * side, 2.0, 0.0))
	await _ticks(10)
	_check(hud_says("plant 2 charges"), "the screen names the key")
	var hp := mate.hp
	await _press(KEY_C)
	_check(Simulated.find_all(Charge).size() == 2 and not lead.charge and not mate.charge, "C plants both charges")
	_look_at(wall + Vector3(100.0 * side, 2.0, 30.0))
	_key(KEY_W, true)
	await _ticks(200)
	_key(KEY_W, false)
	_check(heart.glass_hp == Rules.GLASS_HP, "the fuse burns first")
	await _until(func() -> bool: return Simulated.find_all(Charge).is_empty(), 6.0)
	await _ticks(4)
	_check(heart.glass_hp == Rules.GLASS_HP - 2 * Rules.CHARGE_HEAVY, "the glass takes both: %d left" % heart.glass_hp)
	_check(mate.hp == hp and lead.hp == Rules.SOLDIER_HP, "both are away in time")
	await _press(KEY_C)
	_check(Simulated.find_all(Charge).is_empty(), "there is only one each")
	await _go_home()

	# It comes back with the supplies, and the last arms stay for the guns.
	Simulated.send_command(director.debug_arm, [me.slot, Rules.ARMS_KEEP + Rules.CHARGE_ARMS - 1])
	await _teleport(mate, me.base_position() + Vector3(-28.0 * side, 0.05, 40.0))
	await _teleport(lead, me.base_position() + Vector3(-28.0 * side, 0.05, 20.0))
	await _ticks(10)
	_check(not mate.charge and not lead.charge, "with few arms there is none")
	Simulated.send_command(director.debug_arm, [me.slot, Rules.ARMS_KEEP + Rules.CHARGE_ARMS])
	await _until(func() -> bool: return mate.charge or lead.charge, 5.0)
	_check(mate.charge != lead.charge, "with more, one gets its charge")

	# From the table.
	var one := mate if mate.charge else lead
	await _teleport(one, wall + Vector3(20.0 * side, 0.0, 0.0))
	orders.selected = [one]
	var left := heart.glass_hp
	_check(orders.verb(heart) == "Blow up", "a right click on the enemy heart means this")
	orders._blow_up(heart)
	await _until(func() -> bool: return not one.charge, 15.0)
	_check(not one.charge, "it walks there and plants")
	await _until(func() -> bool: return Simulated.find_all(Charge).is_empty(), 8.0)
	await _ticks(4)
	_check(heart.glass_hp == left - Rules.CHARGE_HEAVY and one.hp == Rules.SOLDIER_HP, "the glass breaks further, %d to %d, and it got away with %d hp" % [left, heart.glass_hp, one.hp])
	_finish("CHARGE")


func hud_says(what: String) -> bool:
	return current_scene.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text.contains(what))
