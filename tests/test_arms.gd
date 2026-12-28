extends "res://tests/harness.gd"

# More metal on each bank, trenches that hide, and a mortar the dome can shoot down.


func _run() -> void:
	if not await _boot():
		return
	var rules: Rules = Simulated.find_all(Rules)[0]
	var bank_metal := 0
	var near_d := 1000.0
	var far_d := -1.0
	var near_left := 0
	var far_left := 0
	for deposit: Deposit in Simulated.find_all(Deposit):
		_check(deposit.remaining == rules.deposit_metal(deposit.position), "deposit metal follows distance from base")
		_check(deposit.remaining >= Rules.DEPOSIT_NEAR, "a deposit holds a lot more metal")
		if deposit.position.x > 0.0:
			bank_metal += deposit.remaining
			var dist := deposit.position.distance_to(Vector3(Rules.BASE_X, 0.0, 0.0))
			if dist < near_d:
				near_d = dist
				near_left = deposit.remaining
			if dist > far_d:
				far_d = dist
				far_left = deposit.remaining
	_check(bank_metal > Rules.BRIDGE_COST, "each bank holds more than one bridge of metal")
	_check(far_d <= near_d or far_left > near_left, "a deposit farther from base holds more metal")
	_check(Simulated.find_all(Trench).size() == 4, "four trenches stand on the table")
	_check(Simulated.find_all(Mortar).is_empty(), "no mortar stands until one is planned")

	var soldier: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == me.slot:
			soldier = s
			break
	var trench: Trench = Simulated.find_all(Trench)[0]
	var beside := trench.position + Vector3(7.0, 0.05, 0.0)
	await _possess(soldier)
	await _land()
	Simulated.send_command(director.debug_teleport, [soldier, beside])
	await _ticks(6)
	var start := soldier.position
	current_scene.get_node("MacroRig").set("_yaw", -PI * 0.5)
	_key(KEY_A, true)
	await _ticks(40)
	_key(KEY_A, false)
	_check(soldier.position.x > trench.position.x + 4.5, "a soldier cannot walk through a trench")
	_check(soldier.position.distance_to(start) > 0.2, "the soldier did move before the trench stopped it")

	var building: Building = Simulated.find_all(Building)[0]
	var before := Simulated.find_all(Building).size()
	Simulated.send_command(director.debug_plant_mortar, [me.slot])
	Simulated.send_command(director.debug_store, [me.slot, 4, 0])
	await _ticks(6)
	Simulated.send_command(director.debug_fire_mortar, [me.slot, building.position])
	await _until_clear()
	_check(Simulated.find_all(Building).size() == before - 1, "a mortar shell knocks a building down")

	var tree: BoardTree = Simulated.find_all(BoardTree)[0]
	var trees_before := Simulated.find_all(BoardTree).size()
	await _reload(me.slot)
	Simulated.send_command(director.debug_fire_mortar, [me.slot, tree.position])
	await _until_clear()
	_check(Simulated.find_all(BoardTree).size() == trees_before - 1, "a mortar shell knocks a tree down")

	var trenches_before := Simulated.find_all(Trench).size()
	await _reload(me.slot)
	Simulated.send_command(director.debug_fire_mortar, [me.slot, trench.position])
	await _until_clear()
	_check(Simulated.find_all(Trench).size() == trenches_before and is_instance_valid(trench), "a mortar shell does not destroy a trench")

	var dome: Dome = null
	for piece: Dome in Simulated.find_all(Dome):
		if piece.slot != me.slot:
			dome = piece
	var ammo := dome.ammo
	var heart: Heart = null
	for piece: Heart in Simulated.find_all(Heart):
		if piece.slot != me.slot:
			heart = piece
	var hp := heart.hp
	var glass := heart.glass_hp
	await _reload(me.slot)
	Simulated.send_command(director.debug_fire_mortar, [me.slot, dome.position])
	await _until_clear()
	_check(dome.ammo == ammo - 1 and dome.intercepts >= 1, "the dome shoots a mortar shell down")
	_check(heart.hp == hp and heart.glass_hp == glass, "an intercepted shell does not reach the heart")
	_finish("ARMS")


func _until_clear() -> void:
	var deadline := Time.get_ticks_msec() + 15000
	await _ticks(4)
	while Simulated.find_all(Shell).size() > 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	await _ticks(2)


func _reload(slot: int) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		var ready := true
		for mortar: Mortar in Simulated.find_all(Mortar):
			if mortar.slot == slot and mortar.wait > 0.0:
				ready = false
		if ready:
			return
		await process_frame
