extends "res://tests/harness.gd"

# A possessed soldier calls a squad that follows it and shoots what it hits. A helmet takes the first head shot.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var side := 1.0 if me.slot == 0 else -1.0
	var lead := _own_soldier()
	var mate := _own_soldier(lead)
	await _teleport(lead, Vector3(70.0 * side, 0.05, 0.0))
	await _teleport(mate, Vector3(78.0 * side, 0.05, 0.0))
	# The enemy shoots back, and may be the faster one.
	for unit: Soldier in [lead, mate]:
		Simulated.send_command(director.debug_tough, [unit])
	await _possess(lead)
	await _land()
	await _press(KEY_G)
	_check(mate.duty == Soldier.Duty.FOLLOW and mate.leader == lead, "G calls a near soldier into the squad")
	_look_at(Vector3(0.0, 1.0, 0.0))
	_key(KEY_W, true)
	await _ticks(180)
	_key(KEY_W, false)
	await _ticks(90)
	_check(lead.position.x * side < 62.0, "the leader walked on")
	_check(mate.flat(lead.position) < 5.0, "the squad keeps up with the leader")

	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(6)
	var foe := _enemy_soldier()
	await _teleport(foe, lead.position + Vector3(-30.0 * side, 0.0, 0.0))
	await _ticks(60)
	_check(foe.hp == Rules.SOLDIER_HP, "the squad holds fire past its own range")
	await _teleport(foe, lead.position + Vector3(-7.0 * side, 0.0, 0.0))
	await _shoot_at(foe, 0.6)
	_check(foe.hp < Rules.SOLDIER_HP, "the leader hits the enemy")
	var deadline := Time.get_ticks_msec() + 15000
	while is_instance_valid(foe) and foe.hp > 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(not is_instance_valid(foe) or foe.hp <= 0, "the squad finishes what the leader hit")

	await _press(KEY_G)
	_check(mate.duty == Soldier.Duty.HOLD and mate.leader == null, "G again frees the squad")

	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(6)
	# Out of reach, or it may shoot at the enemy as well.
	await _teleport(mate, me.base_position() + Vector3(-28.0 * side, 0.05, 40.0))
	foe = _enemy_soldier()
	await _teleport(foe, lead.position + Vector3(-6.0 * side, 0.0, 0.0))
	await _ticks(10)
	_check(foe.helmet and (foe.get_node("Helmet") as Node3D).visible, "a soldier starts with a helmet")
	await _shoot_at(foe, 1.2)
	_check(not foe.helmet and foe.hp == Rules.SOLDIER_HP, "the first head shot takes the helmet and not the soldier: helmet %s, hp %d, the mate has fired %d" % [foe.helmet, foe.hp, Rules.ROUNDS - mate.rounds])
	_check(not (foe.get_node("Helmet") as Node3D).visible, "the helmet is gone from its head")
	await _ticks(40)
	await _shoot_at(foe, 1.2)
	await _ticks(4)
	_check(not is_instance_valid(foe) or foe.hp <= 0, "a shot at a bare head kills")
	_finish("SQUAD")


func _shoot_at(foe: Soldier, height: float) -> void:
	_look_at(foe.global_position + Vector3(0.0, height, 0.0))
	await _ticks(4)
	_mouse(true)
	await _ticks(4)
	_mouse(false)
	await _ticks(4)


func _enemy_soldier() -> Soldier:
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot != me.slot and soldier.hp > 0:
			return soldier
	return null
