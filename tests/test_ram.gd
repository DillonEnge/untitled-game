extends "res://tests/harness.gd"

# A vehicle hurts the enemy it runs into, the more the faster it goes. A slow push does nothing, and its own side is safe.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var side := 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3.ZERO, 400.0])
	Simulated.send_command(director.debug_spawn_humvee, [me.slot])
	Simulated.send_command(director.debug_spawn_humvee, [1 - me.slot])
	await _until(func() -> bool: return Simulated.find_all(Humvee).size() == 2 and Simulated.find_all(Humvee).all(func(h: Humvee) -> bool: return h.belt <= 0.0 and not h.rolls), 20.0)
	var mine: Humvee = Simulated.find_all(Humvee).filter(func(h: Humvee) -> bool: return h.slot == me.slot)[0]
	var theirs: Humvee = Simulated.find_all(Humvee).filter(func(h: Humvee) -> bool: return h.slot != me.slot)[0]
	var driver := _own_soldier()
	var friend := _own_soldier(driver)
	var home := Vector3(90.0 * side, 0.0, 20.0)
	Simulated.send_command(director.debug_ride, [mine, home, Rules.TANK])
	await _teleport(driver, home + Vector3(0.0, 0.05, 3.0))
	Simulated.send_command(me.send_board, [driver, mine])
	await _until(func() -> bool: return mine.driver == driver, 10.0)
	_check(mine.driver == driver, "a soldier drives")

	# Its own side is only in the way.
	var hp := friend.hp
	await _charge(mine, home, func() -> void: await _teleport(friend, home + Vector3(-14.0 * side, 0.05, 0.0)), 14.0 * side)
	_check(friend.hp == hp, "a friend it bumps into is not hurt")
	await _teleport(friend, home + Vector3(0.0, 0.05, -60.0))
	Simulated.send_command(director.debug_ride, [theirs, home + Vector3(0.0, 0.0, -50.0), Rules.TANK])
	await _ticks(4)

	# An enemy vehicle, slow and fast.
	hp = theirs.hp
	await _charge(mine, home, func() -> void: Simulated.send_command(director.debug_ride, [theirs, home + Vector3(-6.0 * side, 0.0, 0.0), Rules.TANK]), 6.0 * side, true)
	var slow := hp - theirs.hp
	hp = theirs.hp
	await _charge(mine, home, func() -> void: Simulated.send_command(director.debug_ride, [theirs, home + Vector3(-22.0 * side, 0.0, 0.0), Rules.TANK]), 22.0 * side, true)
	var fast := hp - theirs.hp
	_check(slow < fast and fast >= 5 and fast <= 7, "a run-up hurts more: %d after 6 m and %d after 22 m" % [slow, fast])
	var left := theirs.hp
	_key(KEY_W, true)
	await _ticks(60)
	_key(KEY_W, false)
	_check(theirs.hp == left, "to lean on it does nothing more")
	Simulated.send_command(director.debug_ride, [theirs, home + Vector3(0.0, 0.0, -60.0), Rules.TANK])

	# An enemy soldier breaks and does not stop it.
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _until(func() -> bool: return _foe() != null, 5.0)
	var foe := _foe()
	await _charge(mine, home, func() -> void: await _teleport(foe, home + Vector3(-18.0 * side, 0.05, 0.0)), 18.0 * side, true)
	_check(not is_instance_valid(foe) or foe.hp <= 0, "a soldier it runs over breaks")
	_check(mine.speed > 9.0, "and it goes on at %.0f m a second" % mine.speed)

	# The heart.
	var heart: Heart = Simulated.find_all(Heart).filter(func(h: Heart) -> bool: return h.slot != me.slot)[0]
	var glass := heart.glass_hp
	var before := Vector3(-(Rules.BASE_X - 45.0) * side, 0.0, heart.position.z + 9.0)
	await _charge(mine, before, func() -> void: await _ticks(1), 0.0, true, 5.0)
	_check(heart.glass_hp < glass and heart.glass_hp >= glass - 7, "the case of the heart takes %d" % (glass - heart.glass_hp))
	_finish("RAM")


func _foe() -> Soldier:
	for soldier: Soldier in Simulated.find_all(Soldier):
		if soldier.team_slot != me.slot and soldier.hp > 0:
			return soldier
	return null


# Puts it here, facing the enemy, and drives at what stands there. By hand, or sent.
func _charge(ride: Humvee, from: Vector3, place: Callable, far: float, by_hand := false, longest := 3.0) -> void:
	Simulated.send_command(director.debug_ride, [ride, from, Rules.TANK])
	if by_hand and me.mode == Commander.Mode.TABLE:
		# It turns only as it drives, so it faces the enemy after this.
		Simulated.send_command(me.send_drive, [ride, from + Vector3(-9.0 if me.slot == 0 else 9.0, 0.0, 0.0)])
		await _ticks(20)
		orders.selected = [ride]
		await _press(KEY_E)
		await _land()
		Simulated.send_command(director.debug_ride, [ride, from, Rules.TANK])
	await place.call()
	await _ticks(30)
	if not by_hand:
		Simulated.send_command(me.send_drive, [ride, from + Vector3(-far * 1.5, 0.0, 0.0)])
		await _ticks(100)
		return
	_key(KEY_W, true)
	var began := Match.time
	var last := 0.0
	while Match.time < began + longest:
		await physics_frame
		# It met something.
		if last > 2.0 and ride.speed < last * 0.5:
			break
		last = ride.speed
		if far != 0.0 and absf(ride.position.x - from.x) > absf(far) + 3.0:
			break
	await _ticks(4)
	_key(KEY_W, false)
