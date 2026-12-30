extends "res://tests/harness.gd"

# More metal on each bank, a trench that hides, and an MLRS the dome can shoot down.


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
	_check(Simulated.find_all(Mlrs).is_empty(), "no MLRS stands until one is planned")

	var soldier: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == me.slot:
			soldier = s
			break
	var line := Vector3(110.0 if me.slot == 0 else -110.0, 0.0, -60.0)
	Simulated.send_command(director.debug_clear_trees, [line, 25.0])
	Simulated.send_command(director.debug_dig, [me.slot, line, line])
	await _ticks(6)
	var trench: Trench = Simulated.find_all(Trench)[0]
	var beside := trench.position + Vector3(7.0, 0.05, 0.0)
	await _possess(soldier)
	await _land()
	Simulated.send_command(director.debug_teleport, [soldier, beside])
	await _ticks(6)
	var lowest := 0.0
	current_scene.get_node("MacroRig").set("_yaw", PI * 0.5)
	_key(KEY_W, true)
	for i in 60:
		await _ticks(5)
		lowest = minf(lowest, soldier.position.y)
		if absf(soldier.position.x - trench.position.x) > 7.5:
			break
	_key(KEY_W, false)
	await _ticks(10)
	_check(lowest < -0.75, "a soldier walks down into a trench")
	_check(absf(soldier.position.y) < 0.05, "and climbs out of it")

	var building := _farthest(Simulated.find_all(Building), me.slot) as Building
	var before := Simulated.find_all(Building).size()
	Simulated.send_command(director.debug_plant_mlrs, [me.slot])
	Simulated.send_command(director.debug_arm, [me.slot, Rules.ARMS_CAP])
	await _ticks(6)
	Simulated.send_command(director.debug_fire_mlrs, [me.slot, building.position])
	await _until_clear()
	_check(Simulated.find_all(Building).size() == before - 1, "an MLRS rocket knocks a building down")

	var tree := _farthest(Simulated.find_all(BoardTree), me.slot) as BoardTree
	var trees_before := Simulated.find_all(BoardTree).size()
	await _reload(me.slot)
	Simulated.send_command(director.debug_fire_mlrs, [me.slot, tree.position])
	await _until_clear()
	_check(Simulated.find_all(BoardTree).size() < trees_before, "an MLRS rocket knocks a tree down")
	await process_frame
	_check((current_scene.get_node("WarView").get("_wood")[0] as MultiMesh).visible_instance_count == Simulated.find_all(BoardTree).size(), "a felled tree is no longer drawn")
	var war := current_scene.get_node("WarView") as WarView
	_check(int(war.made["crater"]) >= 1 and int(war.made["stump"]) >= 1, "it leaves a crater and a stump")

	var trenches_before := Simulated.find_all(Trench).size()
	await _reload(me.slot)
	Simulated.send_command(director.debug_fire_mlrs, [me.slot, trench.position])
	await _until_clear()
	_check(Simulated.find_all(Trench).size() == trenches_before and is_instance_valid(trench), "an MLRS rocket does not destroy a trench")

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
	Simulated.send_command(director.debug_fire_mlrs, [me.slot, dome.position])
	var sent := 0
	var high := 0.0
	var apart := 1000.0
	var deadline := Time.get_ticks_msec() + 15000
	await _ticks(4)
	while Simulated.find_all(Rocket).size() > 0 and Time.get_ticks_msec() < deadline:
		sent = maxi(sent, Simulated.find_all(Interceptor).size())
		for shot: Interceptor in Simulated.find_all(Interceptor):
			for rocket: Rocket in Simulated.find_all(Rocket):
				apart = shot.position.distance_to(rocket.position)
				high = rocket.position.y
		await process_frame
	await _ticks(4)
	_check(sent == 1 and Simulated.find_all(Interceptor).is_empty(), "the dome sends one interceptor at one rocket")
	_check(dome.ammo == ammo - 1 and dome.intercepts == 1, "the dome shoots an MLRS rocket down")
	_check(apart < 8.0 and high > 5.0, "they meet in the air (%.1f m apart in the last picture, %.1f m up)" % [apart, high])
	_check(int(Fx.live.played.get("airburst", 0)) == 1, "and explode there")
	_check(heart.hp == hp and heart.glass_hp == glass, "an intercepted rocket does not reach the heart")
	_finish("ARMS")


# The one farthest from the enemy dome, which would shoot down a rocket that comes near it.
func _farthest(things: Array, slot: int) -> Node3D:
	var enemy: Dome = null
	for dome: Dome in Simulated.find_all(Dome):
		if dome.slot != slot:
			enemy = dome
	var best: Node3D = things[0]
	for thing: Node3D in things:
		if thing.position.distance_to(enemy.position) > best.position.distance_to(enemy.position):
			best = thing
	return best


func _until_clear() -> void:
	var deadline := Time.get_ticks_msec() + 15000
	await _ticks(4)
	while Simulated.find_all(Rocket).size() > 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	await _ticks(2)


func _reload(slot: int) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		var ready := true
		for mlrs: Mlrs in Simulated.find_all(Mlrs):
			if mlrs.slot == slot and mlrs.wait > 0.0:
				ready = false
		if ready:
			return
		await process_frame
