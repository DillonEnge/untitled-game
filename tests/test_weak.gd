extends "res://tests/harness.gd"

# A well aimed round does more: into a crack, a tyre, a driver behind the glass, a loaded tube or a burning fuse.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3.ZERO, 400.0])
	var side := 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(10)
	for foe: Soldier in Simulated.find_all(Soldier):
		if foe.team_slot != me.slot:
			await _teleport(foe, Vector3(-110.0 * side, 0.05, 70.0))
	var man := _own_soldier()
	await _possess(man)
	await _land()

	# A crack goes deeper with each round that finds it, and a round beside it starts another.
	var heart := _enemy_heart()
	await _teleport(man, heart.position + Vector3((Rules.HEART_HALF.x + 9.0) * side, 0.05, 0.0))
	var spot := heart.position + Vector3(Rules.HEART_HALF.x * side, 4.0, 0.0)
	var took: Array[int] = []
	for i in 4:
		took.append(await _hit(heart, spot))
	_check(took[0] == 1 and took[1] == 2 and took[2] == 3 and took[3] == 3, "rounds into one crack do 1, 2, 3 and 3: %s" % [took])
	took.clear()
	for i in 3:
		took.append(await _hit(heart, spot + Vector3(0.0, 2.0, (i - 1) * 4.0)))
	_check(took == [1, 1, 1], "spread out they do 1 each: %s" % [took])
	_check(heart.blows.size() == 4 and heart.depths[0] == 4, "four cracks: %s" % [heart.depths])

	# A tyre.
	Simulated.send_command(director.debug_spawn_humvee, [1 - me.slot])
	await _ticks(10)
	var truck: Humvee = Simulated.find_all(Humvee)[0]
	await _until(func() -> bool: return truck.belt <= 0.0 and not truck.rolls, 20.0)
	Simulated.send_command(director.debug_ride, [truck, Vector3(-30.0 * side, 0.0, 20.0), Rules.TANK])
	await _ticks(20)
	var right := truck.quaternion * Vector3.RIGHT
	var ahead := truck.quaternion * Vector3.FORWARD
	await _teleport(man, truck.position + right * 7.0 + Vector3(0.0, 0.05, 0.0))
	var quick := truck.pull(10.0)
	await _fire_at(truck.position + right * 0.6 + ahead * 0.72 + Vector3(0.0, 0.3, 0.0))
	_check(truck.flats == 2 and truck.flat_tyres() == 1, "a round into the right front tyre flattens it: %d" % truck.flats)
	_check(truck.pull(10.0) < quick, "and the humvee is slower: %.1f" % truck.pull(10.0))
	await _ticks(4)
	var tyre := truck.find_child("tyre_front_r", true, false) as Node3D
	_check(tyre.basis.get_scale().y < 0.9 and (truck.find_child("tyre_front_l", true, false) as Node3D).basis.get_scale().y > 0.95, "that one is down to the rim")
	await _fire_at(truck.position + right * 0.6 + Vector3(0.0, 0.6, 0.0))
	_check(truck.flats == 2, "a round into the door flattens nothing")

	Simulated.send_command(director.debug_arm, [me.slot, 60])

	# The driver, through the windshield.
	var foe: Soldier = Simulated.find_all(Soldier).filter(func(one: Soldier) -> bool: return one.team_slot != me.slot)[0]
	Simulated.send_command(director.debug_seat, [truck, foe])
	await _ticks(10)
	_check(truck.driver == foe and foe.visible, "the driver shows behind the glass")
	await _teleport(man, truck.position + ahead * 8.0 + Vector3(0.0, 0.05, 0.0))
	var hull := truck.hp
	await _fire_at(truck.position + truck.quaternion * truck.head(0))
	_check(truck.hp == hull and not foe.helmet, "a round through the windshield hits the driver, and not the hull")
	var shots := 0
	while foe.hp > 0 and shots < 8:
		await _fire_at(truck.position + truck.quaternion * truck.head(0))
		shots += 1
		if not is_instance_valid(foe):
			break
	await _ticks(6)
	_check(truck.driver == null and truck.hp > 0, "it stands without a driver")

	Simulated.send_command(director.debug_arm, [me.slot, 60])

	# A loaded tube. From the side the pod is only steel.
	Simulated.send_command(director.debug_plant_mlrs, [1 - me.slot])
	await _ticks(10)
	Simulated.send_command(director.debug_arm, [1 - me.slot, 40])
	var mlrs := director.built_mlrs(1 - me.slot)
	await _until(func() -> bool: return mlrs.left > 0, 20.0)
	Simulated.send_command(director.debug_ride, [mlrs, Vector3(-30.0 * side, 0.0, -20.0), Rules.TANK])
	await _ticks(10)
	right = mlrs.quaternion * Vector3.RIGHT
	ahead = mlrs.quaternion * Vector3.FORWARD
	await _teleport(man, mlrs.position + right * 14.0 + Vector3(0.0, 0.05, 0.0))
	hull = mlrs.hp
	await _fire_at(mlrs.position - ahead * 0.6 + Vector3(0.0, 1.8, 0.0))
	_check(mlrs.hp == hull - 1, "from the side a round only dents it: %d" % (hull - mlrs.hp))
	hull = mlrs.hp
	await _teleport(man, mlrs.position - ahead * 14.0 + Vector3(0.0, 0.05, 0.0))
	await _fire_at(mlrs.position - ahead * 1.75 + Vector3(0.0, 1.8, 0.0))
	_check(not is_instance_valid(mlrs) or mlrs.hp < hull - 1, "from behind it sets a rocket off")

	# A burning fuse.
	await _teleport(man, Vector3(-30.0 * side, 0.05, 40.0))
	_look_at(Vector3(-30.0 * side, 1.15, 0.0))
	await _ticks(4)
	await _press(KEY_C)
	var bomb: Charge = Simulated.find_all(Charge)[0]
	await _teleport(man, bomb.position + Vector3(0.0, 0.05, Rules.ROCKET_RADIUS + 4.0))
	await _fire_at(bomb.position + Vector3(0.0, 0.17, 0.0))
	_check(Simulated.find_all(Charge).is_empty(), "a round sets off a charge before its fuse is done")
	_finish("WEAK SPOTS")


func _fire_at(at: Vector3) -> void:
	_look_at(at)
	await _ticks(4)
	_look_at(at)
	await _ticks(2)
	_mouse(true)
	await _ticks(2)
	_mouse(false)
	await _ticks(30)


func _hit(heart: Heart, at: Vector3) -> int:
	var before := heart.glass_hp
	await _fire_at(at)
	return before - heart.glass_hp
